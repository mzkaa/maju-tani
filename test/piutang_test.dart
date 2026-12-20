import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/piutang.dart';
import 'package:maju_tani/models/transaksi.dart';
import 'package:maju_tani/router.dart';

import 'figma_helper.dart';

/// Catatan yang sudah dijual: tagihan = [kg] × [harga].
Transaksi jual(
  String id, {
  String? pembeli,
  int kg = 10,
  int harga = 1000,
  DateTime? tanggalJual,
  List<int> bayar = const [],
  String sayur = 'Sawi',
}) => Transaksi.terjual(
  id: id,
  nomor: id,
  komoditas: sayur,
  tanggalPanen: DateTime(2026, 10, 1),
  beratPanenKg: kg,
  tanggalJual: tanggalJual ?? DateTime(2026, 10, 2),
  beratTerjualKg: kg,
  hargaPerKg: harga,
  pembeli: pembeli,
  pembayaran: [for (final b in bayar) Pembayaran.baru(tanggal: DateTime(2026, 10, 3), jumlah: b)],
);

void main() {
  group('Piutang.hitung', () {
    test('menjumlahkan sisa per pengepul dan menghitung catatan', () {
      final hasil = Piutang.hitung([
        jual('a', pembeli: 'Pak Dadang', kg: 10, harga: 1000), // 10.000
        jual('b', pembeli: 'Pak Dadang', kg: 5, harga: 2000, bayar: [4000]), // sisa 6.000
        jual('c', pembeli: 'Bu Euis', kg: 3, harga: 1000), // 3.000
      ]);
      expect(hasil.map((p) => p.nama), ['Pak Dadang', 'Bu Euis']);
      expect(hasil[0].totalSisa, 16000);
      expect(hasil[0].jumlahCatatan, 2);
      expect(hasil[1].totalSisa, 3000);
    });

    test('bayar sebagian mengurangi sisa; sisa dari beberapa cicilan', () {
      final hasil = Piutang.hitung([
        jual('a', pembeli: 'Pak Dadang', kg: 10, harga: 1000, bayar: [2000, 3000]),
      ]);
      expect(hasil.single.totalSisa, 5000);
    });

    test('catatan lunas dan belum dijual tidak ikut', () {
      final hasil = Piutang.hitung([
        jual('lunas', pembeli: 'Pak Dadang', bayar: [10000]),
        Transaksi(id: 'x', nomor: 'x', komoditas: 'Sawi', tanggalPanen: DateTime(2026, 10, 1), beratPanenKg: 50),
        jual('sisa', pembeli: 'Pak Dadang', kg: 1, harga: 500),
      ]);
      expect(hasil.single.jumlahCatatan, 1);
      expect(hasil.single.totalSisa, 500);
    });

    test('pengepul yang semua catatannya lunas tidak muncul', () {
      expect(
        Piutang.hitung([
          jual('a', pembeli: 'Pak Dadang', bayar: [10000]),
        ]),
        isEmpty,
      );
      expect(Piutang.hitung(const []), isEmpty);
    });

    test('pembeli kosong, null, atau hanya spasi masuk grup "Tanpa nama"', () {
      final hasil = Piutang.hitung([
        jual('a', pembeli: null, kg: 1, harga: 1000),
        jual('b', pembeli: '', kg: 1, harga: 2000),
        jual('c', pembeli: '   ', kg: 1, harga: 3000),
      ]);
      expect(hasil.length, 1);
      expect(hasil.single.nama, 'Tanpa nama');
      expect(hasil.single.kunci, '');
      expect(hasil.single.totalSisa, 6000);
      expect(hasil.single.jumlahCatatan, 3);
    });

    test('nama yang sama dengan beda huruf besar/kecil dan spasi digabung', () {
      final hasil = Piutang.hitung([
        jual('a', pembeli: 'pak dadang', tanggalJual: DateTime(2026, 10, 1)),
        jual('b', pembeli: '  PAK DADANG ', tanggalJual: DateTime(2026, 10, 5)),
        jual('c', pembeli: 'Pak Dadang', tanggalJual: DateTime(2026, 10, 9)),
      ]);
      expect(hasil.length, 1);
      expect(hasil.single.jumlahCatatan, 3);
      expect(hasil.single.totalSisa, 30000);
      // Penulisan dari catatan terbaru.
      expect(hasil.single.nama, 'Pak Dadang');
      expect(hasil.single.kunci, 'pak dadang');
    });

    test('urut dari sisa terbesar; sisa sama → yang lebih lama menunggu dulu', () {
      final hasil = Piutang.hitung([
        jual('a', pembeli: 'Kecil', kg: 1, harga: 1000),
        jual('b', pembeli: 'Besar', kg: 1, harga: 9000),
        jual('c', pembeli: 'Baru', kg: 1, harga: 5000, tanggalJual: DateTime(2026, 10, 20)),
        jual('d', pembeli: 'Lama', kg: 1, harga: 5000, tanggalJual: DateTime(2026, 10, 3)),
      ]);
      expect(hasil.map((p) => p.nama), ['Besar', 'Lama', 'Baru', 'Kecil']);
    });

    test('tanggal sejak = jual tertua yang belum lunas; lunas lebih tua tidak dihitung', () {
      final hasil = Piutang.hitung([
        jual('lunas-lama', pembeli: 'Pak Dadang', tanggalJual: DateTime(2026, 8, 1), bayar: [10000]),
        jual('b', pembeli: 'Pak Dadang', tanggalJual: DateTime(2026, 10, 9)),
        jual('c', pembeli: 'Pak Dadang', tanggalJual: DateTime(2026, 9, 15)),
      ]);
      expect(hasil.single.sejak, DateTime(2026, 9, 15));
      expect(hasil.single.catatan.map((t) => t.panen.id), ['c', 'b']); // lama dulu
    });

    test('literal "Tanpa nama" ikut grup tanpa nama', () {
      final hasil = Piutang.hitung([jual('a', pembeli: 'Tanpa Nama'), jual('b')]);
      expect(hasil.length, 1);
      expect(hasil.single.jumlahCatatan, 2);
    });
  });

  group('Layar Piutang Pengepul (M32)', () {
    testWidgets('daftar pengepul dari data contoh, sisa terbesar di atas', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.piutang);

      expect(find.text('Piutang Pengepul'), findsOneWidget); // judul header
      expect(find.text('Total belum dibayar'), findsOneWidget);
      expect(find.text('Rp 534.000'), findsOneWidget);
      expect(find.text('2 pengepul · 2 catatan belum lunas'), findsOneWidget);
      expect(find.text('Pak Dadang'), findsOneWidget);
      expect(find.text('Pak Ujang'), findsOneWidget);
      expect(find.text('Rp 414.000'), findsOneWidget);
      expect(find.text('Rp 120.000'), findsOneWidget);
      expect(find.text('sejak 1 Nov 2026'), findsNWidgets(2));
      expect(find.text('1 catatan belum lunas'), findsNWidgets(2));
      expect(tester.getTopLeft(find.text('Pak Dadang')).dy, lessThan(tester.getTopLeft(find.text('Pak Ujang')).dy));
    });

    testWidgets('keadaan kosong: semua sudah lunas', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(
        tester,
        Rute.piutang,
        siapkan: (s) {
          s.catatPembayaran('pt2', tanggal: DateTime(2026, 11, 5), jumlah: 414000);
          s.catatPembayaran('pt3', tanggal: DateTime(2026, 11, 5), jumlah: 120000);
        },
      );
      expect(find.text('Semua pengepul sudah lunas'), findsOneWidget);
      expect(find.text('Total belum dibayar'), findsNothing);
      expect(find.text('Pak Dadang'), findsNothing);
    });

    testWidgets('mengetuk pengepul membuka rincian, mengetuk catatan membuka Catat Pembayaran', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.piutang);

      await tester.tap(find.text('Pak Ujang'));
      await tester.pumpAndSettle();
      expect(find.text('1 catatan belum lunas'), findsOneWidget); // keterangan header
      expect(find.text('Sisa yang belum dibayar'), findsOneWidget);
      expect(find.text('Kangkung'), findsOneWidget);
      expect(find.text('80 kg · diambil 1 Nov 2026'), findsOneWidget);
      expect(find.text('Dibayar Sebagian'), findsOneWidget);
      expect(find.text('Rp 320.000'), findsOneWidget); // tagihan 80 × 4.000
      expect(find.text('Rp 200.000'), findsOneWidget); // sudah dibayar
      expect(find.text('Rp 120.000'), findsNWidgets(2)); // total di atas + sisa catatan

      await tester.tap(find.text('Kangkung'));
      await tester.pumpAndSettle();
      expect(find.text('Catat Pembayaran'), findsWidgets);
    });

    testWidgets('rincian pengepul yang sudah lunas menampilkan keadaan lunas', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.piutangPengepul('tidak-ada'));
      expect(find.text('Sudah lunas semua'), findsWidgets);
    });
  });

  group('Pintu masuk', () {
    testWidgets('kartu "belum dibayar" di Beranda membuka Piutang Pengepul', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.beranda);
      await tester.tap(find.textContaining('belum dibayar').first);
      await tester.pumpAndSettle();
      expect(find.text('Total belum dibayar'), findsOneWidget);
    });

    testWidgets('kartu Piutang Pengepul di Laporan membuka layarnya', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.laporan);
      final kartu = find.text('Rp 534.000 dari 2 pengepul');
      await tester.ensureVisible(kartu);
      await tester.pump();
      await tester.tap(kartu);
      await tester.pumpAndSettle();
      expect(find.text('Total belum dibayar'), findsOneWidget);
    });
  });
}
