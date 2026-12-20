import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../data/kalimat_laporan.dart';
import '../models/ringkasan.dart';
import '../router.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import '../widgets/app_icon.dart';
import '../widgets/chip_pilihan.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/nav_bawah.dart';
import '../widgets/tombol.dart';

/// M11 Laporan.
class LaporanScreen extends StatelessWidget {
  const LaporanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final (awal, akhir) = store.periodeLaporan;
    final r = store.ringkasan(awal, akhir);

    return KerangkaHalaman(
      header: HeaderRingkas(
        judul: 'Laporan',
        keterangan: 'Rekap penjualan usaha',
        kanan: TombolBulatHeader(
          ikon: Ikon.download,
          label: 'Cetak & unduh laporan',
          onTap: () => context.push(Rute.cetakLaporan),
        ),
      ),
      nav: true,
      navAktif: TabUtama.laporan,
      isi: Padding(
        padding: EdgeInsets.only(top: 138 + AppLayout.ekstraAtas(context), bottom: 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Periode
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ChipPilihan(
                    teks: 'Bulan ini',
                    aktif: store.pilihanPeriode == PilihanPeriode.bulanIni,
                    onTap: () => store.aturPeriode(PilihanPeriode.bulanIni),
                  ),
                  const SizedBox(width: 8),
                  ChipPilihan(
                    teks: 'Bulan lalu',
                    aktif: store.pilihanPeriode == PilihanPeriode.bulanLalu,
                    onTap: () => store.aturPeriode(PilihanPeriode.bulanLalu),
                  ),
                  const SizedBox(width: 8),
                  ChipPilihan(
                    teks: 'Pilih tanggal',
                    aktif: store.pilihanPeriode == PilihanPeriode.pilihTanggal,
                    onTap: () => context.push(Rute.pilihPeriode),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 17, 12),
              child: Row(
                children: [
                  const AppIcon(Ikon.calendar, size: 16, color: AppColors.teksKedua),
                  const SizedBox(width: 6),
                  Text(Format.rentang(awal, akhir), style: AppText.gaya(13, FontWeight.w600, AppColors.teksKedua)),
                ],
              ),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 17), child: _KartuKalimat(kalimatRingkasan(r))),
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 17), child: _KartuAngka(r)),
            if (r.perSayur.isNotEmpty) ...[
              const SizedBox(height: 12),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 17), child: _Rincian(r)),
            ],
            // Unduh & rekap
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 16, 17, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TombolUtama(
                    label: 'Unduh Laporan',
                    ikon: Ikon.download,
                    onTap: () => context.push(Rute.cetakLaporan),
                  ),
                  const SizedBox(height: 10),
                  TombolGaris(label: 'Rekap per Sayur', onTap: () => context.push(Rute.rekapSayur)),
                  const SizedBox(height: 16),
                  const _KartuPiutang(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pintu masuk ke Piutang Pengepul (M32): total yang belum dibayar dan jumlah pengepulnya.
class _KartuPiutang extends StatelessWidget {
  const _KartuPiutang();

  @override
  Widget build(BuildContext context) {
    final daftar = context.watch<AppStore>().piutangPengepul;
    final total = daftar.fold(0, (s, p) => s + p.totalSisa);
    final isi = daftar.isEmpty
        ? 'Semua pengepul sudah lunas'
        : '${Format.rupiah(total)} dari ${daftar.length} pengepul';
    return KotakKaca(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      onTap: () => context.push(Rute.piutang),
      label: 'Piutang Pengepul, $isi',
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.oranyeLatar, borderRadius: BorderRadius.circular(14)),
            child: const AppIcon(Ikon.wallet, size: 22, color: AppColors.oranyeIkon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Piutang Pengepul', style: AppText.gaya(16, FontWeight.w800, AppColors.teksUtama)),
                const SizedBox(height: 2),
                Text(isi, style: AppText.gaya(14, FontWeight.w500, AppColors.teksKedua)),
              ],
            ),
          ),
          const AppIcon(Ikon.chevronRight, size: 20, color: AppColors.teksKedua),
        ],
      ),
    );
  }
}

/// Ringkasan periode dalam beberapa kalimat bahasa sehari-hari ([kalimatRingkasan]).
class _KartuKalimat extends StatelessWidget {
  const _KartuKalimat(this.kalimat);

  final String kalimat;

  @override
  Widget build(BuildContext context) => KotakKaca(
    radius: 21,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ringkasan periode ini', style: AppText.gaya(15, FontWeight.w800, AppColors.teksUtama)),
        const SizedBox(height: 8),
        Text(kalimat, style: AppText.gaya(15, FontWeight.w500, AppColors.teksUtama, tinggi: 1.45)),
      ],
    ),
  );
}

/// Tiga angka utama: uang sudah diterima (periode ini), belum dibayar dan masih di stok (sampai hari ini).
class _KartuAngka extends StatelessWidget {
  const _KartuAngka(this.r);

  final RingkasanPeriode r;

  @override
  Widget build(BuildContext context) {
    return KotakKaca(
      radius: 21,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Uang sudah diterima', style: AppText.labelSaldo),
          const SizedBox(height: 4),
          Text(Format.rupiah(r.uangDiterima), style: AppText.angkaSaldo.copyWith(fontSize: 28)),
          const SizedBox(height: 14),
          Container(height: 1, color: const Color(0x140F1F19)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Angka(
                  label: 'Belum dibayar',
                  angka: Format.rupiah(r.belumDibayar),
                  warna: r.belumDibayar > 0 ? AppColors.oranyeAngka : AppColors.teksUtama,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Angka(label: 'Masih di stok', angka: Format.kg(r.stokKg), warna: AppColors.teksUtama),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({required this.label, required this.angka, required this.warna});

  final String label;
  final String angka;
  final Color warna;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppText.gaya(13, FontWeight.w500, AppColors.teksKedua)),
      const SizedBox(height: 3),
      Text(angka, style: AppText.gaya(18, FontWeight.w800, warna)),
    ],
  );
}

/// Rincian yang bisa dibuka: berapa yang diambil, harga rata-rata, hasil panen, dan batang per sayur.
class _Rincian extends StatefulWidget {
  const _Rincian(this.r);

  final RingkasanPeriode r;

  @override
  State<_Rincian> createState() => _RincianState();
}

class _RincianState extends State<_Rincian> {
  bool _terbuka = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final maks = r.perSayur.map((s) => s.nilai).fold(0, (a, b) => a > b ? a : b);
    final label = AppText.gaya(13, FontWeight.w500, AppColors.teksKedua);
    final nilai = AppText.gaya(14, FontWeight.w700, AppColors.teksUtama);

    Widget baris(String l, String n) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(child: Text(l, style: label)),
          Text(n, style: nilai),
        ],
      ),
    );

    return KotakKaca(
      radius: 21,
      padding: const EdgeInsets.all(16),
      onTap: () => setState(() => _terbuka = !_terbuka),
      label: _terbuka ? 'Tutup rincian per sayur' : 'Buka rincian per sayur',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Rincian per sayur', style: AppText.gaya(15, FontWeight.w800, AppColors.teksUtama))),
              AnimatedRotation(
                turns: _terbuka ? 0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: const AppIcon(Ikon.chevronRight, size: 20, color: AppColors.teksKedua),
              ),
            ],
          ),
          if (_terbuka) ...[
            const SizedBox(height: 4),
            baris('Diambil pengepul', Format.kg(r.diambilKg)),
            baris('Nilai pengambilan', Format.rupiah(r.nilaiDiambil)),
            baris('Harga rata-rata', r.diambilKg == 0 ? '-' : '${Format.rupiah(r.rataRataPerKg)} per kg'),
            baris('Hasil panen', Format.kg(r.panenKg)),
            for (final s in r.perSayur.where((s) => s.diambilKg > 0)) ...[
              const SizedBox(height: 14),
              _BarisBatang(sayur: s, bagian: maks == 0 ? 0 : s.nilai / maks),
            ],
          ],
        ],
      ),
    );
  }
}

class _BarisBatang extends StatelessWidget {
  const _BarisBatang({required this.sayur, required this.bagian});

  final RingkasanSayur sayur;

  /// Panjang batang dibanding sayur dengan nilai pengambilan terbesar (0..1).
  final double bagian;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(sayur.nama, style: AppText.gaya(13, FontWeight.w700, AppColors.teksUtama))),
            Text(
              '${Format.kg(sayur.diambilKg)} · ${Format.rupiahRingkas(sayur.nilai)}',
              style: AppText.gaya(13, FontWeight.w700, AppColors.teksUtama),
            ),
          ],
        ),
        const SizedBox(height: 6),
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: bagian.clamp(0.04, 1),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: const SizedBox(height: 10, child: ColoredBox(color: AppColors.hijau)),
          ),
        ),
      ],
    );
  }
}
