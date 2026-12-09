import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:maju_tani/data/database.dart';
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
    store.lengkapiPenjualan(id, tanggal: DateTime.now(), beratKg: 45, hargaPerKg: 3000);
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
}
