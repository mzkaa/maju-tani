import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maju_tani/data/database.dart';
import 'package:maju_tani/data/server.dart';
import 'package:maju_tani/models/transaksi.dart';
import 'package:maju_tani/router.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'figma_helper.dart';

Transaksi _panenDiambilDua() => Transaksi(
  id: 'x1',
  nomor: 'PJ-001',
  komoditas: 'Bayam',
  tanggalPanen: DateTime(2026, 11, 1, 7, 0),
  beratPanenKg: 500,
  pengambilan: [
    Pengambilan(
      id: 'a1',
      pengepul: 'Pak A',
      tanggal: DateTime(2026, 11, 2, 9, 0),
      beratKg: 100,
      hargaPerKg: 4500,
      pembayaran: [Pembayaran.baru(tanggal: DateTime(2026, 11, 3, 9, 0), jumlah: 450000)],
    ),
    Pengambilan(id: 'a2', pengepul: 'Bu B', tanggal: DateTime(2026, 11, 4, 9, 0), beratKg: 150, hargaPerKg: 5000),
  ],
);

void main() {
  sqfliteFfiInit();

  group('Model Transaksi', () {
    test('stok = panen - semua pengambilan; panen tanpa pengambilan masih utuh di stok', () {
      final t = _panenDiambilDua();
      expect(t.stokKg, 250);
      expect(t.beratTerjualKg, 250);
      expect(t.totalPenjualan, 450000 + 750000);
      expect(t.hargaPerKg, 4800); // rata-rata dibobot berat
      expect(t.pembeli, 'Pak A, Bu B');
      expect(t.status, StatusTransaksi.dibayarSebagian);

      final kosong = Transaksi(id: 'y', nomor: 'PJ-002', komoditas: 'Sawi', tanggalPanen: _t, beratPanenKg: 80);
      expect(kosong.stokKg, 80);
      expect(kosong.sudahDijual, isFalse);
      expect(kosong.status, StatusTransaksi.menungguPenjualan);
      expect(kosong.sisaTagihan, 0);
    });
  });

  group('Server: pengambilan dikirim dan dibaca ulang', () {
    test('bolak-balik tanpa kehilangan pengambilan dan pembayaran', () {
      final json = Server.dariTransaksi((data: _panenDiambilDua(), diubah: DateTime(2026, 11, 5)));
      final balik = Server.keTransaksi(json.map((k, v) => MapEntry(k, v)));
      expect(balik.pengambilan.map((a) => (a.id, a.pengepul, a.beratKg, a.hargaPerKg, a.totalDibayar)), [
        ('a1', 'Pak A', 100, 4500, 450000),
        ('a2', 'Bu B', 150, 5000, 0),
      ]);
      // Kolom ringkasan lama tetap diisi agar cocok dengan skema server yang lama.
      expect(json['berat_terjual_kg'], 250);
      expect(json['pembeli'], 'Pak A, Bu B');
    });

    test('baris lama dari server (tanpa pengambilan) dibaca sebagai satu pengambilan "p<id>"', () {
      final t = Server.keTransaksi({
        'id': 't9',
        'nomor': 'PJ-009',
        'komoditas': 'Kangkung',
        'tanggal_panen': '2026-10-30T09:20:00Z',
        'berat_panen_kg': 80,
        'tanggal_jual': '2026-11-01T02:10:00Z',
        'berat_terjual_kg': 80,
        'harga_per_kg': 4000,
        'pembeli': 'Pak Ujang',
        'pembayaran': [
          {'tanggal': '2026-11-02T07:05:00Z', 'jumlah': 200000},
        ],
        'pengambilan': <Object?>[],
      });
      expect(t.pengambilan.single.id, 'pt9');
      expect(t.pengambilan.single.pengepul, 'Pak Ujang');
      expect(t.pengambilan.single.totalDibayar, 200000);
      expect(t.sisaTagihan, 120000);
    });

    test('baris lama yang belum dijual dibaca sebagai stok', () {
      final t = Server.keTransaksi({
        'id': 't1',
        'nomor': 'PJ-001',
        'komoditas': 'Sawi',
        'tanggal_panen': '2026-11-03T08:40:00Z',
        'berat_panen_kg': 120,
      });
      expect(t.pengambilan, isEmpty);
      expect(t.stokKg, 120);
    });
  });

  group('SQLite versi 4', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('maju_tani_db_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('database versi 3 dimigrasi: catatan terjual jadi satu pengambilan, pembayaran ikut menempel', () async {
      final path = '${dir.path}/lama.db';
      final lama = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE komoditas (nama TEXT PRIMARY KEY, aktif INTEGER NOT NULL, satuan TEXT NOT NULL, '
              'harga_acuan INTEGER, diubah INTEGER NOT NULL DEFAULT 0)',
            );
            await db.execute(
              'CREATE TABLE transaksi (id TEXT PRIMARY KEY, nomor TEXT NOT NULL, komoditas TEXT NOT NULL, '
              'tanggal_panen INTEGER NOT NULL, berat_panen_kg INTEGER NOT NULL, tanggal_jual INTEGER, '
              'berat_terjual_kg INTEGER, harga_per_kg INTEGER, pembeli TEXT, diubah INTEGER NOT NULL DEFAULT 0)',
            );
            await db.execute(
              'CREATE TABLE pembayaran (id INTEGER PRIMARY KEY AUTOINCREMENT, '
              'transaksi_id TEXT NOT NULL REFERENCES transaksi(id) ON DELETE CASCADE, '
              'tanggal INTEGER NOT NULL, jumlah INTEGER NOT NULL)',
            );
            await db.execute('CREATE TABLE pengaturan (kunci TEXT PRIMARY KEY, nilai TEXT NOT NULL)');
            await db.execute('CREATE TABLE notif_dibaca (id TEXT PRIMARY KEY)');
            await db.execute(
              'CREATE TABLE akun (id INTEGER PRIMARY KEY CHECK (id = 1), nama_pengguna TEXT NOT NULL, '
              'garam TEXT NOT NULL, hash_sandi TEXT NOT NULL)',
            );
            final tgl = DateTime(2026, 11, 1).millisecondsSinceEpoch;
            await db.insert('transaksi', {
              'id': 'a',
              'nomor': 'PJ-001',
              'komoditas': 'Bayam',
              'tanggal_panen': tgl,
              'berat_panen_kg': 100,
              'tanggal_jual': tgl,
              'berat_terjual_kg': 90,
              'harga_per_kg': 4000,
              'pembeli': 'Pak Dadang',
            });
            await db.insert('transaksi', {
              'id': 'b',
              'nomor': 'PJ-002',
              'komoditas': 'Sawi',
              'tanggal_panen': tgl,
              'berat_panen_kg': 50,
            });
            await db.insert('pembayaran', {'transaksi_id': 'a', 'tanggal': tgl, 'jumlah': 100000});
          },
        ),
      );
      await lama.close();

      final db = await Penyimpanan.buka(lokasi: path, factory: databaseFactoryFfi);
      final data = await db.muat();
      final a = data.transaksi.singleWhere((t) => t.id == 'a');
      expect(a.pengambilan.single.id, 'pa');
      expect(a.pengambilan.single.pengepul, 'Pak Dadang');
      expect(a.beratTerjualKg, 90);
      expect(a.stokKg, 10);
      expect(a.totalPenjualan, 360000);
      expect(a.totalDibayar, 100000);
      expect(a.status, StatusTransaksi.dibayarSebagian);
      final b = data.transaksi.singleWhere((t) => t.id == 'b');
      expect(b.pengambilan, isEmpty);
      expect(b.stokKg, 50);

      // Simpan ulang dan buka lagi: tidak ada pengambilan atau pembayaran ganda.
      await db.simpanTransaksi(a);
      final ulang = (await db.muat()).transaksi.singleWhere((t) => t.id == 'a');
      expect(ulang.pengambilan, hasLength(1));
      expect(ulang.pembayaran, hasLength(1));
      await db.tutup();
    });
  });

  group('Layar Stok (M33)', () {
    testWidgets('menampilkan sisa stok per panen; mengetuk membuka Catat Pengambilan', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(tester, Rute.stok);
      expect(find.text('Stok Sayur'), findsOneWidget);
      // Data contoh: Sawi 120 kg (belum diambil), Bayam 3 kg sisa (95 - 92), Selada 2 kg sisa (60 - 58).
      expect(find.text('Sisa stok sekarang'), findsOneWidget);
      expect(find.text('Sawi 120 kg · Bayam 3 kg · Selada 2 kg'), findsOneWidget);
      expect(find.text('125 kg'), findsOneWidget);
      expect(find.text('Sudah diambil 92 kg'), findsOneWidget);

      await tester.tap(find.text('Sawi').first);
      await tester.pumpAndSettle();
      expect(find.text('Simpan Pengambilan'), findsOneWidget);
    });

    testWidgets('stok kosong menampilkan keadaan kosong', (tester) async {
      await siapkanLayarFigma(tester);
      await tampilkan(
        tester,
        Rute.stok,
        siapkan: (s) {
          s.catatPengambilan('t1', tanggal: s.hariIni, beratKg: 120, hargaPerKg: 5000);
          s.catatPengambilan('t2', tanggal: s.hariIni, beratKg: 3, hargaPerKg: 4500);
          s.catatPengambilan('t4', tanggal: s.hariIni, beratKg: 2, hargaPerKg: 7000);
        },
      );
      expect(find.text('Stok kosong'), findsOneWidget);
      expect(find.text('Sisa stok sekarang'), findsNothing);
    });
  });
}

final _t = DateTime(2026, 11, 1);
