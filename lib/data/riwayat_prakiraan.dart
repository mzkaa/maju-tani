import 'dart:math' as math;

import '../models/harga_bulanan.dart';
import '../models/transaksi.dart';

/// Data analitik terpisah dari catatan transaksi asli.
abstract final class RiwayatPrakiraan {
  static const maksimumBulan = 6;

  static DateTime awalBulan(DateTime tanggal) => DateTime(tanggal.year, tanggal.month);

  static bool pengambilanValid(Transaksi t, Pengambilan p, DateTime hariIni) {
    // Bandingkan tanggal kalender, bukan jam pencatatan.
    final besok = DateTime(hariIni.year, hariIni.month, hariIni.day + 1);
    final panen = DateTime(t.tanggalPanen.year, t.tanggalPanen.month, t.tanggalPanen.day);
    return p.beratKg > 0 && p.hargaPerKg > 0 && !p.tanggal.isBefore(panen) && p.tanggal.isBefore(besok);
  }

  /// Harga tertimbang per tanggal pengambilan (bukan tanggal pengambilan terakhir panen).
  /// Penjualan belum dibayar tetap sah; pembayaran bukan bagian dari harga.
  static List<HargaBulanan> harga(Iterable<Transaksi> transaksi, DateTime hariIni) {
    final perBulan = <DateTime, (int, int)>{};
    for (final t in transaksi) {
      for (final p in t.pengambilan) {
        if (!pengambilanValid(t, p, hariIni)) continue;
        final bulan = awalBulan(p.tanggal);
        final (rp, kg) = perBulan[bulan] ?? (0, 0);
        perBulan[bulan] = (rp + p.total, kg + p.beratKg);
      }
    }
    final urut = perBulan.keys.toList()..sort();
    // Simpan enam bulan lengkap yang terakhir tersedia, plus bulan berjalan jika ada.
    final bulanIni = awalBulan(hariIni);
    final lengkap = urut.where((b) => b.isBefore(bulanIni)).toList().reversed.take(maksimumBulan).toList().reversed;
    return [
      for (final b in [...lengkap, if (perBulan.containsKey(bulanIni)) bulanIni])
        HargaBulanan(bulan: b, hargaPerKg: (perBulan[b]!.$1 / perBulan[b]!.$2).round()),
    ];
  }

  /// Harga tiap pengambilan yang valid, urut tanggal, maksimal [maksimumBulan] terakhir. Dipakai grafik garis
  /// bila data bulanan belum cukup; bukan masukan model prakiraan.
  static List<({DateTime tanggal, int hargaPerKg})> hargaPerPengambilan(
    Iterable<Transaksi> transaksi,
    DateTime hariIni,
  ) {
    final titik = [
      for (final t in transaksi)
        for (final p in t.pengambilan)
          if (pengambilanValid(t, p, hariIni)) (tanggal: p.tanggal, hargaPerKg: p.hargaPerKg),
    ]..sort((a, b) => a.tanggal.compareTo(b.tanggal));
    return titik.skip(math.max(0, titik.length - maksimumBulan)).toList();
  }

  /// Hanya gunakan rangkaian bulan lengkap berurutan tepat sebelum target.
  /// Bulan tanpa catatan bukan nol; jangan menebak atau memampatkan celah waktu.
  static List<T> berurutan<T>(Iterable<T> data, DateTime Function(T) bulan, DateTime target) {
    final perBulan = {for (final d in data) awalBulan(bulan(d)): d};
    final hasil = <T>[];
    for (var i = 1; i <= maksimumBulan; i++) {
      final d = perBulan[DateTime(target.year, target.month - i)];
      if (d == null) break;
      hasil.add(d);
    }
    return hasil.reversed.toList();
  }
}
