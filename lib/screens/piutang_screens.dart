import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../data/piutang.dart';
import '../router.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text.dart';
import '../widgets/app_icon.dart';
import '../widgets/badge_status.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/isi_formulir.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/layar_tambahan.dart';

/// M32 Piutang Pengepul: siapa saja yang belum membayar sayur, dan berapa sisanya.
class PiutangScreen extends StatelessWidget {
  const PiutangScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final daftar = context.watch<AppStore>().piutangPengepul;
    final totalSisa = daftar.fold(0, (s, p) => s + p.totalSisa);
    final jumlahCatatan = daftar.fold(0, (s, p) => s + p.jumlahCatatan);

    return KerangkaHalaman(
      header: const HeaderRingkas(
        judul: 'Piutang Pengepul',
        keterangan: 'Uang sayur yang belum dibayar',
        kiri: TombolKembali(),
      ),
      isi: IsiFormulir(
        jarak: 12,
        bawah: 40,
        children: daftar.isEmpty
            ? const [
                _KartuLunas(judul: 'Semua pengepul sudah lunas', isi: 'Tidak ada uang sayur yang menunggu dibayar.'),
              ]
            : [
                _KartuTotal(
                  label: 'Total belum dibayar',
                  jumlah: totalSisa,
                  keterangan: '${daftar.length} pengepul · $jumlahCatatan catatan belum lunas',
                ),
                const JudulKecil(label: 'PER PENGEPUL', judul: 'Yang belum membayar'),
                for (final p in daftar) _KartuPengepul(p),
              ],
      ),
    );
  }
}

/// Rincian utang satu pengepul: catatan yang belum lunas. Mengetuk catatan membuka Catat Pembayaran (M10).
class PiutangPengepulScreen extends StatelessWidget {
  const PiutangPengepulScreen({super.key, required this.kunci});

  /// `PiutangPengepul.kunci`; kosong untuk "Tanpa nama".
  final String kunci;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AppStore>().piutangDari(kunci);
    final nama = p?.nama ?? (kunci.isEmpty ? Piutang.tanpaNama : 'Pengepul');

    return KerangkaHalaman(
      header: HeaderRingkas(
        judul: nama,
        keterangan: p == null ? 'Sudah lunas semua' : '${p.jumlahCatatan} catatan belum lunas',
        kiri: const TombolKembali(),
      ),
      isi: IsiFormulir(
        jarak: 12,
        bawah: 40,
        children: p == null
            ? const [_KartuLunas(judul: 'Sudah lunas semua', isi: 'Tidak ada lagi catatan yang belum dibayar.')]
            : [
                _KartuTotal(
                  label: 'Sisa yang belum dibayar',
                  jumlah: p.totalSisa,
                  keterangan: 'Sejak ${Format.tanggalSingkat(p.sejak)}',
                ),
                const JudulKecil(label: 'CATATAN BELUM LUNAS', judul: 'Ketuk untuk catat pembayaran'),
                for (final t in p.catatan) _KartuCatatan(t),
              ],
      ),
    );
  }
}

/// Kartu angka utama: label, jumlah rupiah besar, dan satu baris keterangan.
class _KartuTotal extends StatelessWidget {
  const _KartuTotal({required this.label, required this.jumlah, required this.keterangan});

  final String label;
  final int jumlah;
  final String keterangan;

  @override
  Widget build(BuildContext context) {
    return KotakKaca(
      radius: 21,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.labelSaldo),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Format.rupiah(jumlah),
              style: AppText.angkaSaldo.copyWith(fontSize: 28, color: AppColors.oranyeAngka),
            ),
          ),
          const SizedBox(height: 4),
          Text(keterangan, style: AppText.gaya(14, FontWeight.w600, AppColors.teksKedua)),
        ],
      ),
    );
  }
}

/// Keadaan kosong yang ramah: semuanya sudah dibayar.
class _KartuLunas extends StatelessWidget {
  const _KartuLunas({required this.judul, required this.isi});

  final String judul;
  final String isi;

  @override
  Widget build(BuildContext context) {
    return KotakKaca(
      radius: 21,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.hijau.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: const AppIcon(Ikon.checkCircle, size: 34, color: AppColors.hijau),
          ),
          const SizedBox(height: 16),
          Text(judul, textAlign: TextAlign.center, style: AppText.gaya(18, FontWeight.w800, AppColors.teksUtama)),
          const SizedBox(height: 6),
          Text(
            isi,
            textAlign: TextAlign.center,
            style: AppText.gaya(14, FontWeight.w500, AppColors.teksKedua, tinggi: 1.4),
          ),
        ],
      ),
    );
  }
}

class _KartuPengepul extends StatelessWidget {
  const _KartuPengepul(this.p);

  final PiutangPengepul p;

  @override
  Widget build(BuildContext context) {
    final sisa = Format.rupiah(p.totalSisa);
    final sejak = Format.tanggalSingkat(p.sejak);
    return KotakKaca(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 14, 10, 14),
      bayangan: AppShadows.ringan,
      onTap: () => context.push(Rute.piutangPengepul(p.kunci)),
      label: '${p.nama}, sisa $sisa, ${p.jumlahCatatan} catatan belum lunas, sejak $sejak',
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.oranyeLatar, borderRadius: BorderRadius.circular(14)),
            child: const AppIcon(Ikon.user, size: 22, color: AppColors.oranyeIkon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nama,
                  style: AppText.gaya(16, FontWeight.w800, AppColors.teksUtama),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${p.jumlahCatatan} catatan belum lunas',
                  style: AppText.gaya(14, FontWeight.w600, AppColors.teksKedua),
                ),
                Text('sejak $sejak', style: AppText.gaya(14, FontWeight.w500, AppColors.teksKedua)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(sisa, style: AppText.gaya(16, FontWeight.w800, AppColors.oranyeAngka)),
          const SizedBox(width: 2),
          const AppIcon(Ikon.chevronRight, size: 20, color: AppColors.teksKedua),
        ],
      ),
    );
  }
}

class _KartuCatatan extends StatelessWidget {
  const _KartuCatatan(this.t);

  final Tagihan t;

  @override
  Widget build(BuildContext context) {
    final nilai = AppText.gaya(15, FontWeight.w700, AppColors.teksUtama);
    final label = AppText.gaya(14, FontWeight.w500, AppColors.teksKedua);
    Widget baris(String teks, String angka, {TextStyle? gayaAngka, TextStyle? gayaLabel}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(child: Text(teks, style: gayaLabel ?? label)),
          Text(angka, style: gayaAngka ?? nilai),
        ],
      ),
    );

    return KotakKaca(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      bayangan: AppShadows.ringan,
      onTap: () => context.push(Rute.catatPembayaran(t.ambil.id)),
      label:
          '${t.komoditas} ${Format.kg(t.ambil.beratKg)}, diambil ${Format.tanggalSingkat(t.ambil.tanggal)}, sisa ${Format.rupiah(t.ambil.sisa)}, '
          '${t.ambil.status.label}. Ketuk untuk catat pembayaran',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.komoditas, style: AppText.gaya(17, FontWeight.w800, AppColors.teksUtama)),
                    const SizedBox(height: 2),
                    Text(
                      '${Format.kg(t.ambil.beratKg)} · diambil ${Format.tanggalSingkat(t.ambil.tanggal)}',
                      style: label,
                    ),
                  ],
                ),
              ),
              const AppIcon(Ikon.chevronRight, size: 20, color: AppColors.teksKedua),
            ],
          ),
          const SizedBox(height: 8),
          BadgeStatus(status: t.ambil.status),
          const SizedBox(height: 8),
          const GarisTipis(),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              children: [
                baris('Tagihan', Format.rupiah(t.ambil.total)),
                baris('Sudah dibayar', Format.rupiah(t.ambil.totalDibayar)),
                baris(
                  'Sisa',
                  Format.rupiah(t.ambil.sisa),
                  gayaLabel: AppText.gaya(15, FontWeight.w700, AppColors.teksUtama),
                  gayaAngka: AppText.gaya(17, FontWeight.w800, AppColors.oranyeAngka),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
