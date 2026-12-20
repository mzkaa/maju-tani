import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:maju_tani/data/database.dart';
import 'package:maju_tani/data/gabung.dart';
import 'package:maju_tani/data/server.dart';
import 'package:maju_tani/models/komoditas.dart';
import 'package:maju_tani/models/transaksi.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

/// Server tiruan di memori: menyimpan baris beserta waktu diubahnya, seperti tabel Supabase.
/// Data tiap akun terpisah (seperti RLS `owner_id`); sebelum ada yang masuk, yang dipakai data 'pemilik'.
class _ServerPalsu extends Server {
  _ServerPalsu() : super(SupabaseClient('http://localhost', 'kunci-tes'));

  final _transaksi = <String, Map<String, Berwaktu<Transaksi>>>{};
  final _komoditas = <String, Map<String, Berwaktu<Komoditas>>>{};
  Map<String, Berwaktu<Transaksi>> get transaksi => dataTransaksi(pengguna);
  Map<String, Berwaktu<Komoditas>> get komoditas => _komoditas.putIfAbsent(pengguna, () => {});
  Map<String, Berwaktu<Transaksi>> dataTransaksi(String akun) => _transaksi.putIfAbsent(akun, () => {});
  final gantiNama = <(String, String)>[];
  var akun = <String, String>{'pemilik': 'panen2026', 'kedua': 'kebun2026'};
  var pengguna = 'pemilik';
  var online = true;
  var masukServer = false;

  @override
  bool get sudahMasuk => masukServer;

  @override
  Future<HasilMasuk> masuk(String nama, String sandi) async {
    if (!online) return HasilMasuk.gagalTerhubung;
    if (akun[nama] != sandi) return HasilMasuk.salah;
    masukServer = true;
    pengguna = nama;
    return HasilMasuk.berhasil;
  }

  @override
  Future<void> keluar() async => masukServer = false;

  @override
  Future<({List<Berwaktu<Transaksi>> transaksi, List<Berwaktu<Komoditas>> komoditas})> unduh() async =>
      (transaksi: transaksi.values.toList(), komoditas: komoditas.values.toList());

  @override
  Future<void> unggahTransaksi(List<Berwaktu<Transaksi>> daftar) async {
    for (final b in daftar) {
      transaksi[b.data.id] = b;
    }
  }

  @override
  Future<void> unggahKomoditas(List<({Komoditas data, DateTime diubah, int urutan})> daftar) async {
    for (final b in daftar) {
      komoditas[b.data.nama] = (data: b.data, diubah: b.diubah);
    }
  }

  @override
  Future<void> gantiNamaKomoditas(String lama, String baru) async {
    gantiNama.add((lama, baru));
    final k = komoditas.remove(lama);
    if (k != null) komoditas[baru] = (data: k.data.copyWith(nama: baru), diubah: k.diubah);
  }
}

void main() {
  sqfliteFfiInit();

  late String lokasi;
  late _ServerPalsu server;
  setUp(() {
    lokasi = 'file:sinkron_${DateTime.now().microsecondsSinceEpoch}?mode=memory&cache=shared';
    server = _ServerPalsu();
  });

  Future<AppStore> buka() async {
    final db = await Penyimpanan.buka(lokasi: lokasi, factory: databaseFactoryFfi);
    return AppStore.dariDatabase(db, await db.muat(), server: server);
  }

  Transaksi catatan(String id, {int berat = 50, String sayur = 'Bayam'}) => Transaksi(
    id: id,
    nomor: 'PJ-001',
    komoditas: sayur,
    tanggalPanen: DateTime(2026, 11, 20, 8),
    beratPanenKg: berat,
  );

  test('Masuk memakai akun server; tanpa internet memakai akun terakhir di HP', () async {
    final store = await buka();
    expect(await store.masuk('pemilik', 'salah123'), 'Nama pengguna atau kata sandi salah');

    server.online = false;
    expect(await store.masuk('pemilik', 'panen2026'), 'Tidak tersambung ke internet. Coba lagi.');

    server.online = true;
    expect(await store.masuk('Pemilik', 'panen2026'), isNull);
    expect(store.namaPengguna, 'pemilik');
    store.keluar();

    // Masuk lagi menunggu keluar selesai (sesi server sudah ditutup).
    server.online = false;
    expect(await store.masuk('pemilik', 'panen2026'), isNull);
    expect(server.masukServer, isFalse);
  });

  test('HP baru mengambil data server; komoditas bawaan HP diganti versi server', () async {
    final kemarin = DateTime.now().subtract(const Duration(days: 1));
    server.transaksi['t-lain'] = (data: catatan('t-lain', berat: 70), diubah: kemarin);
    server.komoditas['Bayam'] = (data: const Komoditas(nama: 'Bayam', hargaAcuan: 5000), diubah: kemarin);
    server.komoditas['Pakcoy'] = (data: const Komoditas(nama: 'Pakcoy'), diubah: kemarin);

    final store = await buka();
    expect(await store.masuk('pemilik', 'panen2026'), isNull);
    await store.sinkronkan();
    await store.selesaiMenyimpan;

    expect(store.cariTransaksi('t-lain')!.beratPanenKg, 70);
    expect(store.komoditas.firstWhere((k) => k.nama == 'Bayam').hargaAcuan, 5000);
    expect(store.komoditas.map((k) => k.nama), contains('Pakcoy'));
    // Komoditas bawaan HP yang belum ada di server ikut dikirim.
    expect(server.komoditas.keys, containsAll(['Sawi', 'Kangkung', 'Pakcoy']));

    // Tersimpan juga di database HP.
    final lagi = await buka();
    expect(lagi.cariTransaksi('t-lain')!.beratPanenKg, 70);
    expect(lagi.komoditas.firstWhere((k) => k.nama == 'Bayam').hargaAcuan, 5000);
  });

  test('Perubahan di HP dikirim; yang lebih baru menang di kedua arah', () async {
    final store = await buka();
    expect(await store.masuk('pemilik', 'panen2026'), isNull);
    store.ubahDraft((d) {
      d.komoditas = 'Sawi';
      d.beratKg = 40;
    });
    final id = store.simpanPanen();
    await store.sinkronkan();
    expect(server.transaksi[id]!.data.beratPanenKg, 40);

    // Diubah di HP lain (lebih baru) -> HP ini ikut.
    final besok = DateTime.now().add(const Duration(days: 1));
    server.transaksi[id] = (data: catatan(id, berat: 45, sayur: 'Sawi'), diubah: besok);
    await store.sinkronkan();
    expect(store.cariTransaksi(id)!.beratPanenKg, 45);

    // Versi lama di server tidak menimpa perubahan HP yang lebih baru.
    store.catatPengambilan(id, tanggal: DateTime.now(), beratKg: 45, hargaPerKg: 3000);
    await store.selesaiMenyimpan;
    server.transaksi[id] = (data: catatan(id, berat: 99, sayur: 'Sawi'), diubah: DateTime(2026));
    await store.sinkronkan();
    expect(store.cariTransaksi(id)!.hargaPerKg, 3000);
    expect(server.transaksi[id]!.data.hargaPerKg, 3000);
  });

  test('Akun lain masuk di HP yang sama: data akun lama terkirim dulu, lalu HP memakai data akun baru', () async {
    server.dataTransaksi('kedua')['t-kedua'] = (data: catatan('t-kedua', berat: 30), diubah: DateTime(2026, 11, 1));

    final store = await buka();
    expect(await store.masuk('pemilik', 'panen2026'), isNull);
    await store.sinkronkan();
    store.ubahDraft((d) {
      d.komoditas = 'Sawi';
      d.beratKg = 40;
    });
    final idPemilik = store.simpanPanen();
    store.keluar(); // langsung keluar, sebelum jeda sinkronisasi 2 detik

    expect(await store.masuk('kedua', 'kebun2026'), isNull);
    await store.sinkronkan();
    await store.selesaiMenyimpan;

    // Catatan akun lama sudah terkirim ke akunnya sendiri, bukan ke akun baru.
    expect(server.dataTransaksi('pemilik').keys, contains(idPemilik));
    expect(server.dataTransaksi('kedua').keys, ['t-kedua']);
    // HP kini hanya berisi data akun baru, juga setelah dibuka ulang.
    expect(store.transaksi.map((t) => t.id), ['t-kedua']);
    expect((await buka()).transaksi.map((t) => t.id), ['t-kedua']);
    expect(store.namaPengguna, 'kedua');
  });

  test('Ganti nama komoditas dikirim ke server, juga setelah aplikasi dibuka ulang', () async {
    final store = await buka();
    expect(await store.masuk('pemilik', 'panen2026'), isNull);
    await store.sinkronkan();
    expect(server.komoditas.keys, contains('Sawi'));

    server.online = false;
    server.masukServer = false; // belum tersambung: penggantian nama menunggu
    store.ubahKomoditas('Sawi', const Komoditas(nama: 'Sawi Hijau'));
    await store.sinkronkan();
    await store.selesaiMenyimpan;
    expect(server.gantiNama, isEmpty);

    server.masukServer = true;
    final lagi = await buka();
    await lagi.sinkronkan();
    expect(server.gantiNama, [('Sawi', 'Sawi Hijau')]);
    expect(server.komoditas.keys, isNot(contains('Sawi')));
    expect(server.komoditas.keys, contains('Sawi Hijau'));
  });

  group('Satu akun di dua HP: catatan digabung, tidak saling menimpa', () {
    final hariIni = DateTime(2026, 11, 20);

    /// HP kedua: database lain, server dan akun sama.
    Future<AppStore> bukaHp2() async {
      final db = await Penyimpanan.buka(
        lokasi: 'file:hp2_${DateTime.now().microsecondsSinceEpoch}?mode=memory&cache=shared',
        factory: databaseFactoryFfi,
      );
      return AppStore.dariDatabase(db, await db.muat(), server: server);
    }

    Future<void> sinkron(AppStore s) async {
      await s.sinkronkan();
      await s.selesaiMenyimpan;
    }

    /// Panen 100 kg dengan satu pengambilan 20 kg (Rp 3.000/kg = Rp 60.000), sudah ada di server dan kedua HP.
    Future<({AppStore hp1, AppStore hp2, String panen, String ambil})> siap() async {
      final hp1 = await buka();
      final hp2 = await bukaHp2();
      expect(await hp1.masuk('pemilik', 'panen2026'), isNull);
      expect(await hp2.masuk('pemilik', 'panen2026'), isNull);
      hp1.ubahDraft((d) {
        d.komoditas = 'Sawi';
        d.beratKg = 100;
      });
      final panen = hp1.simpanPanen();
      final ambil = hp1.catatPengambilan(panen, tanggal: hariIni, beratKg: 20, hargaPerKg: 3000)!;
      await sinkron(hp1);
      await sinkron(hp2);
      expect(hp2.cariTransaksi(panen)!.pengambilan, hasLength(1));
      return (hp1: hp1, hp2: hp2, panen: panen, ambil: ambil);
    }

    Future<void> sinkronBergantian(AppStore a, AppStore b) async {
      await sinkron(a);
      await sinkron(b);
      await sinkron(a);
      await sinkron(b);
    }

    test('(a) HP1 tambah pengambilan, HP2 tambah pembayaran pada panen yang sama: keduanya ada di kedua HP', () async {
      final x = await siap();
      x.hp1.catatPengambilan(x.panen, pengepul: 'Pak Ujang', tanggal: hariIni, beratKg: 10, hargaPerKg: 2500);
      await x.hp1.selesaiMenyimpan;
      x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 25000);
      await x.hp2.selesaiMenyimpan;

      await sinkronBergantian(x.hp2, x.hp1);

      for (final hp in [x.hp1, x.hp2]) {
        final t = hp.cariTransaksi(x.panen)!;
        expect(t.pengambilan, hasLength(2));
        expect(t.cariPengambilan(x.ambil)!.totalDibayar, 25000);
        expect(t.pengambilan.map((a) => a.pengepul), contains('Pak Ujang'));
      }
      final diServer = server.transaksi[x.panen]!.data;
      expect(diServer.pengambilan, hasLength(2));
      expect(diServer.cariPengambilan(x.ambil)!.pembayaran, hasLength(1));
    });

    test('(b) dua HP menambah pengambilan berbeda pada panen yang sama', () async {
      final x = await siap();
      x.hp1.catatPengambilan(x.panen, pengepul: 'Pak Ujang', tanggal: hariIni, beratKg: 10, hargaPerKg: 2500);
      x.hp2.catatPengambilan(x.panen, pengepul: 'Bu Sari', tanggal: hariIni, beratKg: 15, hargaPerKg: 2800);
      await x.hp1.selesaiMenyimpan;
      await x.hp2.selesaiMenyimpan;

      await sinkronBergantian(x.hp1, x.hp2);

      for (final hp in [x.hp1, x.hp2]) {
        final t = hp.cariTransaksi(x.panen)!;
        expect(t.pengambilan.map((a) => a.pengepul).toSet(), {null, 'Pak Ujang', 'Bu Sari'});
        expect(t.beratTerjualKg, 45);
        expect(t.stokKg, 55);
      }
      expect(samaIsi(x.hp1.cariTransaksi(x.panen)!, x.hp2.cariTransaksi(x.panen)!), isTrue);
    });

    test(
      '(c) pembayaran kembar dari dua HP (tanggal dan jumlah sama) tidak saling menghapus dan tidak berganda',
      () async {
        final x = await siap();
        x.hp1.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 20000);
        x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 20000);
        await x.hp1.selesaiMenyimpan;
        await x.hp2.selesaiMenyimpan;

        await sinkronBergantian(x.hp1, x.hp2);
        for (final hp in [x.hp1, x.hp2]) {
          final a = hp.cariTransaksi(x.panen)!.cariPengambilan(x.ambil)!;
          expect(a.pembayaran, hasLength(2));
          expect(a.pembayaran.map((p) => p.id).toSet(), hasLength(2));
          expect(a.totalDibayar, 40000);
        }
        // Disinkron berulang: tetap dua, server tidak berubah.
        final sebelum = server.transaksi[x.panen]!;
        await sinkronBergantian(x.hp2, x.hp1);
        expect(server.transaksi[x.panen]!.data.cariPengambilan(x.ambil)!.pembayaran, hasLength(2));
        expect(server.transaksi[x.panen]!.diubah, sebelum.diubah);
      },
    );

    test(
      'pembayaran yang melebihi tagihan (tercatat di dua HP) dipertahankan dan ditandai; sisa tidak negatif',
      () async {
        final x = await siap(); // tagihan Rp 60.000
        x.hp1.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 60000);
        x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 60000);
        await x.hp1.selesaiMenyimpan;
        await x.hp2.selesaiMenyimpan;
        await sinkronBergantian(x.hp1, x.hp2);

        for (final hp in [x.hp1, x.hp2]) {
          final t = hp.cariTransaksi(x.panen)!;
          final a = t.cariPengambilan(x.ambil)!;
          expect(a.pembayaran, hasLength(2)); // tidak ada yang dibuang
          expect(a.sisa, 0);
          expect(a.kelebihanBayar, 60000);
          expect(t.sisaTagihan, 0);
          expect(t.perluDiperiksa, isTrue);
          expect(t.status, StatusTransaksi.lunas);
        }
      },
    );

    test(
      'pengambilan yang melebihi panen (tercatat di dua HP) dipertahankan dan ditandai; stok tidak negatif',
      () async {
        final x = await siap(); // 100 kg, diambil 20
        x.hp1.catatPengambilan(x.panen, tanggal: hariIni, beratKg: 80, hargaPerKg: 3000);
        x.hp2.catatPengambilan(x.panen, tanggal: hariIni, beratKg: 80, hargaPerKg: 3000);
        await x.hp1.selesaiMenyimpan;
        await x.hp2.selesaiMenyimpan;
        await sinkronBergantian(x.hp1, x.hp2);

        final t = x.hp2.cariTransaksi(x.panen)!;
        expect(t.pengambilan, hasLength(3));
        expect(t.stokKg, 0);
        expect(t.kelebihanAmbilKg, 80);
        expect(t.perluDiperiksa, isTrue);
      },
    );

    test('(d) berat panen diedit di HP1 dan pembayaran dicatat di HP2: dua-duanya dipakai', () async {
      final x = await siap();
      final t1 = x.hp1.cariTransaksi(x.panen)!;
      x.hp1.ubahTransaksi(x.panen, tanggalPanen: t1.tanggalPanen, beratPanenKg: 120, pengambilan: t1.pengambilan);
      await x.hp1.selesaiMenyimpan;
      // HP2 mencatat belakangan, jadi barisnya lebih baru; berat dari HP1 tidak boleh hilang.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 30000);
      await x.hp2.selesaiMenyimpan;

      await sinkronBergantian(x.hp2, x.hp1);

      for (final hp in [x.hp1, x.hp2]) {
        final t = hp.cariTransaksi(x.panen)!;
        expect(t.beratPanenKg, 120);
        expect(t.cariPengambilan(x.ambil)!.totalDibayar, 30000);
      }
      expect(server.transaksi[x.panen]!.data.beratPanenKg, 120);
    });

    test('berat panen diedit di dua HP menjadi isi berbeda: yang barisnya lebih baru menang', () async {
      final x = await siap();
      final t1 = x.hp1.cariTransaksi(x.panen)!;
      x.hp1.ubahTransaksi(x.panen, tanggalPanen: t1.tanggalPanen, beratPanenKg: 110, pengambilan: t1.pengambilan);
      await x.hp1.selesaiMenyimpan;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final t2 = x.hp2.cariTransaksi(x.panen)!;
      x.hp2.ubahTransaksi(x.panen, tanggalPanen: t2.tanggalPanen, beratPanenKg: 130, pengambilan: t2.pengambilan);
      await x.hp2.selesaiMenyimpan;

      await sinkronBergantian(x.hp1, x.hp2);

      expect(x.hp1.cariTransaksi(x.panen)!.beratPanenKg, 130);
      expect(x.hp2.cariTransaksi(x.panen)!.beratPanenKg, 130);
    });

    test('(f) perubahan offline yang lama dikirim belakangan tidak menghapus perubahan lebih baru di server', () async {
      final x = await siap();
      // HP1 offline: mengubah berat panen dan menambah pengambilan.
      final t1 = x.hp1.cariTransaksi(x.panen)!;
      x.hp1.ubahTransaksi(x.panen, tanggalPanen: t1.tanggalPanen, beratPanenKg: 90, pengambilan: t1.pengambilan);
      x.hp1.catatPengambilan(x.panen, pengepul: 'Pak Ujang', tanggal: hariIni, beratKg: 5, hargaPerKg: 2000);
      await x.hp1.selesaiMenyimpan;

      // Sementara itu HP2 (lebih baru) mencatat dua pembayaran dan satu pengambilan, dan sudah tersinkron.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 10000);
      x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 15000);
      x.hp2.catatPengambilan(x.panen, pengepul: 'Bu Sari', tanggal: hariIni, beratKg: 12, hargaPerKg: 2600);
      await x.hp2.selesaiMenyimpan;
      await sinkron(x.hp2);

      // HP1 tersambung lagi dan mengirim perubahannya yang lebih lama.
      await sinkron(x.hp1);
      await sinkron(x.hp2);

      for (final hp in [x.hp1, x.hp2]) {
        final t = hp.cariTransaksi(x.panen)!;
        expect(t.pengambilan.map((a) => a.pengepul).toSet(), {null, 'Pak Ujang', 'Bu Sari'});
        expect(t.cariPengambilan(x.ambil)!.pembayaran.map((p) => p.jumlah), unorderedEquals([10000, 15000]));
        expect(t.beratPanenKg, 90);
      }
      expect(server.transaksi[x.panen]!.data.pengambilan, hasLength(3));
    });

    test('HP yang belum pernah tersinkron (tanpa salinan dasar) tetap menggabung pengambilan dan pembayaran', () async {
      final x = await siap();
      // HP3: database baru berisi panen yang sama tetapi sudah berbeda, tanpa riwayat sinkron.
      x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 5000);
      await x.hp2.selesaiMenyimpan;
      await sinkron(x.hp2);

      final hp3 = await bukaHp2();
      expect(await hp3.masuk('pemilik', 'panen2026'), isNull);
      hp3.ubahDraft((d) => d.beratKg = 1); // data lain di HP3 tidak mengganggu
      await sinkron(hp3);
      hp3.catatPengambilan(x.panen, pengepul: 'Pak Ujang', tanggal: hariIni, beratKg: 5, hargaPerKg: 2000);
      await sinkronBergantian(hp3, x.hp2);

      for (final hp in [hp3, x.hp2]) {
        final t = hp.cariTransaksi(x.panen)!;
        expect(t.pengambilan, hasLength(2));
        expect(t.cariPengambilan(x.ambil)!.totalDibayar, 5000);
      }
    });

    test(
      '(e) data lama tanpa id pembayaran tetap terbaca, id-nya tetap, dan tidak berganda setelah sinkron berulang',
      () async {
        // Baris lama di server: pembayaran tanpa `id`, termasuk dua yang kembar.
        Map<String, Object?> baris() => {
          'id': 't-lama',
          'nomor': 'PJ-009',
          'komoditas': 'Sawi',
          'tanggal_panen': '2026-11-10T08:00:00.000',
          'berat_panen_kg': 100,
          'pengambilan': [
            {
              'id': 'a-lama',
              'pengepul': 'Pak Ujang',
              'tanggal': '2026-11-11T08:00:00.000',
              'berat_kg': 40,
              'harga_per_kg': 3000,
              'pembayaran': [
                {'tanggal': '2026-11-12T08:00:00.000', 'jumlah': 20000},
                {'tanggal': '2026-11-12T08:00:00.000', 'jumlah': 20000},
                {'tanggal': '2026-11-13T08:00:00.000', 'jumlah': 30000},
              ],
            },
          ],
        };
        final a = Server.keTransaksi(baris()).cariPengambilan('a-lama')!;
        final b = Server.keTransaksi(baris()).cariPengambilan('a-lama')!;
        expect(a.pembayaran, hasLength(3));
        expect(a.totalDibayar, 70000);
        // Dibaca dua kali (dua HP berbeda): id sama; dua pembayaran kembar tetap dua dengan id berbeda.
        expect(a.pembayaran.map((p) => p.id).toList(), b.pembayaran.map((p) => p.id).toList());
        expect(a.pembayaran.map((p) => p.id).toSet(), hasLength(3));

        // Ditulis ke server sekarang membawa id; dibaca lagi memberi id yang sama (tidak berganti-ganti).
        final json = Server.dariTransaksi((data: Server.keTransaksi(baris()), diubah: DateTime(2026, 11, 14)));
        final c = Server.keTransaksi(json).cariPengambilan('a-lama')!;
        expect(c.pembayaran.map((p) => p.id).toList(), a.pembayaran.map((p) => p.id).toList());

        // Dua HP membaca baris lama yang sama dari server, lalu sinkron berulang: tetap tiga pembayaran.
        server.transaksi['t-lama'] = (data: Server.keTransaksi(baris()), diubah: DateTime(2026, 11, 14));
        final hp1 = await buka();
        final hp2 = await bukaHp2();
        expect(await hp1.masuk('pemilik', 'panen2026'), isNull);
        expect(await hp2.masuk('pemilik', 'panen2026'), isNull);
        await sinkronBergantian(hp1, hp2);
        await sinkronBergantian(hp2, hp1);
        for (final hp in [hp1, hp2]) {
          final p = hp.cariTransaksi('t-lama')!.cariPengambilan('a-lama')!.pembayaran;
          expect(p, hasLength(3));
          expect(p.fold(0, (s, x) => s + x.jumlah), 70000);
        }
        expect(server.transaksi['t-lama']!.data.cariPengambilan('a-lama')!.pembayaran, hasLength(3));
      },
    );

    test('menyinkron berulang tanpa perubahan tidak mengubah apa pun (idempoten)', () async {
      final x = await siap();
      x.hp1.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 20000);
      x.hp2.catatPengambilan(x.panen, pengepul: 'Bu Sari', tanggal: hariIni, beratKg: 12, hargaPerKg: 2600);
      await x.hp1.selesaiMenyimpan;
      await x.hp2.selesaiMenyimpan;
      await sinkronBergantian(x.hp1, x.hp2);

      final diubah = server.transaksi[x.panen]!.diubah;
      final isi = server.transaksi[x.panen]!.data;
      for (var i = 0; i < 3; i++) {
        await sinkronBergantian(x.hp2, x.hp1);
      }
      expect(server.transaksi[x.panen]!.diubah, diubah);
      expect(samaIsi(server.transaksi[x.panen]!.data, isi), isTrue);
      expect(x.hp1.cariTransaksi(x.panen)!.pengambilan, hasLength(2));
    });

    test('hasil gabungan tersimpan di database HP dan masih sama setelah aplikasi dibuka ulang', () async {
      final x = await siap();
      x.hp1.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 20000);
      x.hp2.catatPembayaran(x.ambil, tanggal: hariIni, jumlah: 20000);
      await x.hp1.selesaiMenyimpan;
      await x.hp2.selesaiMenyimpan;
      await sinkronBergantian(x.hp1, x.hp2);

      final lagi = await buka(); // database HP1 dibuka ulang
      final a = lagi.cariTransaksi(x.panen)!.cariPengambilan(x.ambil)!;
      expect(a.pembayaran, hasLength(2));
      expect(a.pembayaran.map((p) => p.id).toSet(), hasLength(2));
    });
  });

  group('gabungkanTransaksi', () {
    final awal = DateTime(2026, 11, 20, 8);
    Pembayaran bayar(String id, int jumlah) => Pembayaran(id: id, tanggal: DateTime(2026, 11, 21), jumlah: jumlah);
    Pengambilan ambil(String id, {int berat = 20, List<Pembayaran> pembayaran = const []}) =>
        Pengambilan(id: id, tanggal: DateTime(2026, 11, 20), beratKg: berat, hargaPerKg: 3000, pembayaran: pembayaran);
    Transaksi panen({int berat = 100, List<Pengambilan> pengambilan = const []}) => Transaksi(
      id: 't1',
      nomor: 'PJ-001',
      komoditas: 'Sawi',
      tanggalPanen: awal,
      beratPanenKg: berat,
      pengambilan: pengambilan,
    );
    final lama = DateTime(2026, 11, 20, 9);
    final baru = DateTime(2026, 11, 20, 10);

    test('menggabungkan dua kali memberi hasil yang sama (idempoten dan tidak bergantung urutan)', () {
      final dasar = panen(pengambilan: [ambil('a1')]);
      final l = panen(
        pengambilan: [
          ambil('a1', pembayaran: [bayar('b1', 100)]),
          ambil('a2'),
        ],
      );
      final s = panen(
        berat: 110,
        pengambilan: [
          ambil('a1', pembayaran: [bayar('b2', 200)]),
          ambil('a3'),
        ],
      );
      final g1 = gabungkanTransaksi(lokal: l, server: s, dasar: dasar, lokalDiubah: lama, serverDiubah: baru);
      final g2 = gabungkanTransaksi(lokal: g1, server: s, dasar: dasar, lokalDiubah: baru, serverDiubah: baru);
      final g3 = gabungkanTransaksi(lokal: s, server: l, dasar: dasar, lokalDiubah: baru, serverDiubah: lama);
      expect(samaIsi(g1, g2), isTrue);
      expect(samaIsi(g1, g3), isTrue);
      expect(g1.pengambilan.map((a) => a.id).toSet(), {'a1', 'a2', 'a3'});
      expect(g1.cariPengambilan('a1')!.pembayaran.map((p) => p.id).toSet(), {'b1', 'b2'});
      expect(g1.beratPanenKg, 110); // hanya server yang mengubahnya dari dasar
    });

    test('field yang diubah di dua sisi menjadi berbeda: baris lebih baru menang; sama-sama waktu: server', () {
      final dasar = panen();
      final l = panen(berat: 90);
      final s = panen(berat: 120);
      expect(
        gabungkanTransaksi(lokal: l, server: s, dasar: dasar, lokalDiubah: baru, serverDiubah: lama).beratPanenKg,
        90,
      );
      expect(
        gabungkanTransaksi(lokal: l, server: s, dasar: dasar, lokalDiubah: lama, serverDiubah: baru).beratPanenKg,
        120,
      );
      expect(
        gabungkanTransaksi(lokal: l, server: s, dasar: dasar, lokalDiubah: lama, serverDiubah: lama).beratPanenKg,
        120,
      );
    });

    test('pengambilan yang sama diubah di satu sisi saja: perubahannya dipakai, bukan jam', () {
      final dasar = panen(pengambilan: [ambil('a1')]);
      final l = panen(pengambilan: [ambil('a1', berat: 25)]); // HP ini mengubah berat (lebih lama)
      final s = panen(
        pengambilan: [
          ambil('a1', pembayaran: [bayar('b1', 100)]),
        ],
      ); // server menambah bayar (lebih baru)
      final g = gabungkanTransaksi(lokal: l, server: s, dasar: dasar, lokalDiubah: lama, serverDiubah: baru);
      expect(g.cariPengambilan('a1')!.beratKg, 25);
      expect(g.cariPengambilan('a1')!.pembayaran, hasLength(1));
    });

    test('tanpa salinan dasar: isi field memakai baris yang lebih baru, daftar tetap digabung', () {
      final l = panen(berat: 90, pengambilan: [ambil('a1')]);
      final s = panen(berat: 120, pengambilan: [ambil('a2')]);
      final g = gabungkanTransaksi(lokal: l, server: s, lokalDiubah: lama, serverDiubah: baru);
      expect(g.beratPanenKg, 120);
      expect(g.pengambilan.map((a) => a.id).toSet(), {'a1', 'a2'});
    });
  });

  group('Database versi 5', () {
    test('pembayaran lama (tanpa kode) diberi kode tetap saat upgrade dari versi 4 dan tidak hilang', () async {
      final dir = Directory.systemTemp.createTempSync('maju_tani_v4_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/uji.db';

      // Buat database versi 5, isi, lalu kembalikan ke bentuk versi 4 (tanpa kolom kode dan tabel sinkron_dasar).
      var db = await Penyimpanan.buka(lokasi: path, factory: databaseFactoryFfi);
      final t = Transaksi(
        id: 't1',
        nomor: 'PJ-001',
        komoditas: 'Sawi',
        tanggalPanen: DateTime(2026, 11, 10),
        beratPanenKg: 100,
        pengambilan: [
          Pengambilan(
            id: 'a1',
            tanggal: DateTime(2026, 11, 11),
            beratKg: 40,
            hargaPerKg: 3000,
            pembayaran: [
              Pembayaran(id: 'x1', tanggal: DateTime(2026, 11, 12), jumlah: 20000),
              Pembayaran(id: 'x2', tanggal: DateTime(2026, 11, 12), jumlah: 20000),
              Pembayaran(id: 'x3', tanggal: DateTime(2026, 11, 13), jumlah: 30000),
            ],
          ),
        ],
      );
      await db.simpanTransaksi(t);
      await db.tutup();
      final mentah = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions());
      await mentah.execute('ALTER TABLE pembayaran DROP COLUMN kode');
      await mentah.execute('DROP TABLE sinkron_dasar');
      await mentah.execute('PRAGMA user_version = 4');
      await mentah.close();

      db = await Penyimpanan.buka(lokasi: path, factory: databaseFactoryFfi);
      final a = (await db.muat()).transaksi.single.cariPengambilan('a1')!;
      expect(a.pembayaran, hasLength(3));
      expect(a.totalDibayar, 70000);
      expect(a.pembayaran.map((p) => p.id).toSet(), hasLength(3));
      expect(a.pembayaran.every((p) => p.id.startsWith('lama:')), isTrue);
      // Kode yang sama dengan hasil membaca data lama dari server (JSON tanpa id).
      final dariServer = Pembayaran.dariLama('a1', [
        (tanggal: DateTime(2026, 11, 12), jumlah: 20000),
        (tanggal: DateTime(2026, 11, 12), jumlah: 20000),
        (tanggal: DateTime(2026, 11, 13), jumlah: 30000),
      ]);
      expect(a.pembayaran.map((p) => p.id).toSet(), dariServer.map((p) => p.id).toSet());
      await db.tutup();

      // Dibuka lagi: kode tetap.
      db = await Penyimpanan.buka(lokasi: path, factory: databaseFactoryFfi);
      final lagi = (await db.muat()).transaksi.single.cariPengambilan('a1')!;
      expect(lagi.pembayaran.map((p) => p.id).toSet(), a.pembayaran.map((p) => p.id).toSet());
      await db.tutup();
    });
  });
}
