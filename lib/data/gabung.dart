import '../models/transaksi.dart';

/// Menggabungkan satu catatan panen yang berubah di HP ini ([lokal]) dan di server ([server]) sejak terakhir
/// tersinkron ([dasar], null bila belum pernah). Catatan tidak saling menimpa:
///
/// - **Pengambilan dan pembayaran**: gabungan menurut id dari kedua sisi (aplikasi tidak punya hapus catatan,
///   jadi yang ada di satu sisi berarti baru ditambahkan).
/// - **Field satu per satu** (sayur, tanggal panen, berat panen; pada pengambilan: pengepul, tanggal, berat, harga):
///   bila hanya satu sisi yang berubah dari [dasar], dipakai sisi itu. Bila kedua sisi mengubah field yang sama
///   menjadi isi berbeda, atau tidak ada [dasar], dipakai sisi yang barisnya lebih baru ([lokalDiubah] dan
///   [serverDiubah]; sama-sama → server).
/// - Isi yang melebihi wajar (pembayaran di atas tagihan, pengambilan di atas panen) tidak dibuang; lihat
///   [Pengambilan.kelebihanBayar] dan [Transaksi.kelebihanAmbilKg].
///
/// Hasilnya diurutkan tetap (tanggal, lalu id), jadi menggabungkan dua kali memberi hasil yang sama.
Transaksi gabungkanTransaksi({
  required Transaksi lokal,
  required Transaksi server,
  Transaksi? dasar,
  required DateTime lokalDiubah,
  required DateTime serverDiubah,
}) {
  final lokalMenang = lokalDiubah.isAfter(serverDiubah);
  T pilih<T>(T l, T s, T? b, {required bool adaDasar}) {
    if (_sama(l, s)) return l;
    if (adaDasar) {
      if (_sama(l, b)) return s; // hanya server yang berubah
      if (_sama(s, b)) return l; // hanya HP ini yang berubah
    }
    return lokalMenang ? l : s;
  }

  final adaDasar = dasar != null;
  final ambilL = {for (final a in lokal.pengambilan) a.id: a};
  final ambilS = {for (final a in server.pengambilan) a.id: a};
  final ambilD = {for (final a in dasar?.pengambilan ?? const <Pengambilan>[]) a.id: a};

  final pengambilan = [
    for (final id in {...ambilS.keys, ...ambilL.keys})
      _gabungPengambilan(ambilL[id], ambilS[id], ambilD[id], lokalMenang: lokalMenang),
  ]..sort(_urutanPengambilan);

  return Transaksi(
    id: lokal.id,
    nomor: pilih(lokal.nomor, server.nomor, dasar?.nomor, adaDasar: adaDasar),
    komoditas: pilih(lokal.komoditas, server.komoditas, dasar?.komoditas, adaDasar: adaDasar),
    tanggalPanen: pilih(lokal.tanggalPanen, server.tanggalPanen, dasar?.tanggalPanen, adaDasar: adaDasar),
    beratPanenKg: pilih(lokal.beratPanenKg, server.beratPanenKg, dasar?.beratPanenKg, adaDasar: adaDasar),
    pengambilan: pengambilan,
  );
}

Pengambilan _gabungPengambilan(Pengambilan? l, Pengambilan? s, Pengambilan? b, {required bool lokalMenang}) {
  if (l == null) return _urutkanPembayaran(s!);
  if (s == null) return _urutkanPembayaran(l);
  T pilih<T>(T pl, T ps, T? pb) {
    if (_sama(pl, ps)) return pl;
    if (b != null) {
      if (_sama(pl, pb)) return ps;
      if (_sama(ps, pb)) return pl;
    }
    return lokalMenang ? pl : ps;
  }

  final bayar = <String, Pembayaran>{
    for (final p in s.pembayaran) p.id: p,
    // Id sama berarti pembayaran yang sama; isinya tidak bisa diubah di aplikasi, jadi sisi mana pun cukup.
    for (final p in l.pembayaran)
      if (!s.pembayaran.any((x) => x.id == p.id)) p.id: p,
  };
  return Pengambilan(
    id: l.id,
    pengepul: pilih(l.pengepul, s.pengepul, b?.pengepul),
    tanggal: pilih(l.tanggal, s.tanggal, b?.tanggal),
    beratKg: pilih(l.beratKg, s.beratKg, b?.beratKg),
    hargaPerKg: pilih(l.hargaPerKg, s.hargaPerKg, b?.hargaPerKg),
    pembayaran: bayar.values.toList()..sort(_urutanPembayaran),
  );
}

Pengambilan _urutkanPembayaran(Pengambilan a) => a.copyWith(pembayaran: [...a.pembayaran]..sort(_urutanPembayaran));

int _urutanPengambilan(Pengambilan a, Pengambilan b) {
  final t = a.tanggal.compareTo(b.tanggal);
  return t != 0 ? t : a.id.compareTo(b.id);
}

int _urutanPembayaran(Pembayaran a, Pembayaran b) {
  final t = a.tanggal.compareTo(b.tanggal);
  return t != 0 ? t : a.id.compareTo(b.id);
}

/// True bila isi kedua catatan sama (urutan pengambilan dan pembayaran tidak dihitung).
bool samaIsi(Transaksi a, Transaksi b) {
  if (a.id != b.id ||
      a.nomor != b.nomor ||
      a.komoditas != b.komoditas ||
      !a.tanggalPanen.isAtSameMomentAs(b.tanggalPanen) ||
      a.beratPanenKg != b.beratPanenKg ||
      a.pengambilan.length != b.pengambilan.length) {
    return false;
  }
  for (final x in a.pengambilan) {
    final y = b.cariPengambilan(x.id);
    if (y == null ||
        x.pengepul != y.pengepul ||
        !x.tanggal.isAtSameMomentAs(y.tanggal) ||
        x.beratKg != y.beratKg ||
        x.hargaPerKg != y.hargaPerKg ||
        x.pembayaran.length != y.pembayaran.length) {
      return false;
    }
    for (final p in x.pembayaran) {
      final q = y.pembayaran.where((z) => z.id == p.id).firstOrNull;
      if (q == null || p.jumlah != q.jumlah || !p.tanggal.isAtSameMomentAs(q.tanggal)) return false;
    }
  }
  return true;
}

/// Sama dengan `==`, kecuali waktu: dua waktu dianggap sama bila saat kejadiannya sama (lokal vs UTC).
bool _sama(Object? a, Object? b) => a is DateTime && b is DateTime ? a.isAtSameMomentAs(b) : a == b;
