/// Total berat panen sebuah komoditas dalam satu bulan.
class VolumeBulanan {
  const VolumeBulanan({required this.bulan, required this.beratKg});

  final DateTime bulan; // tanggal 1 pada bulan tersebut
  final int beratKg;
}
