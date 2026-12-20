import '../data/piutang.dart';
import 'transaksi.dart';

/// Satu sayur dalam laporan satu periode (batang di M11, kartu di M20).
class RingkasanSayur {
  const RingkasanSayur({
    required this.nama,
    required this.panenKg,
    required this.diambilKg,
    required this.nilai,
    required this.belumDibayar,
    required this.stokKg,
  });

  final String nama;

  /// Panen yang tanggal panennya jatuh di periode.
  final int panenKg;

  /// Pengambilan pengepul yang tanggalnya jatuh di periode, dan nilainya (berat × harga).
  final int diambilKg;
  final int nilai;

  /// Keadaan sampai hari ini (bukan per periode): sisa tagihan semua pengambilan dan sisa stok.
  final int belumDibayar;
  final int stokKg;

  int get rataRataPerKg => diambilKg == 0 ? 0 : (nilai / diambilKg).round();
}

/// Angka Laporan satu periode. Dasarnya sama dengan Beranda dan Piutang Pengepul (M32):
/// - diambil pengepul = pengambilan yang **tanggal ambilnya** di periode;
/// - uang diterima = pembayaran yang **tanggal bayarnya** di periode;
/// - belum dibayar dan stok = keadaan sampai hari ini, tidak dibatasi periode.
class RingkasanPeriode {
  const RingkasanPeriode({
    this.panenKg = 0,
    this.diambilKg = 0,
    this.nilaiDiambil = 0,
    this.uangDiterima = 0,
    this.belumDibayar = 0,
    this.stokKg = 0,
    this.pengepulBelumLunas = const [],
    this.perSayur = const [],
    this.belumTerbanyak,
    this.daftarPengambilan = const [],
  });

  factory RingkasanPeriode.hitung(Iterable<Transaksi> semua, DateTime awal, DateTime akhir) {
    final batasAkhir = DateTime(akhir.year, akhir.month, akhir.day + 1);
    bool dalam(DateTime d) => !d.isBefore(awal) && d.isBefore(batasAkhir);

    final sayur = <String, _Hitung>{};
    final daftar = <({DateTime tanggal, String sayur, int kg, int nilai})>[];
    for (final t in semua) {
      final h = sayur.putIfAbsent(t.komoditas, _Hitung.new);
      if (dalam(t.tanggalPanen)) h.panenKg += t.beratPanenKg;
      h.stokKg += t.stokKg;
      for (final a in t.pengambilan) {
        if (a.sisa > 0) h.belumDibayar += a.sisa; // sama dengan Piutang.hitung
        if (dalam(a.tanggal)) {
          h.diambilKg += a.beratKg;
          h.nilai += a.total;
          daftar.add((tanggal: a.tanggal, sayur: t.komoditas, kg: a.beratKg, nilai: a.total));
        }
        for (final p in a.pembayaran) {
          if (dalam(p.tanggal)) h.uang += p.jumlah;
        }
      }
    }

    final aktif = [
      for (final MapEntry(key: nama, value: h) in sayur.entries)
        if (h.panenKg > 0 || h.diambilKg > 0)
          RingkasanSayur(
            nama: nama,
            panenKg: h.panenKg,
            diambilKg: h.diambilKg,
            nilai: h.nilai,
            belumDibayar: h.belumDibayar,
            stokKg: h.stokKg,
          ),
    ]..sort((a, b) => b.nilai.compareTo(a.nilai));

    final belum = sayur.entries.where((e) => e.value.belumDibayar > 0).toList()
      ..sort((a, b) => b.value.belumDibayar.compareTo(a.value.belumDibayar));

    return RingkasanPeriode(
      panenKg: sayur.values.fold(0, (s, h) => s + h.panenKg),
      diambilKg: sayur.values.fold(0, (s, h) => s + h.diambilKg),
      nilaiDiambil: sayur.values.fold(0, (s, h) => s + h.nilai),
      uangDiterima: sayur.values.fold(0, (s, h) => s + h.uang),
      belumDibayar: sayur.values.fold(0, (s, h) => s + h.belumDibayar),
      stokKg: sayur.values.fold(0, (s, h) => s + h.stokKg),
      pengepulBelumLunas: [for (final p in Piutang.hitung(semua)) p.nama],
      perSayur: aktif,
      belumTerbanyak: belum.isEmpty ? null : (nama: belum.first.key, rupiah: belum.first.value.belumDibayar),
      daftarPengambilan: daftar..sort((a, b) => a.tanggal.compareTo(b.tanggal)),
    );
  }

  final int panenKg;
  final int diambilKg;
  final int nilaiDiambil;
  final int uangDiterima;

  /// Sampai hari ini, semua pengepul (sama dengan total Piutang Pengepul, M32).
  final int belumDibayar;

  /// Sampai hari ini.
  final int stokKg;

  /// Nama pengepul yang masih berutang, sisa terbesar dulu ("Tanpa nama" bila tidak ada nama).
  final List<String> pengepulBelumLunas;

  /// Sayur yang dipanen atau diambil di periode, nilai pengambilan terbesar dulu.
  final List<RingkasanSayur> perSayur;

  /// Sayur dengan sisa tagihan terbesar sampai hari ini; null bila tidak ada yang belum dibayar.
  final ({String nama, int rupiah})? belumTerbanyak;

  /// Tiap pengambilan di periode, urut tanggal (isi dokumen Laporan Penjualan).
  final List<({DateTime tanggal, String sayur, int kg, int nilai})> daftarPengambilan;

  int get rataRataPerKg => diambilKg == 0 ? 0 : (nilaiDiambil / diambilKg).round();

  /// Sayur yang paling banyak diambil (kg); null bila belum ada pengambilan di periode.
  RingkasanSayur? get terbanyakDiambil {
    final ada = perSayur.where((s) => s.diambilKg > 0);
    return ada.isEmpty ? null : ada.reduce((a, b) => b.diambilKg > a.diambilKg ? b : a);
  }
}

class _Hitung {
  int panenKg = 0, diambilKg = 0, nilai = 0, uang = 0, belumDibayar = 0, stokKg = 0;
}
