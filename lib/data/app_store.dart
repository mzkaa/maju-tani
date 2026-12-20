import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart'
    show ChangeNotifier, DateUtils, ErrorDescription, FlutterError, FlutterErrorDetails;

import 'database.dart';
import 'dokumen.dart';
import 'format.dart';
import 'kata_sandi.dart';
import 'gabung.dart';
import 'piutang.dart';
import 'prakiraan.dart';
import 'riwayat_prakiraan.dart';
import 'server.dart';

import '../models/draft_panen.dart';
import '../models/harga_bulanan.dart';
import '../models/komoditas.dart';
import '../models/notifikasi.dart';
import '../models/ringkasan.dart';
import '../models/transaksi.dart';
import '../models/volume_bulanan.dart';
import 'sample_data.dart';

/// Ukuran huruf aplikasi (M30). Desain Figma memakai "Besar".
enum UkuranHuruf {
  sedang(0.9),
  besar(1),
  sangatBesar(1.15);

  const UkuranHuruf(this.skala);
  final double skala;
}

/// Ukuran seluruh tampilan (M30): memperkecil teks, kotak, ikon, dan jarak sekaligus.
/// Desain Figma = [normal]; bawaan aplikasi [sedang] supaya tidak terlalu besar di mata.
enum UkuranTampilan {
  kecil(0.8, 'Kecil'),
  sedang(0.88, 'Sedang'),
  normal(1, 'Normal');

  const UkuranTampilan(this.skala, this.label);
  final double skala;
  final String label;
}

/// Pilihan periode di Laporan.
enum PilihanPeriode { bulanIni, bulanLalu, pilihTanggal }

/// Sumber data aplikasi (Provider). Data dibaca dari memori; setiap
/// perubahan juga ditulis ke database lokal bila ada ([AppStore.dariDatabase]),
/// lalu disamakan dengan server Supabase bila tersambung ([sinkronkan]).
class AppStore extends ChangeNotifier {
  /// Data contoh di memori dengan tanggal tetap seperti Figma (test & pratinjau).
  AppStore()
    : _db = null,
      _server = null,
      _transaksi = List.of(SampleData.transaksi),
      _komoditas = List.of(SampleData.komoditas),
      _hariIniTetap = SampleData.hariIni,
      _periodeAwalTetap = SampleData.periodeAwal,
      _hargaContoh = SampleData.hargaBulanan,
      _namaPengguna = SampleData.namaPengguna,
      _sudahMasuk = true;

  /// Data dari database lokal; tanggal mengikuti jam HP. [server] null = tanpa server.
  AppStore.dariDatabase(Penyimpanan db, DataTersimpan data, {this._server})
    : _db = db,
      _transaksi = List.of(data.transaksi),
      _komoditas = List.of(data.komoditas),
      _hariIniTetap = null,
      _periodeAwalTetap = null,
      _hargaContoh = null,
      _akun = data.akun,
      _namaPengguna = data.akun?.namaPengguna,
      _sudahMasuk = data.akun != null && data.pengaturan[_kunciSesi] == '1' {
    ukuranHuruf = UkuranHuruf.values.asNameMap()[data.pengaturan[_kunciUkuranHuruf]] ?? ukuranHuruf;
    ukuranTampilan = UkuranTampilan.values.asNameMap()[data.pengaturan[_kunciUkuranTampilan]] ?? ukuranTampilan;
    _terakhirDicadangkan = DateTime.tryParse(data.pengaturan[_kunciCadangan] ?? '');
    _notifDibaca.addAll(data.notifDibaca);
    for (final g in jsonDecode(data.pengaturan[_kunciGantiNama] ?? '[]') as List) {
      _gantiNamaTertunda.add((g[0] as String, g[1] as String));
    }
  }

  final Penyimpanan? _db;
  final Server? _server;

  /// True bila aplikasi tersambung ke server Supabase (akun & data disalin ke server).
  bool get pakaiServer => _server != null;
  final List<Transaksi> _transaksi;
  final List<Komoditas> _komoditas;
  final DateTime? _hariIniTetap;
  final DateTime? _periodeAwalTetap;
  final Map<String, List<HargaBulanan>>? _hargaContoh;

  /// True bila memakai data contoh (tanpa database).
  bool get dataContoh => _db == null;

  DateTime get hariIni => _hariIniTetap ?? DateTime.now();

  /// Awal periode ringkasan & laporan; akhirnya [hariIni]. Biasanya tanggal 1 bulan ini;
  /// di data contoh 1 Okt – 5 Nov 2026, sama seperti angka di Figma.
  DateTime get periodeAwal => _periodeAwalTetap ?? DateTime(hariIni.year, hariIni.month);

  Future<void> _antrean = Future.value();

  /// Menulis ke database berurutan di belakang layar; galat dilaporkan ke log.
  void _tulis(Future<void> Function(Penyimpanan db) aksi) {
    final db = _db;
    if (db == null) return;
    _antrean = _antrean.then((_) => aksi(db)).catchError((Object e, StackTrace s) {
      _laporkan(e, s, 'saat menyimpan ke database');
    });
  }

  static void _laporkan(Object e, StackTrace s, String konteks) =>
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, context: ErrorDescription(konteks)));

  /// Selesai saat semua perubahan sudah tertulis ke database.
  Future<void> get selesaiMenyimpan => _antrean;

  /// Nama di sapaan Beranda & Akun: nama pengguna akun (data contoh: "Pak Pemilik").
  String get namaPemilik => dataContoh ? SampleData.namaPemilik : (_namaPengguna ?? '');

  // ---------------------------------------------------------------------------
  // Akun (M01, M15, M23). Satu akun masuk pada satu waktu; dengan server boleh banyak akun
  // (masing-masing datanya sendiri), dan data di HP ikut akun yang terakhir masuk.

  static const _kunciSesi = 'sesi_masuk';

  AkunTersimpan? _akun;
  String? _namaPengguna;
  bool _sudahMasuk;

  /// Kata sandi akun contoh (hanya untuk data contoh, tanpa database).
  String _sandiContoh = SampleData.kataSandi;

  String? get namaPengguna => _namaPengguna;

  /// False saat belum ada akun di HP ini. Tanpa server, layar Masuk lalu meminta membuat akun.
  bool get punyaAkun => _namaPengguna != null;

  bool get sudahMasuk => _sudahMasuk;

  /// Nama pengguna tidak membedakan huruf besar/kecil.
  static String _rapikan(String nama) => nama.trim().toLowerCase();

  static const _salahMasuk = 'Nama pengguna atau kata sandi salah';

  /// Membuat akun pemilik (di server bila tersambung). Mengembalikan pesan galat, atau null bila berhasil.
  Future<String?> buatAkun(String nama, String sandi) async {
    final n = _rapikan(nama);
    final server = _server;
    if (server != null) {
      await _keluarBerjalan;
      final galat = await server.daftar(n, sandi);
      if (galat != null) return galat;
      if (await server.masuk(n, sandi) != HasilMasuk.berhasil) return 'Akun dibuat, tapi gagal masuk. Coba Masuk lagi.';
      await _kosongkanBilaGantiAkun(n);
    }
    await _simpanSandi(sandi, namaPengguna: n);
    _aturSesi(true);
    unawaited(sinkronkan());
    return null;
  }

  /// Mengembalikan pesan galat, atau null bila berhasil. Dengan server, akun diperiksa di server;
  /// bila tidak ada internet, dipakai akun yang terakhir masuk di HP ini.
  Future<String?> masuk(String nama, String sandi) async {
    final n = _rapikan(nama);
    final server = _server;
    if (server != null) {
      await _keluarBerjalan;
      switch (await server.masuk(n, sandi)) {
        case HasilMasuk.berhasil:
          await _kosongkanBilaGantiAkun(n);
          // Disimpan juga di HP supaya tetap bisa masuk saat tidak ada internet.
          if (n != _namaPengguna || !await _sandiCocok(sandi)) await _simpanSandi(sandi, namaPengguna: n);
          _aturSesi(true);
          unawaited(sinkronkan());
          return null;
        case HasilMasuk.salah:
          return _salahMasuk;
        case HasilMasuk.gagalTerhubung:
          if (!punyaAkun) return 'Tidak tersambung ke internet. Coba lagi.';
      }
    } else if (!punyaAkun) {
      return 'Belum ada akun di perangkat ini. Buat akun dulu.';
    }
    if (n != _namaPengguna || !await _sandiCocok(sandi)) return _salahMasuk;
    _aturSesi(true);
    return null;
  }

  /// Dengan server, data dikirim dulu (bila ada internet) sebelum sesi server ditutup,
  /// karena akun lain yang masuk berikutnya akan mengosongkan data di HP ini.
  void keluar() {
    _aturSesi(false);
    final server = _server;
    if (server == null) return;
    _jedaSinkron?.cancel();
    _keluarBerjalan = () async {
      await _sinkronBerjalan;
      await _sinkronSekali(walauKeluar: true);
      await server.keluar();
    }();
  }

  /// Selesai saat data terakhir terkirim dan sesi server ditutup; ditunggu sebelum masuk lagi
  /// supaya data akun lama tidak terkirim lewat sesi akun baru.
  Future<void> _keluarBerjalan = Future.value();

  /// Akun lain masuk di HP ini: catatan akun sebelumnya dihapus dari HP supaya tidak ikut
  /// terkirim ke akun baru. Data akun baru lalu diunduh dari server lewat [sinkronkan].
  Future<void> _kosongkanBilaGantiAkun(String nama) async {
    if (_namaPengguna == null || _namaPengguna == nama) return;
    _jedaSinkron?.cancel();
    await _sinkronBerjalan;
    _transaksi.clear();
    _komoditas
      ..clear()
      ..addAll([for (final n in Penyimpanan.komoditasAwal) Komoditas(nama: n)]);
    _notifDibaca.clear();
    _gantiNamaTertunda.clear();
    _draft = null;
    _versiLokal++;
    _tulis((db) async {
      await db.kosongkanData();
      await db.hapusPengaturan(_kunciGantiNama);
    });
    await selesaiMenyimpan;
    notifyListeners();
  }

  /// Mengembalikan pesan galat, atau null bila berhasil. Dengan server perlu internet.
  Future<String?> ubahSandi(String lama, String baru) async {
    final server = _server;
    if (server != null) {
      switch (await server.masuk(_namaPengguna!, lama)) {
        case HasilMasuk.salah:
          return 'Kata sandi lama salah';
        case HasilMasuk.gagalTerhubung:
          return 'Perlu internet untuk mengganti kata sandi';
        case HasilMasuk.berhasil:
          try {
            await server.ubahSandi(baru);
          } catch (_) {
            return 'Gagal mengganti kata sandi. Coba lagi.';
          }
      }
    } else if (!await _sandiCocok(lama)) {
      return 'Kata sandi lama salah';
    }
    await _simpanSandi(baru, namaPengguna: _namaPengguna!);
    return null;
  }

  Future<bool> _sandiCocok(String sandi) async {
    if (dataContoh) return sandi == _sandiContoh;
    final akun = _akun;
    return akun != null && KataSandi.sama(await KataSandi.hash(sandi, akun.garam), akun.hashSandi);
  }

  Future<void> _simpanSandi(String sandi, {required String namaPengguna}) async {
    _namaPengguna = namaPengguna;
    if (dataContoh) {
      _sandiContoh = sandi;
      return;
    }
    final garam = KataSandi.garamBaru();
    final akun = (namaPengguna: namaPengguna, garam: garam, hashSandi: await KataSandi.hash(sandi, garam));
    _akun = akun;
    _tulis((db) => db.simpanAkun(akun));
  }

  void _aturSesi(bool masuk) {
    _sudahMasuk = masuk;
    _tulis((db) => masuk ? db.simpanPengaturan(_kunciSesi, '1') : db.hapusPengaturan(_kunciSesi));
    notifyListeners();
  }

  List<Transaksi> get transaksi => List.unmodifiable(_transaksi);

  Transaksi? cariTransaksi(String id) {
    for (final t in _transaksi) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Satu pengambilan beserta panen asalnya; null bila tidak ada.
  Tagihan? cariPengambilan(String id) {
    for (final t in _transaksi) {
      final a = t.cariPengambilan(id);
      if (a != null) return Tagihan(panen: t, ambil: a);
    }
    return null;
  }

  /// Nama pengepul yang pernah dicatat (satu per nama), yang terbaru dulu.
  List<String> get namaPengepul {
    final semua = [
      for (final t in _transaksi)
        for (final a in t.pengambilan)
          if ((a.pengepul ?? '').trim().isNotEmpty) a,
    ]..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final lihat = <String>{};
    return [
      for (final a in semua)
        if (lihat.add(Piutang.kunci(a.pengepul))) a.pengepul!.trim(),
    ];
  }

  // ---------------------------------------------------------------------------
  // Stok: panen yang belum diambil pengepul

  /// Total sisa stok semua sayur (kg).
  int get stokTotalKg => _transaksi.fold(0, (s, t) => s + math.max(0, t.stokKg));

  /// Panen yang masih punya stok; yang paling lama dipanen di atas (sebaiknya diambil dulu).
  List<Transaksi> get panenBerstok => [
    for (final t in _transaksi)
      if (t.stokKg > 0) t,
  ]..sort((a, b) => a.tanggalPanen.compareTo(b.tanggalPanen));

  /// Sisa stok per sayur, terbanyak dulu.
  List<({String nama, int kg})> get stokPerSayur {
    final kg = <String, int>{};
    for (final t in panenBerstok) {
      kg[t.komoditas] = (kg[t.komoditas] ?? 0) + t.stokKg;
    }
    return [for (final e in kg.entries) (nama: e.key, kg: e.value)]..sort((a, b) => b.kg.compareTo(a.kg));
  }

  bool _dalamPeriode(DateTime d) => !d.isBefore(periodeAwal) && !d.isAfter(hariIni.add(const Duration(days: 1)));

  // ---------------------------------------------------------------------------
  // Ringkasan Beranda & Laporan (dalam periode)

  /// Uang yang sudah diterima.
  int get uangMasuk =>
      _transaksi.expand((t) => t.pembayaran).where((p) => _dalamPeriode(p.tanggal)).fold(0, (s, p) => s + p.jumlah);

  /// Total tagihan yang belum dibayar pembeli.
  int get belumDibayar => _transaksi.fold(0, (s, t) => s + (t.sudahDijual ? t.sisaTagihan : 0));

  /// Bagian penjualan yang sudah dibayar (cincin Beranda). Dihitung per catatan: penjualan dalam periode
  /// ditambah penjualan lama yang tagihannya masih ada, supaya pembilang & penyebut memakai catatan yang sama.
  double get persenSudahMasuk {
    var total = 0, dibayar = 0;
    for (final t in _transaksi) {
      for (final a in t.pengambilan) {
        if (!_dalamPeriode(a.tanggal) && a.sisa <= 0) continue;
        total += a.total;
        dibayar += a.totalDibayar;
      }
    }
    return total == 0 ? 0 : (dibayar / total).clamp(0, 1);
  }

  /// Total berat panen.
  int get hasilPanenKg => _transaksi.where((t) => _dalamPeriode(t.tanggalPanen)).fold(0, (s, t) => s + t.beratPanenKg);

  int jumlahStatus(StatusTransaksi s) => _transaksi.where((t) => t.status == s).length;

  int get jumlahBelumLunas =>
      jumlahStatus(StatusTransaksi.menungguPembayaran) + jumlahStatus(StatusTransaksi.dibayarSebagian);

  /// Utang pengepul (M32): catatan belum lunas dikelompokkan per pembeli, sisa terbesar dulu.
  List<PiutangPengepul> get piutangPengepul => Piutang.hitung(_transaksi);

  /// Satu pengepul menurut [PiutangPengepul.kunci]; null bila sudah lunas semua.
  PiutangPengepul? piutangDari(String kunci) => piutangPengepul.where((p) => p.kunci == kunci).firstOrNull;

  /// Urutan tampil: belum dijual, belum dibayar, dibayar sebagian, lalu lunas; terbaru dulu.
  int _urutan(Transaksi a, Transaksi b) {
    final s = a.status.index.compareTo(b.status.index);
    return s != 0 ? s : b.tanggalPanen.compareTo(a.tanggalPanen);
  }

  /// Catatan yang perlu diurus (belum lunas).
  List<Transaksi> get perluDiurus => _transaksi.where((t) => t.status != StatusTransaksi.lunas).toList()..sort(_urutan);

  /// Catatan pertama yang menunggu status tertentu (untuk menu cepat).
  Transaksi? pertamaDenganStatus(Set<StatusTransaksi> status) {
    for (final t in perluDiurus) {
      if (status.contains(t.status)) return t;
    }
    return null;
  }

  /// Semua catatan untuk Riwayat.
  List<Transaksi> get riwayat => List.of(_transaksi)..sort(_urutan);

  /// Komoditas aktif pertama yang punya cukup riwayat harga untuk grafik (Beranda).
  String? get sayurHargaBeranda =>
      sayurDenganRiwayatHarga.where((s) => bulanPrakiraan(s) != null).firstOrNull ??
      sayurDenganRiwayatHarga.firstOrNull;

  /// Komoditas aktif yang memiliki setidaknya satu catatan harga valid.
  List<String> get sayurDenganRiwayatHarga => [
    for (final k in komoditasAktif)
      if (riwayatHarga(k.nama).isNotEmpty) k.nama,
  ];

  List<HargaBulanan> riwayatHarga(String komoditas) =>
      _hargaContoh?[komoditas] ?? RiwayatPrakiraan.harga(_transaksiSayur(komoditas), hariIni);

  /// Harga tiap pengambilan (bukan rata-rata bulanan), untuk grafik garis saat data bulanan belum cukup.
  List<({DateTime tanggal, int hargaPerKg})> hargaPerPengambilan(String komoditas) =>
      RiwayatPrakiraan.hargaPerPengambilan(_transaksiSayur(komoditas), hariIni);

  /// Target adalah bulan berjalan, setelah bulan kalender terakhir yang selesai.
  /// Catatan pada bulan ini tetap ditampilkan sebagai sementara, tidak melatih model.
  DateTime get targetPrakiraan => RiwayatPrakiraan.awalBulan(hariIni);

  List<HargaBulanan> dataPrakiraanHarga(String komoditas) =>
      RiwayatPrakiraan.berurutan(riwayatHarga(komoditas), (h) => h.bulan, targetPrakiraan);

  int jumlahPenjualanTidakValid(String komoditas) => _transaksiSayur(komoditas).fold<int>(
    0,
    (jumlah, t) => jumlah + t.pengambilan.where((p) => !RiwayatPrakiraan.pengambilanValid(t, p, hariIni)).length,
  );

  /// Jumlah bulan lengkap berurutan (sampai bulan lalu) yang bisa dipakai model.
  int jumlahBulanPrakiraan(String komoditas) => dataPrakiraanHarga(komoditas).length;

  HasilPrakiraan? prakiraanHarga(String komoditas) =>
      Prakiraan.hitung([for (final h in dataPrakiraanHarga(komoditas)) h.hargaPerKg]);

  DateTime? bulanPrakiraan(String komoditas) =>
      dataPrakiraanHarga(komoditas).length >= Prakiraan.minimumData ? targetPrakiraan : null;

  /// Berat panen (kg) per bulan lengkap. Bulan tanpa catatan tidak diasumsikan nol.
  List<VolumeBulanan> riwayatPanen(String komoditas) {
    final perBulan = <DateTime, int>{};
    for (final t in _transaksiSayur(komoditas)) {
      final bulan = RiwayatPrakiraan.awalBulan(t.tanggalPanen);
      if (!bulan.isBefore(targetPrakiraan) || t.beratPanenKg <= 0) continue;
      perBulan[bulan] = (perBulan[bulan] ?? 0) + t.beratPanenKg;
    }
    final bulan = perBulan.keys.toList()..sort();
    return [for (final b in bulan.skip(math.max(0, bulan.length - 6))) VolumeBulanan(bulan: b, beratKg: perBulan[b]!)];
  }

  /// Harga dan panen harus diperkirakan untuk bulan kalender yang sama.
  HasilPrakiraan? prakiraanPanen(String komoditas) {
    if (bulanPrakiraan(komoditas) == null) return null;
    final riwayat = RiwayatPrakiraan.berurutan(riwayatPanen(komoditas), (v) => v.bulan, targetPrakiraan);
    return Prakiraan.hitung([for (final v in riwayat) v.beratKg]);
  }

  // ---------------------------------------------------------------------------
  // Penjualan & pembayaran (M09, M10)

  /// Waktu kejadian: tanggal yang dipilih + jam saat ini.
  DateTime _waktu(DateTime tanggal) => DateTime(tanggal.year, tanggal.month, tanggal.day, hariIni.hour, hariIni.minute);

  void _ganti(String id, Transaksi Function(Transaksi t) ubah) {
    final i = _transaksi.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final baru = _transaksi[i] = ubah(_transaksi[i]);
    _tulis((db) => db.simpanTransaksi(baru));
    _berubah();
  }

  /// M09: pengepul mengambil [beratKg] dari stok panen [id]; menjadi tagihan baru (Menunggu Pembayaran).
  /// Mengembalikan id pengambilan, atau null bila panen tidak ada atau beratnya melebihi stok.
  String? catatPengambilan(
    String id, {
    String? pengepul,
    required DateTime tanggal,
    required int beratKg,
    required int hargaPerKg,
  }) {
    final t = cariTransaksi(id);
    if (t == null || beratKg <= 0 || beratKg > t.stokKg || hargaPerKg <= 0) return null;
    final nama = (pengepul ?? '').trim();
    final baru = Pengambilan(
      id: 'a${DateTime.now().microsecondsSinceEpoch}',
      pengepul: nama.isEmpty ? null : nama,
      tanggal: _waktu(tanggal),
      beratKg: beratKg,
      hargaPerKg: hargaPerKg,
    );
    _ganti(id, (t) => t.copyWith(pengambilan: [...t.pengambilan, baru]));
    return baru.id;
  }

  /// M10: menambah satu pembayaran (cicilan atau pelunasan) pada pengambilan [pengambilanId].
  void catatPembayaran(String pengambilanId, {required DateTime tanggal, required int jumlah}) {
    final t = cariPengambilan(pengambilanId)?.panen;
    if (t == null) return;
    _ganti(
      t.id,
      (t) => t.copyWith(
        pengambilan: [
          for (final a in t.pengambilan)
            a.id == pengambilanId
                ? a.copyWith(
                    pembayaran: [
                      ...a.pembayaran,
                      Pembayaran.baru(tanggal: _waktu(tanggal), jumlah: jumlah),
                    ],
                  )
                : a,
        ],
      ),
    );
  }

  /// Angka Laporan antara [awal] dan [akhir] (termasuk): pengambilan dan pembayaran menurut tanggalnya sendiri,
  /// belum dibayar dan stok sampai hari ini. Lihat [RingkasanPeriode].
  RingkasanPeriode ringkasan(DateTime awal, DateTime akhir) => RingkasanPeriode.hitung(_transaksi, awal, akhir);

  // ---------------------------------------------------------------------------
  // Periode laporan (M11, M24)

  PilihanPeriode pilihanPeriode = PilihanPeriode.bulanIni;
  DateTime? _pilihAwal;
  DateTime? _pilihAkhir;

  /// "Bulan ini" di data contoh = [periodeAwal] – [hariIni] (1 Okt – 5 Nov 2026), seperti di Figma.
  (DateTime, DateTime) get periodeLaporan => switch (pilihanPeriode) {
    PilihanPeriode.bulanIni => (periodeAwal, hariIni),
    PilihanPeriode.bulanLalu => (
      DateTime(hariIni.year, hariIni.month - 1, 1),
      DateTime(hariIni.year, hariIni.month, 0),
    ),
    PilihanPeriode.pilihTanggal => (_pilihAwal ?? periodeAwal, _pilihAkhir ?? hariIni),
  };

  void aturPeriode(PilihanPeriode p, {DateTime? awal, DateTime? akhir}) {
    pilihanPeriode = p;
    if (awal != null) _pilihAwal = awal;
    if (akhir != null) _pilihAkhir = akhir;
    notifyListeners();
  }

  /// M18: mengubah data panen dan pengambilannya. [pengambilan] = daftar lengkap setelah diubah.
  void ubahTransaksi(
    String id, {
    required DateTime tanggalPanen,
    required int beratPanenKg,
    required List<Pengambilan> pengambilan,
  }) => _ganti(id, (t) => t.copyWith(tanggalPanen: tanggalPanen, beratPanenKg: beratPanenKg, pengambilan: pengambilan));

  // ---------------------------------------------------------------------------
  // Notifikasi (M16)

  final _notifDibaca = <String>{};

  /// Pemberitahuan dari data: belum dijual, belum dibayar, dan pembayaran 3 hari terakhir.
  List<Notifikasi> get notifikasi {
    int hari(DateTime d) => DateUtils.dateOnly(hariIni).difference(DateUtils.dateOnly(d)).inDays;
    final hasil = <Notifikasi>[
      for (final t in perluDiurus) ...[
        if (t.status == StatusTransaksi.menungguPenjualan)
          Notifikasi(
            id: 'jual-${t.id}',
            jenis: JenisNotifikasi.belumDijual,
            judul: '${t.komoditas} ${t.beratPanenKg} kg belum ada yang ambil',
            keterangan: 'Tekan untuk catat pengambilan · ${hari(t.tanggalPanen)} hari lalu',
            transaksiId: t.id,
          ),
        for (final a in t.pengambilan)
          if (a.status == StatusTransaksi.menungguPembayaran)
            Notifikasi(
              id: 'bayar-${a.id}',
              jenis: JenisNotifikasi.belumDibayar,
              judul: '${t.komoditas} ${Format.rupiah(a.sisa)} belum dibayar',
              keterangan: '${a.pengepul ?? '-'} · sudah ${hari(a.tanggal)} hari',
              transaksiId: t.id,
              pengambilanId: a.id,
            ),
      ],
      for (final t in _transaksi)
        for (final a in t.pengambilan)
          for (final p in a.pembayaran)
            if (hari(p.tanggal) <= 3)
              Notifikasi(
                id: 'masuk-${t.id}-${t.pembayaran.indexOf(p)}',
                jenis: JenisNotifikasi.pembayaranMasuk,
                judul: 'Pembayaran ${t.komoditas} masuk',
                keterangan:
                    '${Format.rupiah(p.jumlah)} dari ${a.pengepul ?? '-'} · ${Format.tanggalPendekTanpaNol(p.tanggal)}',
                transaksiId: t.id,
                pengambilanId: a.id,
                dibacaAwal: true,
              ),
    ];
    return [for (final n in hasil) n.denganDibaca(n.dibacaAwal || _notifDibaca.contains(n.id))];
  }

  void tandaiDibaca(String id) {
    if (!_notifDibaca.add(id)) return;
    _tulis((db) => db.tandaiNotifDibaca(id));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Sinkronisasi server

  static const _kunciGantiNama = 'ganti_nama_tertunda';

  /// Nama komoditas yang diganti tapi belum dikirim ke server (lama, baru).
  final List<(String, String)> _gantiNamaTertunda = [];

  /// Bertambah setiap ada perubahan data di HP; dipakai untuk tahu ada perubahan saat sinkronisasi.
  int _versiLokal = 0;
  Timer? _jedaSinkron;
  Future<void>? _sinkronBerjalan;
  bool _sinkronLagi = false;

  void _simpanGantiNama() => _tulis(
    (db) => db.simpanPengaturan(
      _kunciGantiNama,
      jsonEncode([
        for (final (a, b) in _gantiNamaTertunda) [a, b],
      ]),
    ),
  );

  /// Data diubah di HP: tampilan diperbarui dan server disamakan sebentar lagi.
  void _berubah() {
    _versiLokal++;
    notifyListeners();
    if (_server == null) return;
    _jedaSinkron?.cancel();
    _jedaSinkron = Timer(const Duration(seconds: 2), sinkronkan);
  }

  /// Menyamakan data HP dan server. Untuk tiap catatan/komoditas, versi yang terakhir diubah
  /// yang dipakai; yang hanya ada di satu sisi disalin ke sisi lain. Bila gagal (mis. tidak ada
  /// internet) data tetap aman di HP dan dicoba lagi pada perubahan atau pembukaan berikutnya.
  /// Bila dipanggil saat sinkronisasi masih berjalan, diulang sekali lagi setelahnya.
  Future<void> sinkronkan() {
    final berjalan = _sinkronBerjalan;
    if (berjalan != null) {
      _sinkronLagi = true;
      return berjalan;
    }
    return _sinkronBerjalan = () async {
      do {
        _sinkronLagi = false;
        await _sinkronSekali();
      } while (_sinkronLagi);
    }().whenComplete(() => _sinkronBerjalan = null);
  }

  /// Salinan terakhir yang tersinkron, dibaca dari database HP; yang rusak dilewati (dianggap belum ada).
  static Map<String, Transaksi> _bacaDasar(Map<String, String> json) {
    final hasil = <String, Transaksi>{};
    json.forEach((id, isi) {
      try {
        hasil[id] = Server.keTransaksi(jsonDecode(isi) as Map<String, dynamic>);
      } catch (_) {}
    });
    return hasil;
  }

  static String _jsonDasar(Transaksi t) => jsonEncode(Server.dariTransaksi((data: t, diubah: DateTime.now())));

  /// [walauKeluar]: sinkronisasi terakhir saat [keluar], sesudah sesi di HP ditutup.
  Future<void> _sinkronSekali({bool walauKeluar = false}) async {
    final server = _server;
    final db = _db;
    if (server == null || db == null || !(_sudahMasuk || walauKeluar) || !server.sudahMasuk) return;
    try {
      while (_gantiNamaTertunda.isNotEmpty) {
        final (lama, baru) = _gantiNamaTertunda.first;
        await server.gantiNamaKomoditas(lama, baru);
        _gantiNamaTertunda.removeAt(0);
        _simpanGantiNama();
      }

      await selesaiMenyimpan;
      final versi = _versiLokal;
      final lokal = await db.waktuDiubah();
      final dasar = _bacaDasar(await db.muatDasar());
      final dariServer = await server.unduh();
      // Ada perubahan di HP selama mengunduh: ulangi supaya perubahan itu tidak tertimpa.
      if (versi != _versiLokal) {
        _sinkronLagi = true;
        return;
      }

      // Catatan panen: digabung, bukan ditimpa (lihat gabungkanTransaksi). Yang isinya sudah sama dilewati,
      // jadi menyinkron berulang tidak mengubah apa pun.
      var adaBaru = false;
      final unggah = <Berwaktu<Transaksi>>[];
      final dasarBaru = <String, Transaksi>{}; // salinan yang kini sama dengan server
      final idDiServer = <String>{};
      for (final b in dariServer.transaksi) {
        final id = b.data.id;
        idDiServer.add(id);
        final i = _transaksi.indexWhere((t) => t.id == id);
        if (i < 0) {
          _transaksi.add(b.data);
          _tulis((db) => db.simpanTransaksi(b.data, diubah: b.diubah));
          dasarBaru[id] = b.data;
          adaBaru = true;
          continue;
        }
        final diHp = _transaksi[i];
        if (samaIsi(diHp, b.data)) {
          dasarBaru[id] = b.data;
          continue;
        }
        final waktuHp = lokal.transaksi[id] ?? DateTime.fromMillisecondsSinceEpoch(0);
        final gabungan = gabungkanTransaksi(
          lokal: diHp,
          server: b.data,
          dasar: dasar[id],
          lokalDiubah: waktuHp,
          serverDiubah: b.diubah,
        );
        _transaksi[i] = gabungan;
        if (samaIsi(gabungan, b.data)) {
          // Server sudah memuat semuanya: HP ikut server.
          _tulis((db) => db.simpanTransaksi(gabungan, diubah: b.diubah));
          dasarBaru[id] = b.data;
        } else {
          // Ada yang belum ada di server (dari HP ini): simpan gabungannya di HP dan kirim. Waktunya perubahan
          // terbaru yang ada di dalamnya, bukan jam sinkron, supaya sinkron tidak mengalahkan edit yang lebih baru
          // di HP lain.
          final waktu = waktuHp.isAfter(b.diubah) ? waktuHp : b.diubah;
          _tulis((db) => db.simpanTransaksi(gabungan, diubah: waktu));
          unggah.add((data: gabungan, diubah: waktu));
        }
        adaBaru = true;
      }
      for (final t in _transaksi) {
        final w = lokal.transaksi[t.id];
        if (!idDiServer.contains(t.id) && w != null) unggah.add((data: t, diubah: w));
      }

      final waktuServerK = <String, DateTime>{};
      for (final b in dariServer.komoditas) {
        waktuServerK[b.data.nama] = b.diubah;
        final w = lokal.komoditas[b.data.nama];
        if (w != null && !b.diubah.isAfter(w)) continue;
        final i = _komoditas.indexWhere((k) => k.nama == b.data.nama);
        i < 0 ? _komoditas.add(b.data) : _komoditas[i] = b.data;
        _tulis((db) => db.simpanKomoditas(b.data, diubah: b.diubah));
        adaBaru = true;
      }
      if (adaBaru) notifyListeners();

      // HP -> server
      bool lebihBaru(DateTime? diHp, DateTime? diServer) =>
          diHp != null && (diServer == null || diHp.isAfter(diServer));
      await server.unggahTransaksi(unggah);
      for (final b in unggah) {
        dasarBaru[b.data.id] = b.data;
      }
      _tulis(
        (db) => db.simpanDasar({
          for (final e in dasarBaru.entries)
            if (dasar[e.key] == null || !samaIsi(dasar[e.key]!, e.value)) e.key: _jsonDasar(e.value),
        }),
      );
      await server.unggahKomoditas([
        for (final (i, k) in _komoditas.indexed)
          if (lebihBaru(lokal.komoditas[k.nama], waktuServerK[k.nama]))
            (data: k, diubah: lokal.komoditas[k.nama]!, urutan: i),
      ]);
    } catch (e, s) {
      _laporkan(e, s, 'saat sinkronisasi dengan server');
    }
  }

  // ---------------------------------------------------------------------------
  // Pengaturan (M30)

  static const _kunciUkuranHuruf = 'ukuran_huruf';

  UkuranHuruf ukuranHuruf = UkuranHuruf.besar;

  void aturUkuranHuruf(UkuranHuruf u) {
    ukuranHuruf = u;
    _tulis((db) => db.simpanPengaturan(_kunciUkuranHuruf, u.name));
    notifyListeners();
  }

  static const _kunciUkuranTampilan = 'ukuran_tampilan';

  UkuranTampilan ukuranTampilan = UkuranTampilan.sedang;

  void aturUkuranTampilan(UkuranTampilan u) {
    ukuranTampilan = u;
    _tulis((db) => db.simpanPengaturan(_kunciUkuranTampilan, u.name));
    notifyListeners();
  }

  static const _kunciCadangan = 'terakhir_dicadangkan';

  DateTime? _terakhirDicadangkan;

  /// Null = belum pernah dicadangkan.
  DateTime? get terakhirDicadangkan => dataContoh ? SampleData.terakhirDicadangkan : _terakhirDicadangkan;

  /// Isi database setelah semua perubahan tertulis; null untuk data contoh.
  Future<Uint8List?> dataCadangan() async {
    await selesaiMenyimpan;
    return _db?.cadangan();
  }

  void tandaiDicadangkan() {
    final sekarang = DateTime.now();
    _terakhirDicadangkan = sekarang;
    _tulis((db) => db.simpanPengaturan(_kunciCadangan, sekarang.toIso8601String()));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cetak & Unduh (M25–M27)

  JenisDokumen jenisDokumen = JenisDokumen.penjualan;
  bool formatPdf = true;

  void aturDokumen({JenisDokumen? jenis, bool? pdf}) {
    if (jenis != null) jenisDokumen = jenis;
    if (pdf != null) formatPdf = pdf;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Komoditas

  List<Komoditas> get komoditas => List.unmodifiable(_komoditas);

  Iterable<Transaksi> _transaksiSayur(String nama) => _transaksi.where((t) => t.komoditas == nama);

  int kaliPanen(String nama) => _transaksiSayur(nama).length;

  int totalPanenKg(String nama) => _transaksiSayur(nama).fold(0, (s, t) => s + t.beratPanenKg);

  /// Harga jual terbaru; bila belum pernah terjual, pakai harga acuan komoditas.
  int? hargaTerakhir(String nama) {
    final terjual = _transaksiSayur(nama).where((t) => t.sudahDijual).toList()
      ..sort((a, b) => b.tanggalJual!.compareTo(a.tanggalJual!));
    if (terjual.isNotEmpty) return terjual.first.hargaPerKg;
    for (final k in _komoditas) {
      if (k.nama == nama) return k.hargaAcuan;
    }
    return null;
  }

  void tambahKomoditas(Komoditas k) {
    _komoditas.add(k);
    _tulis((db) => db.tambahKomoditas(k));
    _berubah();
  }

  /// Bila namanya berubah, catatan panen komoditas itu ikut memakai nama baru.
  void ubahKomoditas(String namaLama, Komoditas baru) {
    final i = _komoditas.indexWhere((k) => k.nama == namaLama);
    if (i < 0) return;
    _komoditas[i] = baru;
    if (baru.nama != namaLama) {
      for (final (j, t) in _transaksi.indexed) {
        if (t.komoditas == namaLama) _transaksi[j] = t.copyWith(komoditas: baru.nama);
      }
    }
    _tulis((db) => db.ubahKomoditas(namaLama, baru));
    if (baru.nama != namaLama && pakaiServer) {
      _gantiNamaTertunda.add((namaLama, baru.nama));
      _simpanGantiNama();
    }
    _berubah();
  }

  /// Saringan daftar komoditas (M12, diatur di M29): null = semua, true = aktif, false = nonaktif.
  bool? saringKomoditas;

  void aturSaringKomoditas(bool? aktif) {
    saringKomoditas = aktif;
    notifyListeners();
  }

  /// Komoditas yang ditampilkan saat Catat Panen.
  List<Komoditas> get komoditasAktif => _komoditas.where((k) => k.aktif).toList();

  // ---------------------------------------------------------------------------
  // Catat Panen (M05–M08)

  DraftPanen? _draft;

  /// Isian Catat Panen yang sedang berjalan. Di data contoh terisi seperti di Figma.
  DraftPanen get draftPanen => _draft ??= DraftPanen(
    komoditas: komoditasAktif.firstOrNull?.nama ?? '',
    tanggal: hariIni,
    beratKg: dataContoh ? SampleData.contohBeratPanen : null,
  );

  /// Sayur di draft masih ada di daftar komoditas aktif (bisa berubah bila komoditas diganti/dinonaktifkan).
  bool get sayurDraftSah => komoditasAktif.any((k) => k.nama == draftPanen.komoditas);

  /// Draft siap disimpan: sayur sah dan berat sudah diisi.
  bool get draftSiap => sayurDraftSah && (draftPanen.beratKg ?? 0) > 0;

  void ubahDraft(void Function(DraftPanen d) ubah) {
    ubah(draftPanen);
    notifyListeners();
  }

  /// Menyimpan draft sebagai panen baru yang masuk stok; mengembalikan id-nya.
  String simpanPanen() {
    final d = draftPanen;
    final angka = _transaksi.map((t) => int.tryParse(t.nomor.substring(3)) ?? 0).fold(0, math.max) + 1;
    // Unik antar-HP (data digabung di server); waktu nyata, bukan [hariIni] yang tetap di data contoh.
    final id = 't${DateTime.now().microsecondsSinceEpoch}';
    _transaksi.add(
      Transaksi(
        id: id,
        nomor: 'PJ-${angka.toString().padLeft(3, '0')}',
        komoditas: d.komoditas,
        tanggalPanen: DateTime(d.tanggal.year, d.tanggal.month, d.tanggal.day, hariIni.hour, hariIni.minute),
        beratPanenKg: d.beratKg ?? 0,
      ),
    );
    _draft = null;
    final baru = _transaksi.last;
    _tulis((db) => db.simpanTransaksi(baru));
    _berubah();
    return id;
  }

  /// Mulai Catat Panen dari awal (tombol "Catat Panen Lagi").
  void mulaiPanenBaru() {
    _draft = null;
    notifyListeners();
  }
}
