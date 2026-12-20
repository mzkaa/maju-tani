import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:maju_tani/data/prakiraan.dart';
import 'package:maju_tani/data/riwayat_prakiraan.dart';
import 'package:maju_tani/models/harga_bulanan.dart';
import 'package:maju_tani/models/transaksi.dart';
import 'package:maju_tani/widgets/grafik_garis.dart';
import 'package:maju_tani/widgets/kartu_harga.dart';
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
      expect(h.mae, isNull);
      expect(h.jumlahUji, 0);
    });

    test('data lurus naik: tren linear dipilih dan akurat', () {
      final h = Prakiraan.hitung([4000, 4100, 4200, 4300, 4400])!;
      expect(h.nilai, 4500);
      expect(h.metode, MetodePrakiraan.trenLinear);
      expect(h.mape, closeTo(0, 1e-6));
      expect(h.mae, 0);
      expect(h.jumlahUji, 3);
    });

    test('data bergelombang: metode dengan galat terkecil yang dipilih', () {
      final y = [5000, 6000, 5000, 6000, 5000, 6000];
      final h = Prakiraan.hitung(y)!;
      final semua = {
        for (final m in MetodePrakiraan.values) m: Prakiraan.uji(m, [for (final v in y) v.toDouble()])!.mae,
      };
      final terkecil = semua.values.reduce((a, b) => a < b ? a : b);
      expect(h.mae, closeTo(terkecil, 1e-9));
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
      final y = [100, 110, 120, 130, 140];
      expect(Prakiraan.hitung(y)!.nilai, 150);
      expect(Prakiraan.hitung(y, langkah: 2)!.nilai, 160);
    });
  });

  group('Kartu harga dengan data bulanan sedikit', () {
    final satuBulan = [HargaBulanan(bulan: DateTime(2026, 12), hargaPerKg: 17500)];
    Future<void> tampil(WidgetTester tester, List<({DateTime tanggal, int hargaPerKg})> titik) async {
      await siapkanLayarFigma(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KartuHarga(riwayat: satuBulan, titik: titik, sementara: true),
          ),
        ),
      );
    }

    testWidgets('dua pengambilan atau lebih: garis digambar dengan label tanggal', (tester) async {
      await tampil(tester, [
        (tanggal: DateTime(2026, 12, 5), hargaPerKg: 17000),
        (tanggal: DateTime(2026, 12, 12), hargaPerKg: 17500),
      ]);
      expect(find.byType(GrafikGaris), findsOneWidget);
      expect(find.text('5 Des'), findsOneWidget);
      expect(find.text('12 Des'), findsOneWidget);
    });

    testWidgets('satu pengambilan: kartu ringkas tanpa garis', (tester) async {
      await tampil(tester, [(tanggal: DateTime(2026, 12, 5), hargaPerKg: 17500)]);
      expect(find.byType(GrafikGaris), findsNothing);
      expect(find.text('1/2 bulan'), findsOneWidget);
    });
  });

  group('Kualitas data dan pemilihan metode', () {
    final hariIni = DateTime(2026, 12, 18);

    Transaksi transaksi(List<Pengambilan> pengambilan) => Transaksi(
      id: 't1',
      nomor: 'PJ-01',
      komoditas: 'Selada',
      tanggalPanen: DateTime(2026, 10, 1),
      beratPanenKg: 1000,
      pengambilan: pengambilan,
    );

    Pengambilan ambil(String id, DateTime tanggal, int berat, int harga) =>
        Pengambilan(id: id, tanggal: tanggal, beratKg: berat, hargaPerKg: harga);

    test('pengambilan lintas bulan dialokasikan masing-masing dan harga dibobot kg', () {
      final data = RiwayatPrakiraan.harga([
        transaksi([
          ambil('a', DateTime(2026, 11, 29), 100, 10000),
          ambil('b', DateTime(2026, 12, 2), 50, 12000),
          ambil('c', DateTime(2026, 11, 30), 50, 16000),
          ambil('d', DateTime(2026, 11, 10), 10, 0),
          ambil('e', DateTime(2026, 11, 12), 0, 5000),
          ambil('f', DateTime(2026, 12, 19), 100, 50000),
        ]),
      ], hariIni);
      expect(data.map((h) => h.bulan), [DateTime(2026, 11), DateTime(2026, 12)]);
      expect(data.map((h) => h.hargaPerKg), [12000, 12000]);
      // Harga bulan berjalan tidak digunakan dalam model.
      final model = RiwayatPrakiraan.berurutan(data, (h) => h.bulan, DateTime(2026, 12));
      expect(model.length, 1);
      expect(Prakiraan.hitung(model.map((h) => h.hargaPerKg).toList()), isNull);
    });

    test('harga per pengambilan: hanya yang valid, urut tanggal, maksimal enam terakhir', () {
      final titik = RiwayatPrakiraan.hargaPerPengambilan([
        transaksi([
          ambil('c', DateTime(2026, 12, 12), 10, 17500),
          ambil('a', DateTime(2026, 12, 5), 10, 17000),
          ambil('x', DateTime(2026, 12, 6), 0, 99999), // berat nol: dilewati
          ambil('y', DateTime(2026, 12, 19), 10, 99999), // besok: dilewati
        ]),
      ], hariIni);
      expect(titik.map((t) => t.hargaPerKg), [17000, 17500]);
      expect(titik.map((t) => t.tanggal), [DateTime(2026, 12, 5), DateTime(2026, 12, 12)]);

      final banyak = RiwayatPrakiraan.hargaPerPengambilan([
        transaksi([for (var i = 1; i <= 8; i++) ambil('p$i', DateTime(2026, 11, i), 10, 1000 + i)]),
      ], hariIni);
      expect(banyak.length, 6);
      expect(banyak.first.hargaPerKg, 1003);
      expect(banyak.last.hargaPerKg, 1008);
    });

    test('bulan kosong dipisahkan, tidak diisi nol atau dipadatkan', () {
      final data = RiwayatPrakiraan.harga([
        transaksi([ambil('a', DateTime(2026, 10, 5), 10, 10000), ambil('b', DateTime(2026, 12, 2), 10, 12000)]),
      ], hariIni);
      expect(RiwayatPrakiraan.berurutan(data, (h) => h.bulan, DateTime(2026, 12)), isEmpty);
    });

    test('Naive mengungguli tiga metode pada data contoh Sawi', () {
      final h = Prakiraan.hitung([4200, 4500, 4300, 4600, 4800, 5000])!;
      expect(h.metode, MetodePrakiraan.naive);
      expect(h.nilai, 5000);
      expect(h.mae, 225);
      expect(h.mape, closeTo(4.8349, 0.001));
      expect(h.jumlahUji, 4);
      expect(h.evaluasi.length, 4);
    });

    test('aktual nol tetap diperhitungkan MAE, tidak membagi nol dalam MAPE', () {
      final e = Prakiraan.uji(MetodePrakiraan.naive, [10, 10, 0, 10])!;
      expect(e.mae, 10);
      expect(e.jumlahUji, 2);
      expect(e.jumlahUjiMape, 1);
      expect(e.mape, 100);
      expect(Prakiraan.hitung([10, -1]), isNull);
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
        find.text('Potensi penjualan bruto'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Perkiraan panen'), findsOneWidget);
      expect(find.text('Potensi penjualan bruto'), findsOneWidget);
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
