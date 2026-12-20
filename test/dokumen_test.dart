import 'dart:convert';

import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:maju_tani/data/dokumen.dart';
import 'package:maju_tani/data/piutang.dart';
import 'package:maju_tani/models/transaksi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('id_ID'));

  AppStore bulanLalu() => AppStore()..aturPeriode(PilihanPeriode.bulanLalu);

  test('Laporan PDF dibuat untuk setiap jenis', () async {
    for (final jenis in JenisDokumen.values) {
      final f = await Dokumen.buatLaporan(bulanLalu(), jenis, pdf: true);
      expect(latin1.decode(f.isi.sublist(0, 5)), '%PDF-', reason: jenis.name);
      expect(f.halaman, greaterThanOrEqualTo(1));
      // Piutang bukan per periode: namanya memakai tanggal cetak (5 Nov 2026 di data contoh).
      expect(f.nama, jenis == JenisDokumen.piutang ? endsWith('-5-Nov-2026.pdf') : endsWith('-Okt-2026.pdf'));
    }
  });

  test('Laporan Excel berisi baris penjualan dan total', () async {
    final f = await Dokumen.buatLaporan(bulanLalu(), JenisDokumen.penjualan, pdf: false);
    expect(f.nama, 'Laporan-Penjualan-Okt-2026.xlsx');
    final lembar = xl.Excel.decodeBytes(f.isi)['Laporan Penjualan'];
    final teks = [for (final r in lembar.rows) r.map((c) => c?.value?.toString() ?? '').join('|')];
    // Baris 2 = kalimat ringkasan, baris 3 kosong, baris 4 = judul kolom.
    expect(teks[2], startsWith('Pada periode ini'));
    expect(teks[4], 'Tanggal|Sayur|Berat|Jumlah');
    expect(teks.where((t) => t.startsWith('Nilai pengambilan|')), hasLength(1));
    expect(teks.where((t) => t.startsWith('Uang sudah diterima|')), hasLength(1));
    expect(teks.where((t) => t.startsWith('Belum dibayar (sampai hari ini)|')), hasLength(1));
  });

  test('Nota pembayaran PDF', () async {
    final t = AppStore().cariTransaksi('t3')!;
    final nota = await Dokumen.buatNota(t, 'Pak Pemilik');
    expect(latin1.decode(nota.isi.sublist(0, 5)), '%PDF-');
    expect(nota.nama, 'Nota-NP-2026-1102-PJ-009.pdf');
  });

  group('Dokumen Piutang Pengepul', () {
    final hariIni = DateTime(2026, 11, 5);

    /// Pengambilan [kg] × [harga], dibayar [bayar] rupiah (bila > 0), diambil [tanggal].
    Transaksi ambil(String id, String? pengepul, int kg, int harga, {int bayar = 0, DateTime? tanggal}) =>
        Transaksi.terjual(
          id: id,
          nomor: id,
          komoditas: 'Sawi',
          tanggalPanen: DateTime(2026, 10, 1),
          beratPanenKg: kg,
          tanggalJual: tanggal ?? DateTime(2026, 10, 10),
          beratTerjualKg: kg,
          hargaPerKg: harga,
          pembeli: pengepul,
          pembayaran: [if (bayar > 0) Pembayaran.baru(tanggal: DateTime(2026, 10, 12), jumlah: bayar)],
        );

    TabelDokumen tabel(List<Transaksi> semua) => TabelDokumen.piutang(Piutang.hitung(semua), hariIni);

    List<String> baris(TabelDokumen t) => [
      for (final b in t.baris) [for (final (i, v) in b.indexed) t.teks(i, v)].join('|'),
    ];

    test('satu baris per pengepul: jumlah belum lunas, sisa, tanggal tertua; total di ringkasan', () {
      final t = tabel([
        ambil('a', 'Pak Dadang', 10, 1000, tanggal: DateTime(2026, 10, 20)), // 10.000
        ambil('b', 'pak dadang ', 5, 2000, bayar: 4000, tanggal: DateTime(2026, 10, 8)), // sisa 6.000
        ambil('c', 'Bu Euis', 3, 1000, tanggal: DateTime(2026, 10, 15)), // 3.000
        ambil('lunas', 'Bu Euis', 4, 1000, bayar: 4000), // tidak ikut
      ]);
      expect(t.kolom.map((k) => k.$1), ['Pengepul', 'Belum lunas', 'Sisa utang', 'Sejak']);
      expect(baris(t), ['Pak Dadang|2 pengambilan|Rp16.000|08/10', 'Bu Euis|1 pengambilan|Rp3.000|15/10']);
      expect(t.ringkasan, [('Total piutang', 19000)]);
      expect(t.waktu, 'per 5 November 2026');
    });

    test('pengepul tanpa nama tampil sebagai "Tanpa nama"', () {
      final t = tabel([ambil('a', null, 2, 1000), ambil('b', '  tanpa nama ', 1, 500)]);
      expect(baris(t), ['Tanpa nama|2 pengambilan|Rp2.500|10/10']);
      expect(t.ringkasan, [('Total piutang', 2500)]);
    });

    test('semua lunas: tidak ada baris, pesan "Semua pengepul sudah lunas", tanpa total', () {
      final t = tabel([ambil('a', 'Pak Dadang', 4, 1000, bayar: 4000)]);
      expect(t.baris, isEmpty);
      expect(t.pesanKosong, 'Semua pengepul sudah lunas.');
      expect(t.ringkasan, isEmpty);
    });

    test('dari AppStore memakai piutangPengepul yang sama dengan layar Piutang', () {
      final store = AppStore();
      final t = TabelDokumen.dari(store, JenisDokumen.piutang);
      expect(t.baris.map((b) => b[0]), store.piutangPengepul.map((p) => p.nama));
      expect(t.ringkasan.single.$2, store.piutangPengepul.fold(0, (s, p) => s + p.totalSisa));
      expect(t.waktu, 'per 5 November 2026');
    });

    test('Excel memuat data yang sama dengan tabel: judul, posisi, baris, dan total', () {
      final t = tabel([
        ambil('a', 'Pak Dadang', 10, 1000, tanggal: DateTime(2026, 10, 20)),
        ambil('c', null, 3, 1000, tanggal: DateTime(2026, 10, 15)),
      ]);
      final lembar = xl.Excel.decodeBytes(Dokumen.laporanExcel(AppStore(), t))['Piutang Pengepul'];
      final teks = [
        for (final r in lembar.rows) r.map((c) => c?.value?.toString() ?? '').join('|').replaceAll(RegExp(r'\|+$'), ''),
      ];
      expect(teks[0], 'Mitra Maju Tani · Piutang Pengepul');
      expect(teks[1], 'Posisi per 5 November 2026');
      expect(teks[3], 'Pengepul|Belum lunas|Sisa utang|Sejak');
      expect(teks[4], startsWith('Pak Dadang|1|10000|'));
      expect(teks[5], startsWith('Tanpa nama|1|3000|'));
      expect(teks.where((x) => x == 'Total piutang|13000'), hasLength(1));
    });

    test('Excel dan PDF tetap dibuat saat semua sudah lunas', () async {
      final t = tabel(const []);
      final lembar = xl.Excel.decodeBytes(Dokumen.laporanExcel(AppStore(), t))['Piutang Pengepul'];
      final teks = [
        for (final r in lembar.rows) r.map((c) => c?.value?.toString() ?? '').join('|').replaceAll(RegExp(r'\|+$'), ''),
      ];
      expect(teks.where((x) => x.startsWith('Total piutang')), isEmpty);
      final pdf = await Dokumen.buatLaporan(AppStore(), JenisDokumen.piutang, pdf: true);
      expect(pdf.nama, 'Piutang-Pengepul-5-Nov-2026.pdf');
      expect(pdf.perPeriode, isFalse);
    });
  });
}
