import 'package:flutter/widgets.dart';

import '../data/format.dart';
import '../models/harga_bulanan.dart';
import '../theme/app_gradients.dart';
import '../theme/app_text.dart';
import 'app_icon.dart';
import 'grafik_garis.dart';
import 'kotak_kaca.dart';

/// Kartu harga per kg: harga terakhir, lencana perubahan, grafik 6 bulan,
/// dan nama bulan ("Kartu harga" di M02 & M19).
class KartuHarga extends StatelessWidget {
  const KartuHarga({
    super.key,
    required this.riwayat,
    this.prakiraan,
    this.bulanPrakiraan,
    this.onTap,
    this.sementara = false,
  });

  final List<HargaBulanan> riwayat;

  /// Prakiraan harga bulan [bulanPrakiraan]; bila diisi, grafik menampilkan titik putus-putus dan bulannya.
  final int? prakiraan;
  final DateTime? bulanPrakiraan;
  final VoidCallback? onTap;
  final bool sementara;

  @override
  Widget build(BuildContext context) {
    final nilai = [for (final h in riwayat) h.hargaPerKg];
    final sekarang = nilai.last;
    final sebelum = nilai.length > 1 ? nilai[nilai.length - 2] : null;
    final perubahan = sebelum == null || sebelum <= 0 ? null : ((sekarang - sebelum) / sebelum * 100).round();
    final berurutan = List.generate(riwayat.length - 1, (i) => i).every((i) {
      final b = riwayat[i].bulan;
      return riwayat[i + 1].bulan == DateTime(b.year, b.month + 1);
    });

    final grafikPenuh = nilai.length >= 2 && berurutan;

    return KotakKaca(
      radius: 19,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
      onTap: onTap,
      label: onTap == null ? null : 'Harga ${Format.rupiah(sekarang)} per kg',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(Format.rupiah(sekarang), style: AppText.harga),
                    const SizedBox(width: 4),
                    Text('/kg', style: AppText.satuan),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (perubahan != null && berurutan && !sementara) _LencanaPerubahan(persen: perubahan),
            ],
          ),
          if (sementara) Text('Harga bulan berjalan (sementara)', style: AppText.sedang13Samar),
          const SizedBox(height: 12),
          if (grafikPenuh)
            GrafikGaris(nilai: nilai, prakiraan: prakiraan)
          else
            _GrafikBelumLengkap(
              terakhir: nilai.last,
              keterangan: nilai.length < 2 ? 'Garis harga muncul setelah ada harga 2 bulan' : 'Ada bulan tanpa catatan',
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 4,
            children: [
              // Grafik belum lengkap: hanya bulan terakhir (satu titik) yang diberi label.
              for (final (i, h) in riwayat.indexed)
                if (grafikPenuh || i == riwayat.length - 1)
                  Text(
                    '${Format.bulanPendek(h.bulan)}${sementara && i == riwayat.length - 1 ? '~' : ''}',
                    style: i == riwayat.length - 1 && prakiraan == null
                        ? AppText.bulanGrafikAktif
                        : AppText.bulanGrafik,
                  ),
              if (prakiraan != null && bulanPrakiraan != null)
                Text('${Format.bulanPendek(bulanPrakiraan!)}*', style: AppText.bulanGrafikAktif),
            ],
          ),
        ],
      ),
    );
  }
}

class _LencanaPerubahan extends StatelessWidget {
  const _LencanaPerubahan({required this.persen});

  final int persen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: AppGradien.hijauBulat),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppIcon(Ikon.trendingUp, size: 16, color: Color(0xFFFFFFFF)),
          const SizedBox(width: 4),
          Text('${persen >= 0 ? '+' : ''}$persen%', style: AppText.lencana),
        ],
      ),
    );
  }
}

/// Grafik yang belum bisa digambar penuh: satu titik harga terakhir dan keterangan singkat.
class _GrafikBelumLengkap extends StatelessWidget {
  const _GrafikBelumLengkap({required this.terakhir, required this.keterangan});

  final int terakhir;
  final String keterangan;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        GrafikGaris(nilai: [terakhir]),
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: const Color(0xB3FFFFFF), borderRadius: BorderRadius.circular(14)),
            child: Text(keterangan, textAlign: TextAlign.center, style: AppText.sedang13Samar),
          ),
        ),
      ],
    );
  }
}
