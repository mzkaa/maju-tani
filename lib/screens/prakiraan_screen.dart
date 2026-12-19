import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/isi_formulir.dart';
import '../widgets/kartu_harga.dart';
import '../widgets/kartu_prakiraan.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/layar_tambahan.dart';

// ---------------------------------------------------------------------------
// M31 Prakiraan Harga

/// Prakiraan harga jual per kg bulan depan. Tab "Semua" merangkum semua sayur; tab sayur menampilkan rinciannya.
class PrakiraanScreen extends StatefulWidget {
  const PrakiraanScreen({super.key, this.sayurAwal});

  /// Sayur yang langsung terbuka (mis. dari kartu di Beranda); null = tab "Semua".
  final String? sayurAwal;

  @override
  State<PrakiraanScreen> createState() => _PrakiraanScreenState();
}

class _PrakiraanScreenState extends State<PrakiraanScreen> {
  late String? _dipilih = widget.sayurAwal; // null = Semua

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final sayur = [for (final k in store.komoditasAktif) k.nama];
    final terpilih = sayur.contains(_dipilih) ? _dipilih : null;

    return KerangkaHalaman(
      header: const HeaderRingkas(
        judul: 'Prakiraan Harga',
        keterangan: 'Perkiraan harga jual per kg bulan ini',
        kiri: TombolKembali(),
      ),
      isi: IsiFormulir(
        tepi: 14,
        jarak: 11,
        bawah: 43.0 + 145 - 17,
        children: [
          if (sayur.isEmpty)
            KotakKaca(
              radius: 19,
              padding: const EdgeInsets.all(14),
              child: Text(
                'Belum ada komoditas aktif. Tambahkan komoditas untuk melihat kesiapan prakiraan.',
                style: AppText.barisKeterangan,
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChipGradien(teks: 'Semua', aktif: terpilih == null, onTap: () => setState(() => _dipilih = null)),
                for (final s in sayur)
                  ChipGradien(teks: s, aktif: s == terpilih, onTap: () => setState(() => _dipilih = s)),
              ],
            ),
            if (terpilih == null) ..._semua(store, sayur) else ..._satuSayur(store, terpilih),
          ],
        ],
      ),
    );
  }

  /// Satu kartu ringkas per sayur; diketuk membuka tab sayur itu.
  List<Widget> _semua(AppStore store, List<String> sayur) => [
    Text(
      'Prakiraan memakai 2–6 bulan lengkap berurutan sebelum bulan ini. Ketuk sayur untuk melihat kesiapan data.',
      style: AppText.sedang13Samar,
    ),
    for (final s in sayur)
      if (store.prakiraanHarga(s) case final hasil?)
        _BarisSayur(
          sayur: s,
          bulan: store.bulanPrakiraan(s)!,
          harga: hasil.nilai,
          hargaTerakhir: store.dataPrakiraanHarga(s).last.hargaPerKg,
          bulanTerakhir: store.dataPrakiraanHarga(s).last.bulan,
          onTap: () => setState(() => _dipilih = s),
        )
      else
        KotakKaca(
          radius: 19,
          padding: const EdgeInsets.all(14),
          onTap: () => setState(() => _dipilih = s),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s, style: AppText.gaya(20, FontWeight.w800, AppColors.teksUtama)),
              const SizedBox(height: 4),
              Text('Prakiraan belum tersedia', style: AppText.barisKeterangan),
              Text(store.statusPrakiraanHarga(s), style: AppText.sedang13Samar),
            ],
          ),
        ),
  ];

  /// Rincian satu sayur: kartu utama, grafik dengan titik prakiraan, lalu metode dan keandalan.
  List<Widget> _satuSayur(AppStore store, String sayur) {
    final riwayat = store.riwayatHarga(sayur);
    final dataModel = store.dataPrakiraanHarga(sayur);
    final hasil = store.prakiraanHarga(sayur);
    final bulan = store.bulanPrakiraan(sayur);
    final panen = store.prakiraanPanen(sayur);
    return [
      KartuKelayakanPrakiraan(status: store.statusPrakiraanHarga(sayur),
        tidakValid: store.jumlahPenjualanTidakValid(sayur)),
      if (riwayat.isNotEmpty && riwayat.last.bulan == store.targetPrakiraan)
        Text('Harga sementara bulan ini: ${Format.rupiah(riwayat.last.hargaPerKg)}/kg. Tidak masuk data model.',
          style: AppText.sedang13Samar),
      if (hasil != null && bulan != null) ...[
        KartuPrakiraanUtama(
          sayur: sayur,
          bulan: bulan,
          harga: hasil.nilai,
          hargaTerakhir: dataModel.last.hargaPerKg,
          bulanTerakhir: dataModel.last.bulan,
          panenKg: panen?.nilai,
          onTap: null,
        ),
        JudulKecil(label: 'GRAFIK', judul: '$sayur per kg'),
        KartuHarga(riwayat: dataModel, prakiraan: hasil.nilai, bulanPrakiraan: bulan),
        JudulKecil(label: 'CARA MENGHITUNG', judul: 'Rincian prakiraan $sayur'),
        KartuPrakiraan(hasil: hasil, hargaTerakhir: dataModel.last.hargaPerKg, panen: panen),
      ] else if (riwayat.isNotEmpty) ...[
        JudulKecil(label: 'RIWAYAT', judul: '$sayur per kg'),
        KartuHarga(riwayat: riwayat, sementara: riwayat.last.bulan == store.targetPrakiraan),
      ],
    ];
  }
}

/// Satu baris ringkas di tab "Semua": nama sayur, bulan yang diramal, harga, dan naik/turunnya.
class _BarisSayur extends StatelessWidget {
  const _BarisSayur({
    required this.sayur,
    required this.bulan,
    required this.harga,
    required this.hargaTerakhir,
    required this.bulanTerakhir,
    required this.onTap,
  });

  final String sayur;
  final DateTime bulan;
  final int harga;
  final int hargaTerakhir;
  final DateTime bulanTerakhir;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final persen = hargaTerakhir == 0 ? 0 : ((harga - hargaTerakhir) / hargaTerakhir * 100).round();
    final arah = persen > 0 ? 'Naik $persen%' : (persen < 0 ? 'Turun ${-persen}%' : 'Tetap');
    final warna = persen < 0 ? AppColors.oranyeAngka : AppColors.hijauAktif;
    return KotakKaca(
      radius: 19,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      label: '$sayur ${Format.bulanTahun(bulan)} ${Format.rupiah(harga)} per kg. $arah. Ketuk untuk rincian.',
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sayur, style: AppText.gaya(20, FontWeight.w800, AppColors.teksUtama)),
                const SizedBox(height: 2),
                Text('Perkiraan ${Format.bulanTahun(bulan)}', style: AppText.sedang14Samar),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${Format.rupiah(harga)}/kg', style: AppText.gaya(22, FontWeight.w800, AppColors.hijauTua)),
              const SizedBox(height: 2),
              Text('$arah dari ${Format.bulanPendek(bulanTerakhir)}', style: AppText.gaya(14, FontWeight.w800, warna)),
            ],
          ),
        ],
      ),
    );
  }
}
