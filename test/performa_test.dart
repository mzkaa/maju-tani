import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/router.dart';
import 'package:maju_tani/widgets/kerangka_halaman.dart';

import 'figma_helper.dart';

/// Penjaga agar aplikasi tetap ringan di HP: tanpa blur latar (BackdropFilter) dan daftar panjang dibangun malas.
void main() {
  testWidgets('KerangkaHalaman.daftar hanya membangun baris yang terlihat', (tester) async {
    await siapkanLayarFigma(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: KerangkaHalaman.daftar(
          isi: const SizedBox(height: 100),
          jumlahBaris: 500,
          bangunBaris: (_, i) => SizedBox(height: 60, child: Text('Baris $i')),
        ),
      ),
    );

    expect(find.text('Baris 0'), findsOneWidget);
    expect(find.byType(Text).evaluate().length, lessThan(40)); // bukan 500
    expect(find.text('Baris 499'), findsNothing);

    await tester.scrollUntilVisible(find.text('Baris 499'), 2000, scrollable: find.byType(Scrollable));
    expect(find.text('Baris 499'), findsOneWidget);
    expect(find.text('Baris 0'), findsNothing);
  });

  testWidgets('Beranda: tanpa blur latar', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.beranda);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Riwayat: tanpa blur latar', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.riwayat);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Layar formulir: tanpa blur latar', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.catatPembayaran('pt2'));
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
