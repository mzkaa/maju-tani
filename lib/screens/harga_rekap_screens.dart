import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../models/ringkasan.dart';
import '../router.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_icon.dart';
import '../widgets/bilah_tombol.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/isi_formulir.dart';
import '../widgets/kartu_harga.dart';
import '../widgets/kartu_prakiraan.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/layar_tambahan.dart';
import '../widgets/tombol.dart';

// ---------------------------------------------------------------------------
// M19 Riwayat Harga

class RiwayatHargaScreen extends StatefulWidget {
  const RiwayatHargaScreen({super.key});

  @override
  State<RiwayatHargaScreen> createState() => _RiwayatHargaScreenState();
}

class _RiwayatHargaScreenState extends State<RiwayatHargaScreen> {
  String? _dipilih;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final pilihan = store.sayurDenganRiwayatHarga;
    final sayur = pilihan.contains(_dipilih) ? _dipilih : pilihan.firstOrNull;
    if (sayur == null) {
      return KerangkaHalaman(
        header: const HeaderRingkas(
          judul: 'Riwayat Harga Jual',
          keterangan: 'Harga per kg dari pengepul',
          kiri: TombolKembali(),
        ),
        isi: IsiFormulir(
          tepi: 14,
          jarak: 11,
          bawah: 43.0 + 145 - 17,
          children: [
            KotakKaca(
              radius: 19,
              padding: const EdgeInsets.all(14),
              child: Text('Belum ada catatan harga penjualan valid.', style: AppText.barisKeterangan),
            ),
          ],
        ),
      );
    }
    final riwayat = store.riwayatHarga(sayur);
    final terbaru = riwayat.reversed.take(4).toList();
    final prakiraan = store.prakiraanHarga(sayur);
    final bulanDepan = store.bulanPrakiraan(sayur);
    final dataModel = store.dataPrakiraanHarga(sayur);
    final panen = store.prakiraanPanen(sayur);

    return KerangkaHalaman(
      header: const HeaderRingkas(
        judul: 'Riwayat Harga Jual',
        keterangan: 'Harga per kg dari pengepul',
        kiri: TombolKembali(),
      ),
      isi: IsiFormulir(
        tepi: 14,
        jarak: 11,
        bawah: 43.0 + 145 - 17,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in pilihan)
                ChipGradien(teks: s, aktif: s == sayur, onTap: () => setState(() => _dipilih = s)),
            ],
          ),
          KartuHarga(
            titik: store.hargaPerPengambilan(sayur),
            riwayat: prakiraan == null ? riwayat : dataModel,
            prakiraan: prakiraan?.nilai,
            bulanPrakiraan: bulanDepan,
            sementara: prakiraan == null && riwayat.last.bulan == store.targetPrakiraan,
          ),
          if (riwayat.last.bulan == store.targetPrakiraan)
            Text('Harga bulan ini sementara, tidak masuk model.', style: AppText.sedang13Samar),
          JudulKecil(label: 'CATATAN HARGA', judul: '$sayur per bulan'),
          KotakKaca(
            radius: 19,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, h) in terbaru.indexed) ...[
                  if (i > 0) ...[const SizedBox(height: 12), const GarisTipis(), const SizedBox(height: 12)],
                  BarisNilai(
                    label: '${Format.bulanTahun(h.bulan)}${h.bulan == store.targetPrakiraan ? ' (sementara)' : ''}',
                    nilai: '${Format.rupiah(h.hargaPerKg)}/kg',
                    gayaLabel: AppText.gaya(14, FontWeight.w600, AppColors.teksUtama),
                    gayaNilai: AppText.gaya(14, FontWeight.w800, i == 0 ? AppColors.hijauTua : AppColors.teksKeduaAlt),
                  ),
                ],
              ],
            ),
          ),
          KartuKelayakanPrakiraan(
            jumlah: store.jumlahBulanPrakiraan(sayur),
            tidakValid: store.jumlahPenjualanTidakValid(sayur),
          ),
          if (prakiraan != null && bulanDepan != null) ...[
            JudulKecil(label: 'PRAKIRAAN', judul: '$sayur ${Format.bulanTahun(bulanDepan)}'),
            KartuPrakiraan(hasil: prakiraan, hargaTerakhir: dataModel.last.hargaPerKg, panen: panen),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// M20 Rekap per Sayur

class RekapSayurScreen extends StatelessWidget {
  const RekapSayurScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final (awal, akhir) = store.periodeLaporan;
    final r = store.ringkasan(awal, akhir);
    // Urutan kartu mengikuti daftar komoditas (seperti di Figma).
    final urutan = {for (final (i, k) in store.komoditas.indexed) k.nama: i};
    final sayur = r.perSayur.toList()..sort((a, b) => (urutan[a.nama] ?? 99).compareTo(urutan[b.nama] ?? 99));

    RingkasanSayur? terbesar(Iterable<RingkasanSayur> daftar, int Function(RingkasanSayur s) nilai) =>
        daftar.isEmpty ? null : daftar.reduce((a, b) => nilai(b) > nilai(a) ? b : a);
    final diambil = sayur.where((s) => s.diambilKg > 0);
    final terbanyak = terbesar(diambil, (s) => s.diambilKg);
    final hargaTertinggi = terbesar(diambil, (s) => s.rataRataPerKg);
    final belumTerbanyak = r.belumTerbanyak;

    return KerangkaHalaman(
      header: HeaderRingkas(
        judul: 'Rekap per Sayur',
        keterangan: Format.rentang(awal, akhir),
        kiri: const TombolKembali(),
      ),
      bilahBawah: BilahTombol(
        tombol: [
          // Di prototype tombol ini belum punya tujuan; diarahkan ke Cetak & Unduh.
          TombolUtama(label: 'Unduh Tabel (Excel)', ikon: Ikon.download, onTap: () => context.push(Rute.cetakLaporan)),
        ],
      ),
      isi: IsiFormulir(
        tepi: 14,
        jarak: 11,
        bawah: 158.0 + 145 - 17,
        children: [
          const JudulKecil(label: 'HAL PENTING', judul: 'Periode ini'),
          KartuDaftar(
            baris: [
              BarisIkon(
                ikon: Ikon.leaf,
                warna: AppColors.hijauTua,
                judul: 'Paling banyak diambil',
                keterangan: terbanyak == null
                    ? 'Belum ada yang diambil'
                    : '${terbanyak.nama} · ${Format.kg(terbanyak.diambilKg)} '
                          '(${(terbanyak.diambilKg / r.diambilKg * 100).round()}%)',
                panah: false,
              ),
              BarisIkon(
                ikon: Ikon.trendingUp,
                warna: AppColors.biruIkonTambahan,
                judul: 'Harga rata-rata tertinggi',
                keterangan: hargaTertinggi == null
                    ? 'Belum ada yang diambil'
                    : '${hargaTertinggi.nama} · ${Format.rupiah(hargaTertinggi.rataRataPerKg)}/kg',
                panah: false,
              ),
              BarisIkon(
                ikon: Ikon.hourglass,
                warna: AppColors.oranyeAngka,
                judul: 'Paling banyak belum dibayar',
                keterangan: belumTerbanyak == null
                    ? 'Semua sudah dibayar'
                    : '${belumTerbanyak.nama} · ${Format.rupiah(belumTerbanyak.rupiah)}',
                panah: false,
              ),
            ],
          ),
          const JudulKecil(label: 'PER SAYUR', judul: 'Rincian'),
          Text('Belum dibayar dan stok: keadaan sampai hari ini.', style: AppText.sedang13Samar),
          for (final s in sayur) _KartuRekap(s),
        ],
      ),
    );
  }
}

class _KartuRekap extends StatelessWidget {
  const _KartuRekap(this.s);

  final RingkasanSayur s;

  @override
  Widget build(BuildContext context) {
    final label = AppText.gaya(13, FontWeight.w500, const Color(0xA60F1F19)); // 65%
    final nilai = AppText.gaya(14, FontWeight.w700, AppColors.teksUtama);
    final baris = [
      ('Panen', Format.kg(s.panenKg), nilai),
      ('Diambil pengepul', Format.kg(s.diambilKg), nilai),
      ('Nilai pengambilan', Format.rupiah(s.nilai), nilai.copyWith(color: AppColors.hijauTua)),
      ('Harga rata-rata', s.diambilKg == 0 ? '-' : '${Format.rupiah(s.rataRataPerKg)}/kg', nilai),
      (
        'Belum dibayar',
        Format.rupiah(s.belumDibayar),
        nilai.copyWith(color: s.belumDibayar > 0 ? AppColors.oranyeAngka : AppColors.teksKeduaAlt),
      ),
      ('Masih di stok', Format.kg(s.stokKg), nilai),
    ];

    return KotakKaca(
      radius: 19,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.nama, style: AppText.gaya(16, FontWeight.w800, AppColors.teksUtama)),
          const SizedBox(height: 10),
          for (final (i, (l, n, g)) in baris.indexed) ...[
            if (i > 0) const GarisTipis(),
            SizedBox(
              height: 34,
              child: Center(
                child: BarisNilai(label: l, nilai: n, gayaLabel: label, gayaNilai: g),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
