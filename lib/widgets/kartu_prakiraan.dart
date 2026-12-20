import 'package:flutter/material.dart';

import '../data/format.dart';
import '../data/prakiraan.dart';
import '../theme/app_colors.dart';
import '../theme/app_gradients.dart';
import '../theme/app_text.dart';
import 'app_icon.dart';
import 'kotak_kaca.dart';
import 'layar_tambahan.dart';

/// Prakiraan harga bulan depan dibuat menonjol (hijau pekat, huruf besar) untuk pemilik usia 35–60.
class KartuPrakiraanUtama extends StatelessWidget {
  const KartuPrakiraanUtama({
    super.key,
    required this.sayur,
    required this.bulan,
    required this.harga,
    required this.hargaTerakhir,
    required this.bulanTerakhir,
    required this.panenKg,
    required this.onTap,
  });

  final String sayur;
  final DateTime bulan;
  final int harga;
  final int hargaTerakhir;
  final DateTime bulanTerakhir;
  final int? panenKg;

  /// Null = tidak bisa diketuk (dipakai di halaman Prakiraan itu sendiri).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final persen = hargaTerakhir == 0 ? 0 : ((harga - hargaTerakhir) / hargaTerakhir * 100).round();
    final arah = persen > 0 ? 'Naik $persen%' : (persen < 0 ? 'Turun ${-persen}%' : 'Tetap');
    final putih = const Color(0xFFFFFFFF);
    final bulanLengkap = Format.bulanTahun(bulan);
    return KotakKaca(
      radius: 19,
      gradien: AppGradien.hijauBulat,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      label:
          'Perkiraan harga $sayur $bulanLengkap ${Format.rupiah(harga)} per kg. $arah.${onTap == null ? '' : ' Ketuk untuk rincian.'}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Perkiraan harga $sayur', style: AppText.gaya(20, FontWeight.w800, putih)),
          const SizedBox(height: 2),
          Text('untuk bulan $bulanLengkap', style: AppText.gaya(16, FontWeight.w600, const Color(0xCCFFFFFF))),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Format.rupiah(harga), style: AppText.gaya(34, FontWeight.w800, putih)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text('/kg', style: AppText.gaya(18, FontWeight.w700, const Color(0xCCFFFFFF))),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(14)),
            child: Text(
              '$arah dari ${Format.bulanPendek(bulanTerakhir)}',
              style: AppText.gaya(16, FontWeight.w800, putih),
            ),
          ),
          if (panenKg != null) ...[
            const SizedBox(height: 12),
            Text(
              'Potensi penjualan bruto ${Format.rupiah(harga * panenKg!)}',
              style: AppText.gaya(16, FontWeight.w700, putih),
            ),
          ],
          if (onTap != null) ...[
            const SizedBox(height: 10),
            Text('Ketuk untuk lihat semua sayur', style: AppText.gaya(14, FontWeight.w700, const Color(0xE6FFFFFF))),
          ],
        ],
      ),
    );
  }
}

/// Prakiraan harga bulan depan: angka utama, selisih dari bulan terakhir, metode, dan keandalannya.
class KartuPrakiraan extends StatelessWidget {
  const KartuPrakiraan({super.key, required this.hasil, required this.hargaTerakhir, this.panen});

  final HasilPrakiraan hasil;
  final int hargaTerakhir;

  /// Prakiraan berat panen; null bila data panen kurang dari 2 bulan.
  final HasilPrakiraan? panen;

  @override
  Widget build(BuildContext context) {
    final selisih = hargaTerakhir == 0 ? 0 : ((hasil.nilai - hargaTerakhir) / hargaTerakhir * 100).round();
    final naik = selisih >= 0;
    final label = AppText.gaya(14, FontWeight.w600, AppColors.teksUtama);
    final nilai = AppText.gaya(14, FontWeight.w800, AppColors.teksKeduaAlt);

    return KotakKaca(
      radius: 19,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text('${Format.rupiah(hasil.nilai)}/kg', style: AppText.harga)),
              Text(
                '${naik ? '+' : ''}$selisih%',
                style: AppText.gaya(14, FontWeight.w800, naik ? AppColors.hijauAktif : AppColors.oranyeAngka),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Perkiraan, dibanding bulan terakhir', style: AppText.sedang13Samar),
          const SizedBox(height: 12),
          const GarisTipis(),
          if (panen != null) ...[
            const SizedBox(height: 12),
            BarisNilai(label: 'Perkiraan panen', nilai: Format.kg(panen!.nilai), gayaLabel: label, gayaNilai: nilai),
            const SizedBox(height: 12),
            BarisNilai(
              label: 'Potensi penjualan bruto',
              nilai: Format.rupiah(hasil.nilai * panen!.nilai),
              gayaLabel: label,
              gayaNilai: AppText.gaya(14, FontWeight.w800, AppColors.hijauTua),
            ),
            const SizedBox(height: 12),
            const GarisTipis(),
          ],
          const SizedBox(height: 12),
          BarisNilai(label: 'Metode', nilai: hasil.metode.label, gayaLabel: label, gayaNilai: nilai),
          const SizedBox(height: 12),
          BarisNilai(label: 'Data dipakai', nilai: '${hasil.jumlahData} bulan', gayaLabel: label, gayaNilai: nilai),
          const SizedBox(height: 12),
          BarisNilai(
            label: 'Keandalan',
            nilai: hasil.mae == null ? 'Belum diuji' : '${hasil.jumlahUji} bulan uji',
            gayaLabel: label,
            gayaNilai: nilai,
          ),
          const SizedBox(height: 10),
          if (hasil.mae == null)
            Text('Estimasi awal dari data terbatas. Akurasi belum dapat dinilai.', style: AppText.sedang13Samar)
          else ...[
            Text('Perbandingan galat uji mundur', style: label),
            const SizedBox(height: 7),
            for (final e in hasil.evaluasi) ...[
              const SizedBox(height: 7),
              Text('${e.metode.label}${e.metode == hasil.metode ? " (dipilih)" : ""}', style: label),
              Text(
                'MAE ${Format.rupiah(e.mae.round())}/kg · MAPE ${e.mape == null ? "—" : "${e.mape!.toStringAsFixed(1).replaceAll('.', ',')}%"}',
                style: AppText.sedang13Samar,
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'MAE terkecil dipilih. Galat berasal dari data historis yang juga digunakan untuk memilih metode, bukan jaminan akurasi bulan ini.',
              style: AppText.sedang13Samar,
            ),
          ],
          if (panen != null) ...[
            const SizedBox(height: 10),
            Text(
              'Potensi penjualan = prakiraan harga × prakiraan panen, jika semua panen terjual. Bukan laba atau kas yang pasti diterima.',
              style: AppText.sedang13Samar,
            ),
          ],
        ],
      ),
    );
  }
}

/// Kemajuan data: satu lingkaran per bulan yang dibutuhkan ([Prakiraan.minimumData]), terisi sesuai [jumlah].
class ProgresBulan extends StatelessWidget {
  const ProgresBulan({super.key, required this.jumlah, this.label});
  final int jumlah;

  /// Teks di samping lingkaran; bawaan "n/2 bulan".
  final String? label;

  @override
  Widget build(BuildContext context) {
    const target = Prakiraan.minimumData;
    final terisi = jumlah.clamp(0, target);
    return Semantics(
      label: '$terisi dari $target bulan data',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < target; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < terisi ? AppColors.hijauTua : const Color(0x8CFFFFFF),
                border: i < terisi ? null : Border.all(color: const Color(0x4D11452E), width: 1.5),
              ),
              child: i < terisi ? const AppIcon(Ikon.check, size: 12, color: Color(0xFFFFFFFF)) : null,
            ),
          ],
          const SizedBox(width: 8),
          Text(label ?? '$terisi/$target bulan', style: AppText.gaya(13, FontWeight.w700, AppColors.teksKeduaAlt)),
        ],
      ),
    );
  }
}

/// Kesiapan data di layar prakiraan: kemajuan bulan dan satu keterangan pendek.
class KartuKelayakanPrakiraan extends StatelessWidget {
  const KartuKelayakanPrakiraan({super.key, required this.jumlah, required this.tidakValid});
  final int jumlah;
  final int tidakValid;

  @override
  Widget build(BuildContext context) {
    final keterangan = jumlah < Prakiraan.minimumData
        ? 'Butuh 2 bulan lengkap berurutan'
        : jumlah < Prakiraan.minimumUjiMundur
        ? 'Estimasi awal, belum diuji'
        : 'Cukup untuk menguji metode';
    return KotakKaca(
      radius: 19,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Kesiapan data', style: AppText.gaya(16, FontWeight.w800, AppColors.teksUtama))),
              ProgresBulan(jumlah: jumlah),
            ],
          ),
          const SizedBox(height: 6),
          Text(keterangan, style: AppText.sedang13Samar),
          if (tidakValid > 0) Text('$tidakValid catatan dilewati (data tidak valid)', style: AppText.sedang13Samar),
        ],
      ),
    );
  }
}

/// Pengganti kartu prakiraan hijau di Beranda bila prakiraan belum bisa dihitung: tetap memberi jalan ke layar
/// Prakiraan Harga.
class KartuPrakiraanBelumSiap extends StatelessWidget {
  const KartuPrakiraanBelumSiap({super.key, required this.sayur, required this.jumlah, required this.onTap});
  final String sayur;
  final int jumlah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KotakKaca(
    radius: 19,
    padding: const EdgeInsets.all(14),
    onTap: onTap,
    label: 'Prakiraan harga $sayur belum tersedia',
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Prakiraan harga $sayur', style: AppText.gaya(16, FontWeight.w800, AppColors.teksUtama)),
              const SizedBox(height: 8),
              ProgresBulan(jumlah: jumlah),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const AppIcon(Ikon.chevronRight, size: 18, color: AppColors.teksKedua),
      ],
    ),
  );
}
