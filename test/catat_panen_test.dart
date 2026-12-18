import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:provider/provider.dart';
import 'package:maju_tani/router.dart';

import 'figma_helper.dart';

void main() {
  // Alur M05 → M06 → M07 → M08 dengan posisi teks dibandingkan ke Figma.
  testWidgets('Catat Panen M05–M08 sesuai Figma', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.catatPanen);

    cocokkanPosisi(tester, const {
      'Catat Hasil Panen': Offset(78, 54),
      'Hasil panen masuk ke stok dulu': Offset(78, 84),
      'Langkah 1 dari 3: Pilih sayur': Offset(17, 142),
      'Sayur apa yang dipanen?': Offset(17, 204),
      'Sawi': Offset(82.9, 314.3),
      'Bayam': Offset(251.2, 315.5),
      'Kangkung': Offset(62.5, 431.5),
      'Daun Bawang': Offset(49.3, 547.5),
      'Sayur tidak ada di daftar? Ketuk "Tambah sayur" di atas.': Offset(45, 598),
      'Lanjut': Offset(186.5, 786.5),
    });

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    cocokkanPosisi(tester, const {
      'Sayur dipilih: Sawi': Offset(78, 84),
      'Langkah 2 dari 3: Isi berat & tanggal': Offset(17, 142),
      'Tanggal panen': Offset(17, 205),
      'Hari ini, 5 Nov 2026': Offset(66, 259),
      'Tekan untuk mengganti tanggal': Offset(17, 313),
      'Berat hasil panen': Offset(17, 352),
      '120': Offset(66, 406),
      'kg': Offset(340, 406),
      'Berat hasil panen yang masuk ke stok': Offset(17, 460),
      'Lanjut': Offset(186.5, 727.5),
      'Kembali': Offset(178, 786.5),
    });

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    cocokkanPosisi(tester, const {
      'Periksa sekali lagi': Offset(78, 84),
      'Langkah 3 dari 3: Periksa & simpan': Offset(17, 142),
      'Apakah data ini sudah benar?': Offset(17, 204),
      'Sayur': Offset(32, 265),
      'Tanggal panen': Offset(32, 314.5),
      'Berat': Offset(32, 364),
      'Panen masuk ke stok. Pengepul dan harga dicatat nanti, saat ada pengepul yang mengambil.': Offset(45, 423),
      'Ya, Simpan Data Panen': Offset(118, 727.5),
      'Ada yang salah, ubah': Offset(125, 786.5),
    });

    await tester.tap(find.text('Ya, Simpan Data Panen'));
    await tester.pumpAndSettle();
    cocokkanPosisi(tester, const {
      'Data panen tersimpan': Offset(17, 202),
      'Sawi 120 kg, panen Kamis 5 Nov 2026, sudah masuk ke stok.': Offset(17, 253),
      'Status': Offset(36, 338),
      'Di Stok': Offset(305.6, 337),
      'Kembali ke Beranda': Offset(130, 727.5),
      'Catat Panen Lagi': Offset(143, 786.5),
    });
  });

  testWidgets('Tambah sayur dari Catat Panen: sayur baru muncul dan langsung terpilih', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.catatPanen);

    await tester.tap(find.text('Tambah sayur'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan Komoditas'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).first, 'Buncis');
    await tester.tap(find.text('Simpan Komoditas'));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    expect(find.text('Buncis'), findsOneWidget);
    expect(find.text('Tambah sayur'), findsOneWidget);
    expect(find.text('Langkah 1 dari 3: Pilih sayur'), findsOneWidget);
    final store = Provider.of<AppStore>(tester.element(find.text('Buncis')), listen: false);
    expect(store.draftPanen.komoditas, 'Buncis');
  });
}
