/// Isian Catat Panen yang sedang dikerjakan (M05 → M06 → M07).
class DraftPanen {
  DraftPanen({required this.komoditas, required this.tanggal, this.beratKg});

  String komoditas;
  DateTime tanggal;
  int? beratKg;
}
