import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:maju_tani/data/app_store.dart';
import 'package:maju_tani/data/kalimat_laporan.dart';
import 'package:maju_tani/models/ringkasan.dart';
import 'package:maju_tani/models/transaksi.dart';
import 'package:maju_tani/router.dart';

import 'figma_helper.dart';

/// Panen [kg] pada [panen], diambil [pengepul] (kg × harga) pada [ambil]; [bayar] = (tanggal, jumlah).
Transaksi catatan(
  String id, {
  String sayur = 'Sawi',
  int kg = 100,
  DateTime? panen,
  String? pengepul,
  int? ambilKg,
  int harga = 1000,
  DateTime? ambil,
  List<(DateTime, int)> bayar = const [],
}) => Transaksi(
  id: id,
  nomor: id,
  komoditas: sayur,
  tanggalPanen: panen ?? DateTime(2026, 10, 1),
  beratPanenKg: kg,
  pengambilan: [
    if (ambilKg != null)
      Pengambilan(
        id: 'p$id',
        pengepul: pengepul,
        tanggal: ambil ?? DateTime(2026, 10, 5),
        beratKg: ambilKg,
        hargaPerKg: harga,
        pembayaran: [for (final (t, j) in bayar) Pembayaran.baru(tanggal: t, jumlah: j)],
      ),
  ],
);

RingkasanPeriode oktober(List<Transaksi> semua) =>
    RingkasanPeriode.hitung(semua, DateTime(2026, 10, 1), DateTime(2026, 10, 31));

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('RingkasanPeriode: angka per tanggal kejadian', () {
    test('diambil menurut tanggal ambil, uang menurut tanggal bayar, belum dibayar dan stok sampai hari ini', () {
      final r = oktober([
        // Panen September, diambil dan dibayar sebagian di Oktober: ikut Laporan Oktober.
        catatan(
          'a',
          panen: DateTime(2026, 9, 20),
          kg: 100,
          ambilKg: 60,
          harga: 1000,
          pengepul: 'Pak Dadang',
          bayar: [(DateTime(2026, 10, 10), 20000)],
        ),
        // Diambil September, dibayar Oktober: uang masuk Oktober, pengambilannya tidak.
        catatan(
          'b',
          sayur: 'Bayam',
          panen: DateTime(2026, 9, 1),
          kg: 50,
          ambilKg: 50,
          harga: 2000,
          ambil: DateTime(2026, 9, 3),
          pengepul: 'Bu Euis',
          bayar: [(DateTime(2026, 10, 2), 30000)],
        ),
        // Panen Oktober, belum diambil: ikut panen dan stok.
        catatan('c', sayur: 'Kangkung', kg: 40),
      ]);
      expect(r.diambilKg, 60);
      expect(r.nilaiDiambil, 60000);
      expect(r.uangDiterima, 50000);
      expect(r.panenKg, 40);
      // Sisa: a = 60.000 − 20.000, b = 100.000 − 30.000.
      expect(r.belumDibayar, 110000);
      expect(r.stokKg, 40 + 40); // sisa stok a (100 − 60) + c (40)
      expect(r.pengepulBelumLunas, ['Bu Euis', 'Pak Dadang']); // sisa terbesar dulu
      expect(r.belumTerbanyak, (nama: 'Bayam', rupiah: 70000));
      expect(r.terbanyakDiambil!.nama, 'Sawi');
    });

    test('belum dibayar sama dengan total Piutang Pengepul untuk periode apa pun', () {
      final store = AppStore();
      final piutang = store.piutangPengepul.fold(0, (s, p) => s + p.totalSisa);
      for (final p in PilihanPeriode.values.where((p) => p != PilihanPeriode.pilihTanggal)) {
        store.aturPeriode(p);
        final (awal, akhir) = store.periodeLaporan;
        expect(store.ringkasan(awal, akhir).belumDibayar, piutang, reason: p.name);
      }
    });

    test('daftar pengambilan urut tanggal dan jumlahnya sama dengan total', () {
      final r = oktober([
        catatan('a', ambilKg: 10, ambil: DateTime(2026, 10, 20)),
        catatan('b', ambilKg: 5, ambil: DateTime(2026, 10, 3)),
      ]);
      expect(r.daftarPengambilan.map((p) => p.tanggal.day), [3, 20]);
      expect(r.daftarPengambilan.fold(0, (s, p) => s + p.nilai), r.nilaiDiambil);
    });
  });

  group('kalimatRingkasan', () {
    test('tanpa data apa pun: apa adanya', () {
      expect(
        kalimatRingkasan(oktober(const [])),
        'Belum ada pengambilan atau pembayaran pada periode ini, dan tidak ada yang belum dibayar.',
      );
    });

    test('ada piutang pada banyak pengepul dan banyak sayur', () {
      final k = kalimatRingkasan(
        oktober([
          catatan('a', ambilKg: 60, pengepul: 'Pak Dadang', bayar: [(DateTime(2026, 10, 10), 20000)]),
          catatan('b', sayur: 'Bayam', ambilKg: 10, harga: 2000, pengepul: 'Bu Euis'),
        ]),
      );
      expect(
        k,
        'Pada periode ini pengepul mengambil 70 kg sayur. Uang yang sudah diterima Rp 20.000. '
        'Masih ada Rp 60.000 yang belum dibayar oleh 2 pengepul. Sayur paling banyak diambil: Sawi.',
      );
    });

    test('satu pengepul: disebut namanya; satu sayur: tidak "paling banyak"', () {
      final k = kalimatRingkasan(oktober([catatan('a', ambilKg: 10, pengepul: 'Pak Dadang')]));
      expect(k, contains('Masih ada Rp 10.000 yang belum dibayar oleh Pak Dadang.'));
      expect(k, endsWith('Sayur yang diambil: Sawi.'));
    });

    test('pengepul tanpa nama', () {
      final k = kalimatRingkasan(oktober([catatan('a', ambilKg: 10)]));
      expect(k, contains('belum dibayar oleh pengepul tanpa nama.'));
    });

    test('tanpa piutang: semua lunas', () {
      final k = kalimatRingkasan(
        oktober([
          catatan('a', ambilKg: 10, pengepul: 'Pak Dadang', bayar: [(DateTime(2026, 10, 6), 10000)]),
        ]),
      );
      expect(k, contains('Semua pengepul sudah lunas.'));
      expect(k, isNot(contains('belum dibayar oleh')));
    });

    test('belum ada pengambilan tapi ada utang lama: tidak mengarang pengambilan', () {
      final k = kalimatRingkasan(
        oktober([catatan('a', ambilKg: 10, pengepul: 'Pak Dadang', ambil: DateTime(2026, 9, 5))]),
      );
      expect(
        k,
        'Pada periode ini belum ada sayur yang diambil pengepul. Belum ada uang yang masuk. '
        'Masih ada Rp 10.000 yang belum dibayar oleh Pak Dadang.',
      );
    });
  });

  testWidgets('Laporan: "Belum dibayar" di angka utama sama dengan kartu Piutang Pengepul', (tester) async {
    await siapkanLayarFigma(tester);
    await tampilkan(tester, Rute.laporan, siapkan: (s) => s.aturPeriode(PilihanPeriode.bulanLalu));
    // Bulan lalu pun menampilkan seluruh utang (bukan hanya utang panen bulan itu).
    expect(find.text('Rp 534.000'), findsOneWidget);
    expect(find.text('Rp 534.000 dari 2 pengepul'), findsOneWidget);
  });
}
