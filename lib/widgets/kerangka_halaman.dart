import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import 'latar_halaman.dart';
import 'nav_bawah.dart';
import 'transisi.dart';

/// Kerangka layar bersama: latar gradien, isi yang digulir bersama gumpalan
/// warna, header tetap di atas, dan (opsional) nav bawah melayang atau
/// bilah tombol tetap di bawah.
///
/// [isi] mengatur sendiri jarak atasnya (mengikuti padding "Isi" di Figma).
///
/// Isi layar digambar dalam `RepaintBoundary`, jadi saat digulir lapisan yang sudah jadi hanya digeser,
/// bukan semua kartu digambar ulang.
class KerangkaHalaman extends StatelessWidget {
  const KerangkaHalaman({
    super.key,
    this.header,
    required this.isi,
    this.nav = false,
    this.navAktif,
    this.bilahBawah,
    this.statusBarGelap = false,
  }) : jumlahBaris = null,
       bangunBaris = null,
       jarakBaris = 0,
       paddingBaris = EdgeInsets.zero;

  /// Layar dengan daftar panjang: [isi] menjadi bagian atas (chip saringan dsb.), lalu [jumlahBaris] baris
  /// dibangun malas lewat [bangunBaris] sehingga hanya baris yang terlihat yang dibuat dan digambar.
  /// Gumpalan warna di latar diam di tempat (tidak ikut menggulir seperti di layar biasa).
  const KerangkaHalaman.daftar({
    super.key,
    this.header,
    required this.isi,
    required int this.jumlahBaris,
    required IndexedWidgetBuilder this.bangunBaris,
    this.jarakBaris = 10,
    this.paddingBaris = const EdgeInsets.fromLTRB(17, 0, 17, 98),
    this.nav = false,
    this.navAktif,
    this.statusBarGelap = false,
  }) : bilahBawah = null;

  /// Header tetap di atas; `null` untuk layar tanpa header (mis. M08).
  final Widget? header;
  final Widget isi;

  /// Tampilkan nav bawah melayang (dengan pudar di belakangnya).
  final bool nav;
  final TabUtama? navAktif;

  /// Bilah tetap di bawah layar, misalnya tombol "Lanjut" di formulir.
  final Widget? bilahBawah;

  /// Ikon status bar gelap, untuk layar tanpa header hijau.
  final bool statusBarGelap;

  // Hanya untuk [KerangkaHalaman.daftar].
  final int? jumlahBaris;
  final IndexedWidgetBuilder? bangunBaris;
  final double jarakBaris;
  final EdgeInsets paddingBaris;

  @override
  Widget build(BuildContext context) {
    final kanan = MediaQuery.sizeOf(context).width - 390;
    final atas = AppLayout.ekstraAtas(context);
    final bawah = AppLayout.ekstraBawah(context);
    // Saat keyboard terbuka, bilah tombol disembunyikan agar tidak menutupi isian;
    // muncul lagi setelah keyboard ditutup (ketuk di luar isian atau geser layar).
    final keyboardTerbuka = MediaQuery.viewInsetsOf(context).bottom > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBarGelap ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.latarBawah,
        body: Stack(
          children: [
            // Latar langsung menutupi layar lama; isi dan header layar tab masuk di atasnya
            // (meluncur + memudar) sementara nav bawah tetap diam.
            const Positioned.fill(child: LatarGradien()),
            Positioned.fill(
              child: _MungkinMasukTab(
                aktif: navAktif != null,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                        child: bangunBaris == null ? _isiBiasa(kanan, atas) : _isiDaftar(kanan, atas),
                      ),
                    ),
                    if (header != null) Positioned(top: 0, left: 0, right: 0, child: header!),
                  ],
                ),
              ),
            ),
            if (nav) ...[
              const Positioned(left: 0, right: 0, bottom: 0, child: PudarBawah()),
              Positioned(
                left: 0,
                right: 0,
                bottom: 22.4 + bawah,
                // RepaintBoundary: animasi karet nav tidak ikut menggambar ulang layar di belakangnya.
                child: Center(
                  child: RepaintBoundary(child: NavBawah(aktif: navAktif)),
                ),
              ),
            ],
            if (bilahBawah != null && !keyboardTerbuka)
              Positioned(left: 0, right: 0, bottom: 0, child: RepaintBoundary(child: bilahBawah!)),
          ],
        ),
      ),
    );
  }

  Widget _isiBiasa(double kanan, double atas) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ...gumpalanStandar(kanan: kanan, atas: atas),
          isi,
        ],
      ),
    ),
  );

  Widget _isiDaftar(double kanan, double atas) => Stack(
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: Stack(
            children: gumpalanStandar(kanan: kanan, atas: atas),
          ),
        ),
      ),
      CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: isi),
          SliverPadding(
            padding: paddingBaris,
            sliver: SliverList.separated(
              itemCount: jumlahBaris!,
              itemBuilder: bangunBaris!,
              separatorBuilder: (_, _) => SizedBox(height: jarakBaris),
            ),
          ),
        ],
      ),
    ],
  );
}

class _MungkinMasukTab extends StatelessWidget {
  const _MungkinMasukTab({required this.aktif, required this.child});

  final bool aktif;
  final Widget child;

  @override
  Widget build(BuildContext context) => aktif ? MasukTab(child: child) : child;
}
