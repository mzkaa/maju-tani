import 'dart:math' as math;

/// Metode peramalan harga bulan depan dari deret harga rata-rata per bulan.
enum MetodePrakiraan {
  rataRataBergerak('Rata-rata bergerak 3 bulan'),
  pemulusanEksponensial('Pemulusan eksponensial'),
  trenLinear('Tren linear');

  const MetodePrakiraan(this.label);
  final String label;
}

/// Hasil peramalan satu deret bulanan (harga per kg atau berat panen kg) untuk bulan berikutnya.
class HasilPrakiraan {
  const HasilPrakiraan({required this.nilai, required this.metode, required this.jumlahData, required this.mape});

  /// Nilai prakiraan: rupiah per kg untuk deret harga, kg untuk deret berat panen.
  final int nilai;
  final MetodePrakiraan metode;
  final int jumlahData;

  /// Rata-rata galat persentase mutlak (MAPE, dalam %) dari uji mundur; null bila data belum cukup untuk diuji.
  final double? mape;

  /// Kepercayaan kasar dari MAPE: di bawah 5% tinggi, 5–10% cukup, di atasnya rendah.
  /// Null bila belum bisa diukur.
  String? get kepercayaan => switch (mape) {
    null => null,
    < 5 => 'Tinggi',
    < 10 => 'Cukup',
    _ => 'Rendah',
  };
}

/// Perhitungan prakiraan harga. Semua metode dihitung dari deret bulanan [y] (lama → baru).
///
/// Tiga metode dicoba dan dipilih yang galatnya terkecil pada uji mundur
/// (meramal tiap bulan dari bulan-bulan sebelumnya lalu dibandingkan dengan harga sebenarnya).
abstract final class Prakiraan {
  /// Bulan minimum untuk menampilkan prakiraan.
  static const minimumData = 2;

  /// Bulan minimum agar metode bisa dibandingkan dengan uji mundur.
  static const minimumUjiMundur = 4;

  static const _alpha = 0.5;
  static const _jendela = 3;

  /// Prakiraan dijaga di sekitar harga yang pernah terjadi: tidak lebih rendah dari 80% harga terendah
  /// dan tidak lebih tinggi dari 120% harga tertinggi di deret. Tanpa batas ini garis tren dari 2–3 bulan
  /// yang naik-turun tajam bisa meloncat ke angka yang tidak masuk akal (mis. 4.000 lalu 2.350 → Rp 700).
  static const _batasBawah = 0.8;
  static const _batasAtas = 1.2;

  /// Rata-rata [_jendela] bulan terakhir.
  static double rataRataBergerak(List<double> y) {
    final ambil = y.sublist(math.max(0, y.length - _jendela));
    return ambil.reduce((a, b) => a + b) / ambil.length;
  }

  /// Pemulusan eksponensial tunggal: S₁ = y₁, Sₜ = α·yₜ + (1−α)·Sₜ₋₁ dengan α = 0,5.
  /// Prakiraan bulan depan = Sₜ terakhir.
  static double pemulusanEksponensial(List<double> y) {
    var s = y.first;
    for (final nilai in y.skip(1)) {
      s = _alpha * nilai + (1 - _alpha) * s;
    }
    return s;
  }

  /// Garis tren kuadrat terkecil ŷ = a + b·x (x = 0, 1, 2, …) dihitung untuk x berikutnya.
  /// [langkah] = berapa bulan setelah data terakhir (1 = bulan berikutnya).
  static double trenLinear(List<double> y, {int langkah = 1}) {
    final n = y.length;
    if (n == 1) return y.first;
    final rataX = (n - 1) / 2;
    final rataY = y.reduce((a, b) => a + b) / n;
    var atas = 0.0;
    var bawah = 0.0;
    for (var x = 0; x < n; x++) {
      atas += (x - rataX) * (y[x] - rataY);
      bawah += (x - rataX) * (x - rataX);
    }
    final b = atas / bawah;
    final a = rataY - b * rataX;
    return a + b * (n - 1 + langkah);
  }

  /// Metode rata-rata dan pemulusan hasilnya datar, jadi [langkah] hanya memengaruhi tren linear.
  /// Hasilnya dibatasi ke kisaran harga yang pernah terjadi ([_batasBawah]–[_batasAtas]).
  static double _ramal(MetodePrakiraan m, List<double> y, {int langkah = 1}) {
    final mentah = switch (m) {
      MetodePrakiraan.rataRataBergerak => rataRataBergerak(y),
      MetodePrakiraan.pemulusanEksponensial => pemulusanEksponensial(y),
      MetodePrakiraan.trenLinear => trenLinear(y, langkah: langkah),
    };
    return mentah.clamp(y.reduce(math.min) * _batasBawah, y.reduce(math.max) * _batasAtas);
  }

  /// MAPE uji mundur: meramal yₜ dari y₀..yₜ₋₁ untuk tiap t ≥ 2, lalu rata-rata |yₜ − ŷₜ| / yₜ × 100.
  static double? mape(MetodePrakiraan m, List<double> y) {
    if (y.length < minimumUjiMundur) return null;
    var jumlah = 0.0;
    var banyak = 0;
    for (var t = 2; t < y.length; t++) {
      if (y[t] == 0) continue;
      jumlah += ((y[t] - _ramal(m, y.sublist(0, t))).abs() / y[t]) * 100;
      banyak++;
    }
    return banyak == 0 ? null : jumlah / banyak;
  }

  /// Prakiraan dari deret bulanan [deret] (lama → baru); null bila data kurang dari [minimumData].
  /// [langkah] = jarak bulan yang diramal dari bulan terakhir di [deret] (default bulan berikutnya).
  ///
  /// Data 2–3 bulan: rata-rata saja (belum bisa diuji, dan garis tren dari 2–3 titik terlalu mudah meloncat).
  /// Data ≥ 4 bulan: metode dengan MAPE terkecil.
  static HasilPrakiraan? hitung(List<int> deret, {int langkah = 1}) {
    if (deret.length < minimumData) return null;
    final y = [for (final h in deret) h.toDouble()];

    var terbaik = MetodePrakiraan.rataRataBergerak;
    double? mapeTerbaik;
    if (y.length >= minimumUjiMundur) {
      for (final m in MetodePrakiraan.values) {
        final galat = mape(m, y);
        if (galat != null && (mapeTerbaik == null || galat < mapeTerbaik)) {
          terbaik = m;
          mapeTerbaik = galat;
        }
      }
    }
    final nilai = math.max(0, _ramal(terbaik, y, langkah: langkah)).round();
    return HasilPrakiraan(nilai: nilai, metode: terbaik, jumlahData: y.length, mape: mapeTerbaik);
  }
}
