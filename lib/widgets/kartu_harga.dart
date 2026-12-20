import 'package:flutter/widgets.dart';

import '../data/format.dart';
import '../models/harga_bulanan.dart';
import '../theme/app_gradients.dart';
import '../theme/app_text.dart';
import 'app_icon.dart';
import 'grafik_garis.dart';
import 'kartu_prakiraan.dart';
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
    this.titik = const [],
  });

  final List<HargaBulanan> riwayat;

  /// Prakiraan harga bulan [bulanPrakiraan]; bila diisi, grafik menampilkan titik putus-putus dan bulannya.
  final int? prakiraan;
  final DateTime? bulanPrakiraan;
  final VoidCallback? onTap;
  final bool sementara;

  /// Harga per pengambilan; dipakai untuk grafik garis saat data bulanan belum cukup (butuh ≥ 2 titik).
  final List<({DateTime tanggal, int hargaPerKg})> titik;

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
          const SizedBox(height: 12),
          if (grafikPenuh) ...[
            GrafikGaris(nilai: nilai, prakiraan: prakiraan),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final (i, h) in riwayat.indexed)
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
          ] else if (titik.length >= 2) ...[
            // Data bulanan belum cukup: garis dari harga tiap pengambilan.
            GrafikGaris(nilai: [for (final t in titik) t.hargaPerKg]),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final (i, t) in titik.indexed)
                  Text(
                    Format.tanggalPendekTanpaNol(t.tanggal),
                    style: i == titik.length - 1 ? AppText.bulanGrafikAktif : AppText.bulanGrafik,
                  ),
              ],
            ),
          ] else
            // Belum cukup untuk grafik: tanpa area kosong, cukup bulan dan kemajuannya.
            Row(
              children: [
                ProgresBulan(jumlah: _bulanBerurutanTerakhir),
                const Spacer(),
                Text(Format.bulanPendek(riwayat.last.bulan), style: AppText.bulanGrafikAktif),
              ],
            ),
        ],
      ),
    );
  }

  /// Jumlah bulan berurutan yang berakhir di bulan terakhir; grafik butuh 2.
  int get _bulanBerurutanTerakhir {
    var n = 1;
    for (var i = riwayat.length - 1; i > 0; i--) {
      final b = riwayat[i - 1].bulan;
      if (riwayat[i].bulan != DateTime(b.year, b.month + 1)) break;
      n++;
    }
    return n;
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
