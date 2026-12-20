import '../models/ringkasan.dart';
import 'format.dart';

/// Ringkasan Laporan dalam bahasa sehari-hari (3–4 kalimat), dihitung dari angka di [RingkasanPeriode].
/// Dipakai di bagian atas layar Laporan (M11) dan dokumen PDF/Excel. Hanya menyebut yang memang ada di data.
String kalimatRingkasan(RingkasanPeriode r) {
  final tidakAdaApaApa = r.diambilKg == 0 && r.uangDiterima == 0 && r.belumDibayar == 0;
  if (tidakAdaApaApa) {
    return 'Belum ada pengambilan atau pembayaran pada periode ini, dan tidak ada yang belum dibayar.';
  }

  final kalimat = <String>[
    r.diambilKg == 0
        ? 'Pada periode ini belum ada sayur yang diambil pengepul.'
        : 'Pada periode ini pengepul mengambil ${Format.kg(r.diambilKg)} sayur.',
    r.uangDiterima == 0 ? 'Belum ada uang yang masuk.' : 'Uang yang sudah diterima ${Format.rupiah(r.uangDiterima)}.',
    _belumDibayar(r),
  ];

  final sayur = r.perSayur.where((s) => s.diambilKg > 0).toList();
  if (sayur.length == 1) {
    kalimat.add('Sayur yang diambil: ${sayur.single.nama}.');
  } else if (sayur.length > 1) {
    kalimat.add('Sayur paling banyak diambil: ${r.terbanyakDiambil!.nama}.');
  }
  return kalimat.join(' ');
}

String _belumDibayar(RingkasanPeriode r) {
  if (r.belumDibayar == 0) return 'Semua pengepul sudah lunas.';
  final uang = Format.rupiah(r.belumDibayar);
  final nama = r.pengepulBelumLunas;
  if (nama.length == 1) {
    final siapa = nama.single == 'Tanpa nama' ? 'pengepul tanpa nama' : nama.single;
    return 'Masih ada $uang yang belum dibayar oleh $siapa.';
  }
  return 'Masih ada $uang yang belum dibayar oleh ${nama.length} pengepul.';
}
