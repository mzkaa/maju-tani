/// Status sebuah catatan panen, dihitung dari data penjualan & pembayaran.
enum StatusTransaksi { menungguPenjualan, menungguPembayaran, dibayarSebagian, lunas }

/// Satu pembayaran dari pembeli.
class Pembayaran {
  const Pembayaran({required this.tanggal, required this.jumlah});

  final DateTime tanggal;
  final int jumlah; // rupiah
}

/// Satu kali pengepul mengambil sebagian hasil panen, beserta pembayarannya.
class Pengambilan {
  const Pengambilan({
    required this.id,
    this.pengepul,
    required this.tanggal,
    required this.beratKg,
    required this.hargaPerKg,
    this.pembayaran = const [],
  });

  final String id;

  /// Nama pengepul; boleh kosong.
  final String? pengepul;
  final DateTime tanggal;
  final int beratKg;
  final int hargaPerKg;
  final List<Pembayaran> pembayaran;

  /// Tagihan pengambilan ini (berat × harga).
  int get total => beratKg * hargaPerKg;
  int get totalDibayar => pembayaran.fold(0, (s, p) => s + p.jumlah);
  int get sisa => total - totalDibayar;

  /// Status pembayaran pengambilan ini (tidak pernah [StatusTransaksi.menungguPenjualan]).
  StatusTransaksi get status {
    if (totalDibayar == 0) return StatusTransaksi.menungguPembayaran;
    if (sisa > 0) return StatusTransaksi.dibayarSebagian;
    return StatusTransaksi.lunas;
  }

  Pengambilan copyWith({
    String? Function()? pengepul,
    DateTime? tanggal,
    int? beratKg,
    int? hargaPerKg,
    List<Pembayaran>? pembayaran,
  }) => Pengambilan(
    id: id,
    pengepul: pengepul == null ? this.pengepul : pengepul(),
    tanggal: tanggal ?? this.tanggal,
    beratKg: beratKg ?? this.beratKg,
    hargaPerKg: hargaPerKg ?? this.hargaPerKg,
    pembayaran: pembayaran ?? this.pembayaran,
  );
}

/// Satu catatan panen: masuk ke stok, lalu diambil pengepul sebagian demi sebagian ([pengambilan]).
/// Pengepul dan harga baru ada saat ada yang mengambil; sebelum itu panen hanya stok.
class Transaksi {
  const Transaksi({
    required this.id,
    required this.nomor,
    required this.komoditas,
    required this.tanggalPanen,
    required this.beratPanenKg,
    this.pengambilan = const [],
  });

  /// Panen yang diambil satu pengepul sekaligus (bentuk lama, dipakai data contoh dan test).
  /// Id pengambilannya "p" + id panen, sama dengan hasil migrasi database lama.
  factory Transaksi.terjual({
    required String id,
    required String nomor,
    required String komoditas,
    required DateTime tanggalPanen,
    required int beratPanenKg,
    required DateTime tanggalJual,
    required int beratTerjualKg,
    required int hargaPerKg,
    String? pembeli,
    List<Pembayaran> pembayaran = const [],
  }) => Transaksi(
    id: id,
    nomor: nomor,
    komoditas: komoditas,
    tanggalPanen: tanggalPanen,
    beratPanenKg: beratPanenKg,
    pengambilan: [
      Pengambilan(
        id: 'p$id',
        pengepul: pembeli,
        tanggal: tanggalJual,
        beratKg: beratTerjualKg,
        hargaPerKg: hargaPerKg,
        pembayaran: pembayaran,
      ),
    ],
  );

  final String id;

  /// Nomor catatan, mis. "PJ-011".
  final String nomor;
  final String komoditas;

  /// Tanggal & jam panen dicatat.
  final DateTime tanggalPanen;
  final int beratPanenKg;

  /// Pengambilan oleh pengepul, urut ditambahkan.
  final List<Pengambilan> pengambilan;

  Transaksi copyWith({String? komoditas, DateTime? tanggalPanen, int? beratPanenKg, List<Pengambilan>? pengambilan}) =>
      Transaksi(
        id: id,
        nomor: nomor,
        komoditas: komoditas ?? this.komoditas,
        tanggalPanen: tanggalPanen ?? this.tanggalPanen,
        beratPanenKg: beratPanenKg ?? this.beratPanenKg,
        pengambilan: pengambilan ?? this.pengambilan,
      );

  /// Sudah ada yang mengambil (minimal satu pengambilan).
  bool get sudahDijual => pengambilan.isNotEmpty;

  /// Berat yang sudah diambil pengepul; null bila belum ada pengambilan.
  int? get beratTerjualKg => sudahDijual ? pengambilan.fold<int>(0, (s, p) => s + p.beratKg) : null;

  /// Sisa stok di tangan sendiri.
  int get stokKg => beratPanenKg - (beratTerjualKg ?? 0);

  /// Tanggal pengambilan terakhir.
  DateTime? get tanggalJual =>
      sudahDijual ? pengambilan.map((p) => p.tanggal).reduce((a, b) => a.isAfter(b) ? a : b) : null;

  /// Harga rata-rata per kg (dibobot berat) bila diambil lebih dari sekali.
  int? get hargaPerKg => sudahDijual && beratTerjualKg! > 0 ? (totalPenjualan / beratTerjualKg!).round() : null;

  /// Nama pengepul yang mengambil, dipisah koma; null bila tidak ada yang dicatat namanya.
  String? get pembeli {
    final nama = <String>[
      for (final p in pengambilan)
        if ((p.pengepul ?? '').trim().isNotEmpty && !_ada(p.pengepul!.trim())) p.pengepul!.trim(),
    ];
    return nama.isEmpty ? null : nama.join(', ');
  }

  bool _ada(String nama) => pengambilan
      .takeWhile((x) => x.pengepul?.trim() != nama)
      .any((x) => x.pengepul?.trim().toLowerCase() == nama.toLowerCase());

  /// Semua pembayaran dari semua pengambilan, urut tanggal.
  List<Pembayaran> get pembayaran =>
      [for (final p in pengambilan) ...p.pembayaran]..sort((a, b) => a.tanggal.compareTo(b.tanggal));

  int get totalPenjualan => pengambilan.fold(0, (s, p) => s + p.total);

  int get totalDibayar => pengambilan.fold(0, (s, p) => s + p.totalDibayar);

  int get sisaTagihan => totalPenjualan - totalDibayar;

  StatusTransaksi get status {
    if (!sudahDijual) return StatusTransaksi.menungguPenjualan;
    if (totalDibayar == 0) return StatusTransaksi.menungguPembayaran;
    if (sisaTagihan > 0) return StatusTransaksi.dibayarSebagian;
    return StatusTransaksi.lunas;
  }

  Pengambilan? cariPengambilan(String id) => pengambilan.where((p) => p.id == id).firstOrNull;
}
