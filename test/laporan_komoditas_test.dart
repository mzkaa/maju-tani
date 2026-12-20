import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/router.dart';

import 'figma_helper.dart';

void main() {
  // Isi M11 dirancang ulang (20 Des 2026, ringkasan kalimat + tiga angka + rincian), jadi posisi di bawah chip periode
  // bukan lagi dari Figma; header dan chip periode masih sama dengan Figma.
  testWidgets('M11 Laporan', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.laporan);
    cocokkanPosisi(tester, const {
      'Laporan': Offset(20, 54),
      'Rekap penjualan usaha': Offset(20, 84),
      'Bulan ini': Offset(46, 150),
      'Bulan lalu': Offset(126.8, 151),
      'Pilih tanggal': Offset(216.1, 151),
      '1 Okt – 5 Nov 2026': Offset(42, 202),
      'Ringkasan periode ini': Offset(34, 247),
      'Uang sudah diterima': Offset(34, 430),
      'Rp 1.491.000': Offset(34, 452),
      'Belum dibayar': Offset(34, 514),
      'Rp 534.000': Offset(34, 533),
      'Masih di stok': Offset(201, 514),
      '125 kg': Offset(201, 533),
      'Rincian per sayur': Offset(34, 602.5),
      'Unduh Laporan': Offset(149.6, 665.5),
      'Rekap per Sayur': Offset(128.2, 722.5),
    });
  });

  testWidgets('M11 Rincian per sayur tertutup dulu, terbuka bila diketuk', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.laporan);
    expect(find.text('Nilai pengambilan'), findsNothing);
    await tester.tap(find.text('Rincian per sayur'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Nilai pengambilan'), findsOneWidget);
    expect(find.text('Rp 2.025.000'), findsOneWidget);
    expect(find.text('Harga rata-rata'), findsOneWidget);
    expect(find.text('Hasil panen'), findsOneWidget);
    expect(find.text('Sawi'), findsOneWidget);
  });

  testWidgets('M12 Data Komoditas sesuai Figma', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.komoditas);
    // Figma: "Semua (5)" & "Aktif (4)"; data contoh juga memuat Daun Bawang (ada di M05 & M20).
    cocokkanPosisi(tester, const {
      'Komoditas': Offset(20, 54),
      'Jenis sayur yang dipanen': Offset(20, 84),
      'Semua (6)': Offset(46, 155),
      'Aktif (5)': Offset(138.6, 155),
      // Figma x 201; angka "5" sedikit lebih sempit dari "4" sehingga chip ini bergeser 1,5 px.
      'Nonaktif (1)': Offset(219.5, 155),
      'Sawi': Offset(79, 225),
      'Bayam': Offset(79, 293),
      'Kangkung': Offset(79, 361),
      'Selada': Offset(79, 429),
    });
  });

  testWidgets('M13 Tambah Komoditas sesuai Figma', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.tambahKomoditas);
    cocokkanPosisi(tester, const {
      'Tambah Komoditas': Offset(78, 54),
      'Sayur baru akan muncul di Catat Panen': Offset(78, 84),
      'Nama sayur': Offset(17, 142),
      'Tomat': Offset(66, 196),
      'Contoh: Tomat, Buncis, Terong': Offset(17, 250),
      'Satuan': Offset(17, 289),
      'Kilogram (kg)': Offset(66, 343),
      'Tampilkan saat catat panen': Offset(31, 417),
      'Pilih "Ya" agar sayur ini bisa dipilih': Offset(31, 447),
      'Ya': Offset(292, 432),
      'Simpan Komoditas': Offset(134, 727.5),
      'Batal': Offset(190.5, 786.5),
    });
  });
}
