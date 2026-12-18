import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:provider/provider.dart';
import 'package:maju_tani/router.dart';

import 'figma_helper.dart';

void main() {
  testWidgets('M09 Catat Pengambilan: isian, simpan, stok berkurang, dan tagihan masuk ke pengepul', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.catatPengambilan('t1'));
    for (final teks in [
      'Catat Pengambilan',
      'Isi saat pengepul mengambil sayur',
      'Sawi',
      'Di Stok',
      'Panen 03 Nov 2026 · 120 kg · No. PJ-011',
      'Sisa stok 120 kg',
      'Nama pengepul',
      'Tanggal diambil',
      'Berat yang diambil',
      'Harga jual per kg',
      'Paling banyak 120 kg (sisa stok)',
      'Simpan Pengambilan',
    ]) {
      expect(find.text(teks), findsOneWidget, reason: teks);
    }
    final store = Provider.of<AppStore>(tester.element(find.text('Sawi')), listen: false);

    // Data contoh mengisi Pak Dadang, 118 kg, Rp 5.200 (seperti di Figma): total Rp 613.600.
    expect(find.text('Rp 613.600'), findsOneWidget);
    await tester.tap(find.text('Simpan Pengambilan'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    final t = store.cariTransaksi('t1')!;
    expect(t.pengambilan.single.pengepul, 'Pak Dadang');
    expect(t.stokKg, 2);
    expect(t.totalPenjualan, 613600);
    expect(store.piutangDari('pak dadang')!.totalSisa, 414000 + 613600);
  });

  testWidgets('M09 Catat Pengambilan menolak berat lebih dari sisa stok', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.catatPengambilan('t1'));
    await tester.enterText(find.byType(TextField).at(1), '121');
    await tester.tap(find.text('Simpan Pengambilan'));
    await tester.pumpAndSettle();
    expect(find.text('Isi berat antara 1 dan 120 kg (sisa stok)'), findsOneWidget);
    final store = Provider.of<AppStore>(tester.element(find.text('Sawi')), listen: false);
    expect(store.cariTransaksi('t1')!.pengambilan, isEmpty);
  });

  testWidgets('M10 Catat Pembayaran → M14 sesuai Figma', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.catatPembayaran('pt3'));
    cocokkanPosisi(tester, const {
      'Catat Pembayaran': Offset(78, 54),
      'Boleh dicicil atau langsung lunas': Offset(78, 84),
      'Kangkung · Pak Ujang': Offset(85, 158),
      'Dibayar Sebagian': Offset(85, 181),
      'Sisa yang belum dibayar': Offset(31, 204),
      'Sudah dibayar Rp 200.000 dari Rp 320.000': Offset(31, 288),
      'Tanggal uang diterima': Offset(17, 372),
      'Berapa yang dibayar?': Offset(17, 486),
      'Lunas semua': Offset(56, 530.5),
      'Sebagian dulu': Offset(192.6, 530.5),
      'Jumlah uang diterima': Offset(17, 579),
      'Paling banyak Rp 120.000 (sisa tagihan)': Offset(17, 687),
      'Setelah disimpan, status jadi': Offset(30, 741),
      'Lunas': Offset(289.4, 743),
      'Simpan Pembayaran': Offset(127, 786.5),
    });

    await tester.tap(find.text('Simpan Pembayaran'));
    await tester.pumpAndSettle();
    cocokkanPosisi(tester, const {
      'Pembayaran tersimpan': Offset(17, 202),
      'Kangkung: uang Rp 120.000 diterima 5 Nov 2026. Semua sudah dibayar.': Offset(17, 253),
      'Status': Offset(36, 338),
      'Lunas': Offset(314, 337),
      'Riwayat pembayaran bisa dilihat di rincian transaksi.': Offset(36, 382),
      'Kembali ke Beranda': Offset(130, 668.5),
      'Lihat & Cetak Nota': Offset(118, 727.5),
      'Lihat Rincian': Offset(160, 786.5),
    });
  });
}
