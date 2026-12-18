import '../models/transaksi.dart';

/// Satu pengambilan yang belum lunas, beserta panen asalnya.
class Tagihan {
  const Tagihan({required this.panen, required this.ambil});

  final Transaksi panen;
  final Pengambilan ambil;

  String get komoditas => panen.komoditas;
}

/// Utang satu pengepul: pengambilan yang belum lunas dan jumlah sisanya.
class PiutangPengepul {
  const PiutangPengepul({required this.nama, required this.kunci, required this.catatan});

  /// Nama untuk ditampilkan, mis. "Pak Dadang" atau "Tanpa nama".
  final String nama;

  /// Nama yang sudah dirapikan (tanpa spasi tepi, huruf kecil); kosong untuk "Tanpa nama".
  /// Dipakai sebagai alamat layar rincian.
  final String kunci;

  /// Pengambilan belum lunas, yang paling lama di atas.
  final List<Tagihan> catatan;

  int get totalSisa => catatan.fold(0, (s, t) => s + t.ambil.sisa);

  int get jumlahCatatan => catatan.length;

  /// Tanggal pengambilan belum lunas yang paling lama.
  DateTime get sejak => catatan.first.ambil.tanggal;
}

/// Hitung piutang per pengepul dari pengambilan.
abstract final class Piutang {
  static const tanpaNama = 'Tanpa nama';

  /// Nama pengepul tanpa spasi tepi dan huruf kecil; kosong bila tidak ada nama.
  static String kunci(String? pengepul) {
    final k = (pengepul ?? '').trim().toLowerCase();
    return k == tanpaNama.toLowerCase() ? '' : k;
  }

  /// Hanya pengambilan yang masih ada sisanya.
  /// Urut dari sisa utang terbesar; bila sama, yang lebih lama menunggu dulu.
  static List<PiutangPengepul> hitung(Iterable<Transaksi> semua) {
    final belumLunas = [
      for (final t in semua)
        for (final p in t.pengambilan)
          if (p.sisa > 0) Tagihan(panen: t, ambil: p),
    ]..sort((a, b) => a.ambil.tanggal.compareTo(b.ambil.tanggal));

    final perPengepul = <String, List<Tagihan>>{};
    for (final t in belumLunas) {
      (perPengepul[kunci(t.ambil.pengepul)] ??= []).add(t);
    }

    return [
      for (final MapEntry(key: k, value: catatan) in perPengepul.entries)
        PiutangPengepul(
          kunci: k,
          // Penulisan nama dari pengambilan terbaru yang dipakai.
          nama: k.isEmpty ? tanpaNama : catatan.last.ambil.pengepul!.trim(),
          catatan: catatan,
        ),
    ]..sort((a, b) {
      final sisa = b.totalSisa.compareTo(a.totalSisa);
      return sisa != 0 ? sisa : a.sejak.compareTo(b.sejak);
    });
  }
}
