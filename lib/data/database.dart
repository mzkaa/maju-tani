import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/komoditas.dart';
import '../models/transaksi.dart';

/// Akun pemilik yang terakhir masuk di HP ini.
typedef AkunTersimpan = ({String namaPengguna, String garam, String hashSandi});

/// Waktu terakhir diubah tiap catatan (kunci: id transaksi / nama komoditas), untuk sinkronisasi server.
typedef WaktuDiubah = ({Map<String, DateTime> transaksi, Map<String, DateTime> komoditas});

/// Isi database saat aplikasi dibuka.
typedef DataTersimpan = ({
  List<Transaksi> transaksi,
  List<Komoditas> komoditas,
  Map<String, String> pengaturan,
  Set<String> notifDibaca,
  AkunTersimpan? akun,
});

/// Database lokal (SQLite) di HP. Semua tanggal disimpan sebagai milidetik.
class Penyimpanan {
  Penyimpanan._(this._factory, this._db);

  final DatabaseFactory _factory;
  final Database _db;

  /// Komoditas awal saat aplikasi pertama kali dipasang.
  static const komoditasAwal = ['Sawi', 'Bayam', 'Kangkung', 'Selada', 'Daun Bawang'];

  /// Membuka database aplikasi; [lokasi] diisi saat test (mis. [inMemoryDatabasePath]).
  static Future<Penyimpanan> buka({String? lokasi, DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final path = lokasi ?? p.join(await f.getDatabasesPath(), 'maju_tani.db');
    final db = await f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, versi) async {
          await _buatTabel(db);
          await _buatTabelAkun(db);
          await _tambahKolomDiubah(db);
          await _buatTabelPengambilan(db);
          await _tambahKodePembayaranDanDasar(db);
        },
        onUpgrade: (db, lama, baru) async {
          if (lama < 2) await _buatTabelAkun(db);
          if (lama < 3) await _tambahKolomDiubah(db);
          if (lama < 4) await _migrasiPengambilan(db);
          if (lama < 5) {
            await _tambahKodePembayaranDanDasar(db);
            await _isiKodePembayaranLama(db);
          }
        },
      ),
    );
    return Penyimpanan._(f, db);
  }

  /// Versi 2: akun pemilik (hanya satu baris).
  static Future<void> _buatTabelAkun(Database db) => db.execute('''
    CREATE TABLE akun (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      nama_pengguna TEXT NOT NULL,
      garam TEXT NOT NULL,
      hash_sandi TEXT NOT NULL
    )''');

  /// Versi 3: waktu terakhir diubah (milidetik) untuk sinkronisasi server. 0 = belum pernah
  /// diubah di HP ini (mis. komoditas bawaan), sehingga versi server yang dipakai.
  static Future<void> _tambahKolomDiubah(Database db) async {
    await db.execute('ALTER TABLE transaksi ADD COLUMN diubah INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE komoditas ADD COLUMN diubah INTEGER NOT NULL DEFAULT 0');
  }

  /// Versi 4: pengambilan (pengepul mengambil sebagian panen). Pembayaran menempel ke pengambilan.
  static Future<void> _buatTabelPengambilan(Database db) async {
    await db.execute('''
      CREATE TABLE pengambilan (
        id TEXT PRIMARY KEY,
        transaksi_id TEXT NOT NULL REFERENCES transaksi(id) ON DELETE CASCADE,
        pengepul TEXT,
        tanggal INTEGER NOT NULL,
        berat_kg INTEGER NOT NULL,
        harga_per_kg INTEGER NOT NULL
      )''');
    await db.execute('ALTER TABLE pembayaran ADD COLUMN pengambilan_id TEXT');
  }

  /// Catatan lama yang sudah dijual menjadi satu pengambilan (id "p" + id catatan), dan semua
  /// pembayarannya menempel ke pengambilan itu. Kolom penjualan lama di tabel transaksi tidak dipakai lagi.
  static Future<void> _migrasiPengambilan(Database db) async {
    await _buatTabelPengambilan(db);
    await db.execute('''
      INSERT INTO pengambilan (id, transaksi_id, pengepul, tanggal, berat_kg, harga_per_kg)
      SELECT 'p' || id, id, pembeli, tanggal_jual, berat_terjual_kg, harga_per_kg
      FROM transaksi
      WHERE tanggal_jual IS NOT NULL AND berat_terjual_kg IS NOT NULL AND harga_per_kg IS NOT NULL''');
    await db.execute("UPDATE pembayaran SET pengambilan_id = 'p' || transaksi_id");
  }

  /// Versi 5: tiap pembayaran punya kode (id) tetap, dan tabel salinan terakhir yang tersinkron per catatan
  /// (`sinkron_dasar`, dipakai menggabungkan perubahan dari dua HP). Hanya menambah; data lama tidak diubah.
  static Future<void> _tambahKodePembayaranDanDasar(Database db) async {
    await db.execute('ALTER TABLE pembayaran ADD COLUMN kode TEXT');
    await db.execute('CREATE TABLE sinkron_dasar (transaksi_id TEXT PRIMARY KEY, json TEXT NOT NULL)');
  }

  /// Pembayaran lama diberi kode tetap yang sama dengan hasil [Pembayaran.dariLama], supaya HP lain yang
  /// membaca data lama dari server mendapat kode yang sama.
  static Future<void> _isiKodePembayaranLama(Database db) async {
    final perPengambilan = <String, List<Map<String, Object?>>>{};
    for (final r in await db.query('pembayaran', orderBy: 'id')) {
      perPengambilan.putIfAbsent(r['pengambilan_id'] as String? ?? 'p${r['transaksi_id']}', () => []).add(r);
    }
    final b = db.batch();
    for (final MapEntry(key: ambilId, value: baris) in perPengambilan.entries) {
      final kode = Pembayaran.dariLama(ambilId, [
        for (final r in baris) (tanggal: _tanggal(r['tanggal'])!, jumlah: r['jumlah']! as int),
      ]);
      for (final (i, r) in baris.indexed) {
        b.update('pembayaran', {'kode': kode[i].id}, where: 'id = ?', whereArgs: [r['id']]);
      }
    }
    await b.commit(noResult: true);
  }

  static Future<void> _buatTabel(Database db) async {
    final b = db.batch()
      ..execute('''
        CREATE TABLE komoditas (
          nama TEXT PRIMARY KEY,
          aktif INTEGER NOT NULL,
          satuan TEXT NOT NULL,
          harga_acuan INTEGER
        )''')
      ..execute('''
        CREATE TABLE transaksi (
          id TEXT PRIMARY KEY,
          nomor TEXT NOT NULL,
          komoditas TEXT NOT NULL,
          tanggal_panen INTEGER NOT NULL,
          berat_panen_kg INTEGER NOT NULL,
          tanggal_jual INTEGER,
          berat_terjual_kg INTEGER,
          harga_per_kg INTEGER,
          pembeli TEXT
        )''')
      ..execute('''
        CREATE TABLE pembayaran (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          transaksi_id TEXT NOT NULL REFERENCES transaksi(id) ON DELETE CASCADE,
          tanggal INTEGER NOT NULL,
          jumlah INTEGER NOT NULL
        )''')
      ..execute('CREATE TABLE pengaturan (kunci TEXT PRIMARY KEY, nilai TEXT NOT NULL)')
      ..execute('CREATE TABLE notif_dibaca (id TEXT PRIMARY KEY)');
    _isiKomoditasAwal(b);
    await b.commit(noResult: true);
  }

  static void _isiKomoditasAwal(Batch b) {
    for (final nama in komoditasAwal) {
      b.insert('komoditas', {'nama': nama, 'aktif': 1, 'satuan': const Komoditas(nama: '').satuan});
    }
  }

  /// Menghapus semua catatan dan komoditas (kembali ke komoditas awal), mis. saat akun lain masuk di HP ini.
  /// Akun, pengaturan tampilan, dan pengaturan lain tetap.
  Future<void> kosongkanData() async {
    final b = _db.batch()
      ..delete('pembayaran')
      ..delete('pengambilan')
      ..delete('sinkron_dasar')
      ..delete('transaksi')
      ..delete('komoditas')
      ..delete('notif_dibaca');
    _isiKomoditasAwal(b);
    await b.commit(noResult: true);
  }

  Future<DataTersimpan> muat() async {
    final bayar = <String, List<Pembayaran>>{};
    final tanpaKode = <String, List<({DateTime tanggal, int jumlah})>>{};
    for (final r in await _db.query('pembayaran', orderBy: 'tanggal, id')) {
      final ambilId = r['pengambilan_id'] as String? ?? 'p${r['transaksi_id']}';
      final tanggal = _tanggal(r['tanggal'])!;
      final jumlah = r['jumlah']! as int;
      final kode = r['kode'] as String?;
      if (kode == null) {
        tanpaKode.putIfAbsent(ambilId, () => []).add((tanggal: tanggal, jumlah: jumlah));
      } else {
        bayar.putIfAbsent(ambilId, () => []).add(Pembayaran(id: kode, tanggal: tanggal, jumlah: jumlah));
      }
    }
    // Berjaga-jaga: baris tanpa kode (seharusnya sudah diisi saat upgrade) mendapat kode tetap dari isinya.
    tanpaKode.forEach((ambilId, daftar) => (bayar[ambilId] ??= []).addAll(Pembayaran.dariLama(ambilId, daftar)));
    final ambil = <String, List<Pengambilan>>{};
    for (final r in await _db.query('pengambilan', orderBy: 'tanggal, rowid')) {
      ambil
          .putIfAbsent(r['transaksi_id']! as String, () => [])
          .add(
            Pengambilan(
              id: r['id']! as String,
              pengepul: r['pengepul'] as String?,
              tanggal: _tanggal(r['tanggal'])!,
              beratKg: r['berat_kg']! as int,
              hargaPerKg: r['harga_per_kg']! as int,
              pembayaran: bayar[r['id']] ?? const [],
            ),
          );
    }
    return (
      transaksi: [
        for (final r in await _db.query('transaksi'))
          Transaksi(
            id: r['id']! as String,
            nomor: r['nomor']! as String,
            komoditas: r['komoditas']! as String,
            tanggalPanen: _tanggal(r['tanggal_panen'])!,
            beratPanenKg: r['berat_panen_kg']! as int,
            pengambilan: ambil[r['id']] ?? const [],
          ),
      ],
      // Urutan rowid = urutan ditambahkan (tetap walau nama diubah).
      komoditas: [
        for (final r in await _db.query('komoditas', orderBy: 'rowid'))
          Komoditas(
            nama: r['nama']! as String,
            aktif: r['aktif'] == 1,
            satuan: r['satuan']! as String,
            hargaAcuan: r['harga_acuan'] as int?,
          ),
      ],
      pengaturan: {for (final r in await _db.query('pengaturan')) r['kunci']! as String: r['nilai']! as String},
      notifDibaca: {for (final r in await _db.query('notif_dibaca')) r['id']! as String},
      akun: [
        for (final r in await _db.query('akun'))
          (
            namaPengguna: r['nama_pengguna']! as String,
            garam: r['garam']! as String,
            hashSandi: r['hash_sandi']! as String,
          ),
      ].firstOrNull,
    );
  }

  /// Menyimpan satu catatan panen beserta seluruh pengambilan dan pembayarannya. [diubah] diisi saat
  /// menyimpan data dari server; bila kosong dipakai waktu sekarang.
  Future<void> simpanTransaksi(Transaksi t, {DateTime? diubah}) => _db.transaction((tx) async {
    await tx.insert('transaksi', {
      'id': t.id,
      'nomor': t.nomor,
      'komoditas': t.komoditas,
      'tanggal_panen': t.tanggalPanen.millisecondsSinceEpoch,
      'berat_panen_kg': t.beratPanenKg,
      'diubah': (diubah ?? DateTime.now()).millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await tx.delete('pembayaran', where: 'transaksi_id = ?', whereArgs: [t.id]);
    await tx.delete('pengambilan', where: 'transaksi_id = ?', whereArgs: [t.id]);
    for (final a in t.pengambilan) {
      await tx.insert('pengambilan', {
        'id': a.id,
        'transaksi_id': t.id,
        'pengepul': a.pengepul,
        'tanggal': a.tanggal.millisecondsSinceEpoch,
        'berat_kg': a.beratKg,
        'harga_per_kg': a.hargaPerKg,
      });
      for (final b in a.pembayaran) {
        await tx.insert('pembayaran', {
          'kode': b.id,
          'transaksi_id': t.id,
          'pengambilan_id': a.id,
          'tanggal': b.tanggal.millisecondsSinceEpoch,
          'jumlah': b.jumlah,
        });
      }
    }
  });

  Future<void> tambahKomoditas(Komoditas k) => _db.insert('komoditas', _barisKomoditas(k, DateTime.now()));

  /// Menyimpan komoditas dari server: diperbarui di tempat (urutan tetap), atau ditambahkan di akhir.
  Future<void> simpanKomoditas(Komoditas k, {required DateTime diubah}) async {
    final baris = _barisKomoditas(k, diubah);
    if (await _db.update('komoditas', baris, where: 'nama = ?', whereArgs: [k.nama]) == 0) {
      await _db.insert('komoditas', baris);
    }
  }

  /// Mengubah komoditas; bila namanya berubah, catatan panennya ikut diganti.
  Future<void> ubahKomoditas(String namaLama, Komoditas k) => _db.transaction((tx) async {
    final sekarang = DateTime.now();
    await tx.update('komoditas', _barisKomoditas(k, sekarang), where: 'nama = ?', whereArgs: [namaLama]);
    if (k.nama != namaLama) {
      await tx.update(
        'transaksi',
        {'komoditas': k.nama, 'diubah': sekarang.millisecondsSinceEpoch},
        where: 'komoditas = ?',
        whereArgs: [namaLama],
      );
    }
  });

  /// Salinan terakhir yang sudah tersinkron per catatan (id catatan → JSON), pembanding saat menggabungkan.
  Future<Map<String, String>> muatDasar() async => {
    for (final r in await _db.query('sinkron_dasar')) r['transaksi_id']! as String: r['json']! as String,
  };

  Future<void> simpanDasar(Map<String, String> dasar) async {
    if (dasar.isEmpty) return;
    final b = _db.batch();
    dasar.forEach(
      (id, json) =>
          b.insert('sinkron_dasar', {'transaksi_id': id, 'json': json}, conflictAlgorithm: ConflictAlgorithm.replace),
    );
    await b.commit(noResult: true);
  }

  Future<WaktuDiubah> waktuDiubah() async {
    Future<Map<String, DateTime>> baca(String tabel, String kunci) async => {
      for (final r in await _db.query(tabel, columns: [kunci, 'diubah']))
        r[kunci]! as String: DateTime.fromMillisecondsSinceEpoch(r['diubah']! as int),
    };
    return (transaksi: await baca('transaksi', 'id'), komoditas: await baca('komoditas', 'nama'));
  }

  Future<void> simpanPengaturan(String kunci, String nilai) =>
      _db.insert('pengaturan', {'kunci': kunci, 'nilai': nilai}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> hapusPengaturan(String kunci) => _db.delete('pengaturan', where: 'kunci = ?', whereArgs: [kunci]);

  Future<void> simpanAkun(AkunTersimpan a) => _db.insert('akun', {
    'id': 1,
    'nama_pengguna': a.namaPengguna,
    'garam': a.garam,
    'hash_sandi': a.hashSandi,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> tandaiNotifDibaca(String id) =>
      _db.insert('notif_dibaca', {'id': id}, conflictAlgorithm: ConflictAlgorithm.ignore);

  /// Isi file database, untuk dicadangkan.
  Future<Uint8List> cadangan() => _factory.readDatabaseBytes(_db.path);

  Future<void> tutup() => _db.close();

  static Map<String, Object?> _barisKomoditas(Komoditas k, DateTime diubah) => {
    'nama': k.nama,
    'aktif': k.aktif ? 1 : 0,
    'satuan': k.satuan,
    'harga_acuan': k.hargaAcuan,
    'diubah': diubah.millisecondsSinceEpoch,
  };

  static DateTime? _tanggal(Object? ms) => ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int);
}
