import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../models/transaksi.dart';
import '../router.dart';
import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_text.dart';
import '../widgets/app_icon.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/isi_formulir.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/layar_tambahan.dart';

/// M33 Stok: hasil panen yang belum diambil pengepul. Mengetuk panen membuka Catat Pengambilan (M09).
class StokScreen extends StatelessWidget {
  const StokScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final panen = store.panenBerstok;
    final perSayur = store.stokPerSayur;

    return KerangkaHalaman(
      header: const HeaderRingkas(
        judul: 'Stok Sayur',
        keterangan: 'Hasil panen yang belum diambil pengepul',
        kiri: TombolKembali(),
      ),
      isi: IsiFormulir(
        jarak: 12,
        bawah: 40,
        children: panen.isEmpty
            ? [const _StokKosong(), const _TombolCatatPanen()]
            : [
                _KartuStok(
                  totalKg: store.stokTotalKg,
                  keterangan: perSayur.map((s) => '${s.nama} ${Format.kg(s.kg)}').join(' · '),
                ),
                const JudulKecil(label: 'PER PANEN', judul: 'Ketuk untuk catat pengambilan'),
                for (final t in panen) _KartuPanen(t),
                const _TombolCatatPanen(),
              ],
      ),
    );
  }
}

/// Kartu angka utama: total sisa stok dan rinciannya per sayur.
class _KartuStok extends StatelessWidget {
  const _KartuStok({required this.totalKg, required this.keterangan});

  final int totalKg;
  final String keterangan;

  @override
  Widget build(BuildContext context) {
    return KotakKaca(
      radius: 21,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sisa stok sekarang', style: AppText.labelSaldo),
          const SizedBox(height: 4),
          Text(Format.kg(totalKg), style: AppText.angkaSaldo.copyWith(fontSize: 32, color: AppColors.hijauTuaAlt)),
          const SizedBox(height: 4),
          Text(keterangan, style: AppText.gaya(14, FontWeight.w600, AppColors.teksKedua)),
        ],
      ),
    );
  }
}

class _KartuPanen extends StatelessWidget {
  const _KartuPanen(this.t);

  final Transaksi t;

  @override
  Widget build(BuildContext context) {
    final diambil = t.beratPanenKg - t.stokKg;
    return KotakKaca(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 14, 10, 14),
      bayangan: AppShadows.ringan,
      onTap: () => context.push(Rute.catatPengambilan(t.id)),
      label:
          '${t.komoditas}, panen ${Format.tanggalSingkat(t.tanggalPanen)}, sisa ${Format.kg(t.stokKg)}. '
          'Ketuk untuk catat pengambilan',
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.pilihanIkonLatar, borderRadius: BorderRadius.circular(14)),
            child: const AppIcon(Ikon.leaf, size: 22, color: AppColors.hijauTuaAlt),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.komoditas, style: AppText.gaya(16, FontWeight.w800, AppColors.teksUtama)),
                const SizedBox(height: 3),
                Text(
                  'Panen ${Format.tanggalSingkat(t.tanggalPanen)} · ${Format.kg(t.beratPanenKg)}',
                  style: AppText.gaya(14, FontWeight.w600, AppColors.teksKedua),
                ),
                if (diambil > 0)
                  Text(
                    'Sudah diambil ${Format.kg(diambil)}',
                    style: AppText.gaya(14, FontWeight.w500, AppColors.teksKedua),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Format.kg(t.stokKg), style: AppText.gaya(17, FontWeight.w800, AppColors.hijauTuaAlt)),
              Text('sisa', style: AppText.gaya(12, FontWeight.w600, AppColors.teksKedua)),
            ],
          ),
          const SizedBox(width: 2),
          const AppIcon(Ikon.chevronRight, size: 20, color: AppColors.teksKedua),
        ],
      ),
    );
  }
}

class _StokKosong extends StatelessWidget {
  const _StokKosong();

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
            child: const AppIcon(Ikon.leaf, size: 34, color: AppColors.hijau),
          ),
          const SizedBox(height: 16),
          Text(
            'Stok kosong',
            textAlign: TextAlign.center,
            style: AppText.gaya(18, FontWeight.w800, AppColors.teksUtama),
          ),
          const SizedBox(height: 6),
          Text(
            'Semua hasil panen sudah diambil pengepul. Catat panen baru agar masuk ke stok.',
            textAlign: TextAlign.center,
            style: AppText.gaya(14, FontWeight.w500, AppColors.teksKedua, tinggi: 1.4),
          ),
        ],
      ),
    );
  }
}

class _TombolCatatPanen extends StatelessWidget {
  const _TombolCatatPanen();

  @override
  Widget build(BuildContext context) {
    return KotakKaca(
      radius: 18,
      height: 56,
      onTap: () => context.push(Rute.catatPanen),
      label: 'Catat panen baru',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AppIcon(Ikon.plus, size: 22, color: AppColors.hijauTuaAlt),
          const SizedBox(width: 8),
          Text('Catat panen baru', style: AppText.gaya(16, FontWeight.w800, AppColors.hijauTuaAlt)),
        ],
      ),
    );
  }
}
