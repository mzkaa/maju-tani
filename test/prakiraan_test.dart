import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:maju_tani/data/prakiraan.dart';
import 'package:maju_tani/router.dart';

import 'figma_helper.dart';

void main() {
  group('Metode perhitungan', () {
    test('rata-rata bergerak 3 bulan memakai tiga bulan terakhir', () {
      expect(Prakiraan.rataRataBergerak([10, 20, 30, 40]), 30); // (20 + 30 + 40) / 3
      expect(Prakiraan.rataRataBergerak([10, 20]), 15); // data kurang dari 3: rata-rata semuanya
    });

    test('pemulusan eksponensial α = 0,5', () {
      expect(Prakiraan.pemulusanEksponensial([10, 20]), 15); // 0,5·20 + 0,5·10
      expect(Prakiraan.pemulusanEksponensial([10, 20, 30]), 22.5); // 0,5·30 + 0,5·15
      expect(Prakiraan.pemulusanEksponensial([7]), 7);
    });

    test('tren linear kuadrat terkecil meneruskan garis lurus', () {
      expect(Prakiraan.trenLinear([100, 200, 300]), closeTo(400, 1e-9));
      expect(Prakiraan.trenLinear([500, 400, 300]), closeTo(200, 1e-9));
      expect(Prakiraan.trenLinear([300, 300, 300]), closeTo(300, 1e-9));
    });

    test('MAPE uji mundur dihitung dari ramalan tiap bulan', () {
      // t = 2: ramal dari [100, 110] → tren 120, aktual 120 → galat 0
      // t = 3: ramal dari [100, 110, 120] → tren 130, aktual 130 → galat 0
      expect(Prakiraan.mape(MetodePrakiraan.trenLinear, [100, 110, 120, 130]), closeTo(0, 1e-9));
      // Data kurang dari 4 bulan: belum bisa diuji.
      expect(Prakiraan.mape(MetodePrakiraan.trenLinear, [100, 110, 120]), isNull);
    });
  });

  group('Memilih prakiraan', () {
    test('kurang dari 2 bulan: tidak ada prakiraan', () {
      expect(Prakiraan.hitung([]), isNull);
      expect(Prakiraan.hitung([5000]), isNull);
    });

    test('2–3 bulan: rata-rata tanpa MAPE', () {
      final h = Prakiraan.hitung([4000, 4200])!;
      expect(h.nilai, 4100);
      expect(h.metode, MetodePrakiraan.rataRataBergerak);
      expect(h.mape, isNull);
      expect(h.kepercayaan, isNull);
    });

    test('data lurus naik: tren linear dipilih dan akurat', () {
      final h = Prakiraan.hitung([4000, 4100, 4200, 4300, 4400])!;
      expect(h.nilai, 4500);
      expect(h.metode, MetodePrakiraan.trenLinear);
      expect(h.mape, closeTo(0, 1e-6));
      expect(h.kepercayaan, 'Tinggi');
    });

    test('data bergelombang: metode dengan galat terkecil yang dipilih', () {
      final y = [5000, 6000, 5000, 6000, 5000, 6000];
      final h = Prakiraan.hitung(y)!;
      final semua = {
        for (final m in MetodePrakiraan.values) m: Prakiraan.mape(m, [for (final v in y) v.toDouble()])!,
      };
      final terkecil = semua.values.reduce((a, b) => a < b ? a : b);
      expect(h.mape, closeTo(terkecil, 1e-9));
      expect(semua[h.metode], closeTo(terkecil, 1e-9));
    });

    test('harga tidak pernah negatif', () {
      expect(Prakiraan.hitung([300, 200, 100])!.nilai, greaterThan(0));
    });

    test('harga yang naik-turun tajam tidak meloncat ke angka tak masuk akal', () {
      // Dulu tren linear dari dua titik ini meramal Rp 700.
      final h = Prakiraan.hitung([4000, 2350])!;
      expect(h.nilai, 3175);
      expect(h.nilai, inInclusiveRange(2350 * 0.8, 4000 * 1.2));
    });

    test('data banyak tapi menurun curam: prakiraan tidak di bawah 80% harga terendah', () {
      final h = Prakiraan.hitung([9000, 7000, 5000, 3000, 1000])!;
      expect(h.nilai, greaterThanOrEqualTo(800));
    });
  });

  group('Prakiraan beberapa bulan ke depan', () {
    test('tren linear mengikuti langkah; rata-rata dan pemulusan tetap datar', () {
      expect(Prakiraan.trenLinear([100, 200, 300], langkah: 2), closeTo(500, 1e-9));
      // Dengan 4 bulan lurus naik, tren linear menang; langkah 2 meramal satu bulan lebih jauh (dibatasi 120% tertinggi).
      final y = [100, 110, 120, 130];
      expect(Prakiraan.hitung(y)!.nilai, 140);
      expect(Prakiraan.hitung(y, langkah: 2)!.nilai, 150);
    });
  });

  group('Prakiraan panen dan pendapatan', () {
    // Bayam di data contoh hanya punya panen 1 Nov 2026 (bulan berjalan, hari ini 5 Nov 2026).
    void tambahPanen(AppStore store, Map<DateTime, int> perBulan) {
      for (final e in perBulan.entries) {
        store.ubahDraft((d) {
          d.komoditas = 'Bayam';
          d.tanggal = e.key;
          d.beratKg = e.value;
        });
        store.simpanPanen();
      }
    }

    void tigaBulan(AppStore s) =>
        tambahPanen(s, {DateTime(2026, 8, 5): 100, DateTime(2026, 9, 5): 120, DateTime(2026, 10, 5): 140});

    test('berat panen dijumlah per bulan dan bulan berjalan tidak ikut', () {
      final store = AppStore();
      tambahPanen(store, {DateTime(2026, 8, 3): 40, DateTime(2026, 8, 20): 60, DateTime(2026, 9, 10): 120});
      final seri = store.riwayatPanen('Bayam');
      expect([for (final v in seri) v.bulan.month], [8, 9]);
      expect([for (final v in seri) v.beratKg], [100, 120]);
    });

    test('prakiraan panen diramal untuk bulan prakiraan harga', () {
      final store = AppStore();
      tigaBulan(store);
      expect(store.bulanPrakiraan('Bayam'), DateTime(2026, 11));
      expect(store.prakiraanPanen('Bayam')!.nilai, 120); // 3 bulan: rata-rata (100 + 120 + 140) / 3
    });

    test('data panen kurang dari 2 bulan: tidak ada prakiraan panen', () {
      final store = AppStore();
      tambahPanen(store, {DateTime(2026, 10, 5): 100});
      expect(store.prakiraanPanen('Bayam'), isNull);
    });

    testWidgets('Riwayat Harga menampilkan perkiraan panen dan pendapatan', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.riwayatHarga, siapkan: tigaBulan);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bayam'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Perkiraan pendapatan'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Perkiraan panen'), findsOneWidget);
      expect(find.text('Perkiraan pendapatan'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('Riwayat Harga menampilkan kartu prakiraan bulan depan', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.riwayatHarga);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('PRAKIRAAN'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('PRAKIRAAN'), findsOneWidget);
    expect(find.text('Sawi November 2026'), findsOneWidget); // riwayat sampai Oktober 2026
    expect(find.text('Metode'), findsOneWidget);
    expect(find.text('Keandalan'), findsOneWidget);
    expect(find.textContaining('/kg'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  group('Halaman Prakiraan Harga (M31)', () {
    testWidgets('tab Semua merangkum semua sayur; ketuk sayur membuka rinciannya', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.prakiraan);
      await tester.pumpAndSettle();
      expect(find.text('Prakiraan Harga'), findsOneWidget);
      for (final s in ['Sawi', 'Bayam', 'Kangkung', 'Selada', 'Daun Bawang']) {
        expect(find.text(s), findsWidgets, reason: s);
      }
      expect(find.text('Perkiraan November 2026'), findsWidgets);
      await tester.tap(find.text('Kangkung').first);
      await tester.pumpAndSettle();
      expect(find.text('Perkiraan harga Kangkung'), findsOneWidget);
      expect(find.text('untuk bulan November 2026'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('dibuka dari Beranda: langsung ke tab sayur di kartu', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.prakiraanSayur('Selada'));
      await tester.pumpAndSettle();
      expect(find.text('Perkiraan harga Selada'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
