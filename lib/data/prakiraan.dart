import 'dart:math' as math;

/// Metode peramalan harga bulan depan dari deret harga rata-rata per bulan.
enum MetodePrakiraan {
  naive('Naive (harga/volume terakhir)'),
  rataRataBergerak('Rata-rata bergerak 3 bulan'),
  pemulusanEksponensial('Pemulusan eksponensial'),
  trenLinear('Tren linear');

  const MetodePrakiraan(this.label);
  final String label;
}

/// Hasil uji mundur satu metode. MAE dalam satuan data asli (Rp/kg atau kg).
class EvaluasiPrakiraan {
  const EvaluasiPrakiraan({
    required this.metode,
    required this.mae,
    required this.mape,
    required this.jumlahUji,
    required this.jumlahUjiMape,
  });
  final MetodePrakiraan metode;
  final double mae;
  final double? mape;
  final int jumlahUji;
  final int jumlahUjiMape;
}

/// Hasil peramalan satu deret bulanan.
class HasilPrakiraan {
  const HasilPrakiraan({required this.nilai, required this.metode, required this.jumlahData, required this.evaluasi});

  final int nilai;
  final MetodePrakiraan metode;
  final int jumlahData;
  final List<EvaluasiPrakiraan> evaluasi;
  EvaluasiPrakiraan? get terpilih => evaluasi.where((e) => e.metode == metode).firstOrNull;
  double? get mape => terpilih?.mape;
  double? get mae => terpilih?.mae;
  int get jumlahUji => terpilih?.jumlahUji ?? 0;
}

/// Peramalan dari data bulanan berurutan, lama ke baru.
/// Seleksi metode memakai MAE pada uji mundur (tanpa data masa depan), dengan Naive
/// sebagai pembanding dan pilihan saat seri. MAPE hanya dilaporkan jika aktual tidak nol.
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
      MetodePrakiraan.naive => y.last,
      MetodePrakiraan.rataRataBergerak => rataRataBergerak(y),
      MetodePrakiraan.pemulusanEksponensial => pemulusanEksponensial(y),
      MetodePrakiraan.trenLinear => trenLinear(y, langkah: langkah),
    };
    return mentah.clamp(y.reduce(math.min) * _batasBawah, y.reduce(math.max) * _batasAtas);
  }

  /// Prediksi yang sama persis dengan nilai yang akan ditampilkan kepada pengguna.
  static int _nilai(MetodePrakiraan metode, List<double> y, {int langkah = 1}) =>
      math.max(0, _ramal(metode, y, langkah: langkah)).round();

  /// Uji mundur expanding window. Horizon pengujian sama seperti horizon prediksi.
  static EvaluasiPrakiraan? uji(MetodePrakiraan m, List<double> y, {int langkah = 1}) {
    if (langkah < 1 || y.length < minimumUjiMundur || y.any((v) => !v.isFinite || v < 0)) {
      return null;
    }
    var jumlah = 0.0;
    var persen = 0.0;
    var banyak = 0;
    var banyakMape = 0;
    for (var t = langkah + 1; t < y.length; t++) {
      final ramal = _nilai(m, y.sublist(0, t - langkah + 1), langkah: langkah);
      final galat = (y[t] - ramal).abs();
      jumlah += galat;
      banyak++;
      if (y[t] > 0) {
        persen += galat / y[t] * 100;
        banyakMape++;
      }
    }
    // Sedikitnya dua target diperlukan untuk perbandingan yang indikatif.
    if (banyak < 2) return null;
    return EvaluasiPrakiraan(
      metode: m,
      mae: jumlah / banyak,
      mape: banyakMape == 0 ? null : persen / banyakMape,
      jumlahUji: banyak,
      jumlahUjiMape: banyakMape,
    );
  }

  static double? mape(MetodePrakiraan m, List<double> y) => uji(m, y)?.mape;

  /// Data 2–3 bulan: estimasi rata-rata saja tanpa metrik.
  /// Bila cukup target uji, metode dengan MAE terkecil dipilih, termasuk Naive.
  static HasilPrakiraan? hitung(List<int> deret, {int langkah = 1}) {
    if (langkah < 1 || deret.length < minimumData || deret.any((v) => v < 0)) return null;
    final y = [for (final h in deret) h.toDouble()];
    final evaluasi = <EvaluasiPrakiraan>[for (final m in MetodePrakiraan.values) ?uji(m, y, langkah: langkah)];
    var terbaik = MetodePrakiraan.rataRataBergerak;
    if (evaluasi.isNotEmpty) {
      // Naive berada pertama: bila galat sama, pilih model paling sederhana.
      terbaik = evaluasi.reduce((a, b) => b.mae < a.mae ? b : a).metode;
    }
    return HasilPrakiraan(
      nilai: _nilai(terbaik, y, langkah: langkah),
      metode: terbaik,
      jumlahData: y.length,
      evaluasi: List.unmodifiable(evaluasi),
    );
  }
}
