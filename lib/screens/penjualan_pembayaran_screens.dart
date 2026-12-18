import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../data/piutang.dart';
import '../data/sample_data.dart';
import '../models/transaksi.dart';
import '../router.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import '../widgets/app_icon.dart';
import '../widgets/badge_status.dart';
import '../widgets/bilah_tombol.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/isi_formulir.dart';
import '../widgets/isian_kaca.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/lingkaran_sukses.dart';
import '../widgets/muncul_bertahap.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/kotak_lembut.dart';
import '../widgets/tombol.dart';
import 'catat_panen_screens.dart';

/// Baris nama sayur + status: ikon status berwarna, nama, dan status kecil (bagian atas kartu info M09/M10).
class _NamaDanStatus extends StatelessWidget {
  const _NamaDanStatus({required this.nama, required this.status});

  final String nama;
  final StatusTransaksi status;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: status.latar, borderRadius: BorderRadius.circular(13)),
          child: AppIcon(status.ikon, size: 21, color: status.warna),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nama, style: AppText.gaya(17, FontWeight.w800, AppColors.teksUtama)),
              const SizedBox(height: 2),
              Text(status.label, style: AppText.gaya(12, FontWeight.w600, status.warna)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Catatan kecil dengan ikon info, tanpa kotak (M07, M09).
class CatatanBiru extends StatelessWidget {
  const CatatanBiru(this.teks, {super.key});

  final String teks;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: AppIcon(Ikon.info, size: 16, color: AppColors.teksKedua),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(teks, style: AppText.gaya(12, FontWeight.w500, AppColors.teksKedua, tinggi: 1.4))),
        ],
      ),
    );
  }
}

/// Total penjualan yang dihitung otomatis (berat × harga), tampil besar dan berubah saat isian diketik.
class _KartuTotal extends StatelessWidget {
  const _KartuTotal({required this.berat, required this.harga});

  final int berat;
  final int harga;

  @override
  Widget build(BuildContext context) {
    final total = berat * harga;
    final ada = total > 0;
    return Semantics(
      liveRegion: true,
      label: 'Total penjualan ${Format.rupiah(total)}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: ada
              ? const LinearGradient(colors: [AppColors.hijau, AppColors.hijauTua])
              : const LinearGradient(colors: [Color(0x99FFFFFF), Color(0x99FFFFFF)]),
          border: Border.all(color: ada ? const Color(0x33FFFFFF) : const Color(0xCCFFFFFF)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total penjualan',
                    style: AppText.gaya(12, FontWeight.w600, ada ? const Color(0xCCFFFFFF) : AppColors.teksKedua),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ada ? '${Format.kg(berat)} × ${Format.rupiah(harga)}' : 'Isi berat dan harga',
                    style: AppText.gaya(12, FontWeight.w500, ada ? const Color(0xB3FFFFFF) : AppColors.teksKedua),
                  ),
                ],
              ),
            ),
            Text(
              Format.rupiah(total),
              style: AppText.gaya(22, FontWeight.w800, ada ? const Color(0xFFFFFFFF) : AppColors.teksKedua),
            ),
          ],
        ),
      ),
    );
  }
}

/// [terawal]: penjualan tidak boleh sebelum panen, pembayaran tidak boleh sebelum penjualan.
Future<DateTime?> _pilihTanggal(BuildContext context, DateTime awal, DateTime hariIni, {required DateTime terawal}) =>
    showDatePicker(context: context, initialDate: awal, firstDate: DateUtils.dateOnly(terawal), lastDate: hariIni);

// ---------------------------------------------------------------------------
// M09 Catat Pengambilan: pengepul mengambil sebagian (atau seluruh) stok panen

class CatatPengambilanScreen extends StatefulWidget {
  const CatatPengambilanScreen({super.key, required this.id});

  /// Id panen yang diambil.
  final String id;

  @override
  State<CatatPengambilanScreen> createState() => _CatatPengambilanScreenState();
}

class _CatatPengambilanScreenState extends State<CatatPengambilanScreen> {
  late final AppStore _store = context.read<AppStore>();
  // Data asli: tanggal diambil terisi tanggal panen (tidak melewati hari ini); tinggal diubah bila beda.
  // Data contoh: hari ini, seperti di Figma.
  late DateTime _tanggal = _tanggalAwal();

  DateTime _tanggalAwal() {
    final panen = _store.cariTransaksi(widget.id)?.tanggalPanen;
    final hariIni = _store.hariIni;
    if (_store.dataContoh || panen == null || panen.isAfter(hariIni)) return hariIni;
    return DateTime(panen.year, panen.month, panen.day, hariIni.hour, hariIni.minute);
  }

  late final _pengepul = TextEditingController(text: _store.dataContoh ? SampleData.contohPengepul : '');
  // Data contoh: isian awal seperti di Figma. Data asli: berat diisi seluruh sisa stok, tinggal diubah bila lebih sedikit.
  late final _berat = TextEditingController(
    text: _store.dataContoh ? '${SampleData.contohBeratTerjual}' : '${_store.cariTransaksi(widget.id)?.stokKg ?? ''}',
  );
  late final _harga = TextEditingController(text: _store.dataContoh ? Format.rupiah(SampleData.contohHargaJual) : '');
  String? _galatBerat;
  String? _galatHarga;

  @override
  void initState() {
    super.initState();
    for (final c in [_pengepul, _berat, _harga]) {
      c.addListener(_ulang);
    }
  }

  void _ulang() => setState(() {});

  @override
  void dispose() {
    _pengepul.dispose();
    _berat.dispose();
    _harga.dispose();
    super.dispose();
  }

  Future<void> _simpan(Transaksi t) async {
    // Berat harus angka bulat: "117,5" ditolak, bukan dibaca 1175.
    final berat = int.tryParse(_berat.text.trim());
    final harga = Format.angka(_harga.text);
    setState(() {
      _galatBerat = (berat == null || berat <= 0 || berat > t.stokKg)
          ? 'Isi berat antara 1 dan ${Format.kg(t.stokKg)} (sisa stok)'
          : null;
      _galatHarga = (harga == null || harga <= 0) ? 'Isi harga jual per kg' : null;
    });
    if (_galatBerat != null || _galatHarga != null) return;
    _store.catatPengambilan(t.id, pengepul: _pengepul.text, tanggal: _tanggal, beratKg: berat!, hargaPerKg: harga!);
    await tampilkanBerhasil(context, 'Pengambilan tersimpan');
    if (mounted) context.go(Rute.riwayat);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.cariTransaksi(widget.id);
    final berat = int.tryParse(_berat.text.trim()) ?? 0;
    final harga = Format.angka(_harga.text) ?? 0;
    final nama = _pengepul.text.trim();
    return KerangkaHalaman(
      header: const HeaderRingkas(
        judul: 'Catat Pengambilan',
        keterangan: 'Isi saat pengepul mengambil sayur',
        kiri: TombolKembali(),
      ),
      bilahBawah: t == null || t.stokKg <= 0
          ? null
          : BilahTombol(
              tombol: [TombolUtama(label: 'Simpan Pengambilan', ikon: Ikon.check, onTap: () => _simpan(t))],
            ),
      isi: t == null
          ? const SizedBox(height: 200)
          : IsiFormulir(
              bawah: 94 - 17,
              jarak: 14,
              children: [
                KotakKaca(
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NamaDanStatus(nama: t.komoditas, status: t.status),
                      const SizedBox(height: 10),
                      Text(
                        'Panen ${Format.tanggal(t.tanggalPanen)} · ${Format.kg(t.beratPanenKg)} · No. ${t.nomor}',
                        style: AppText.gaya(12, FontWeight.w500, AppColors.teksKedua),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sisa stok ${Format.kg(t.stokKg)}',
                        style: AppText.gaya(14, FontWeight.w800, AppColors.hijauTuaAlt),
                      ),
                    ],
                  ),
                ),
                if (t.stokKg <= 0)
                  const CatatanBiru('Stok panen ini sudah habis diambil. Tidak ada lagi yang bisa dicatat.')
                else ...[
                  IsianKaca(
                    label: 'Nama pengepul',
                    ikon: Ikon.user,
                    controller: _pengepul,
                    textInputAction: TextInputAction.next,
                    bantuan: 'Boleh dikosongkan',
                  ),
                  if (store.namaPengepul.isNotEmpty)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final n in store.namaPengepul.take(4))
                          _PilihanCepat(
                            teks: n,
                            aktif: Piutang.kunci(n) == Piutang.kunci(nama),
                            onTap: () => _pengepul.text = n,
                          ),
                      ],
                    ),
                  IsianKaca(
                    label: 'Tanggal diambil',
                    ikon: Ikon.calendar,
                    nilaiTetap: Format.hariTanggal(_tanggal),
                    onTap: () async {
                      final d = await _pilihTanggal(context, _tanggal, _store.hariIni, terawal: t.tanggalPanen);
                      if (d != null) setState(() => _tanggal = d);
                    },
                    akhiran: const AppIcon(Ikon.chevronDown, size: 24, color: AppColors.teksKedua),
                  ),
                  IsianKaca(
                    label: 'Berat yang diambil',
                    ikon: Ikon.scale,
                    controller: _berat,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    akhiran: Text('kg', style: AppText.akhiranIsian),
                    bantuan: 'Paling banyak ${Format.kg(t.stokKg)} (sisa stok)',
                    galat: _galatBerat,
                  ),
                  IsianKaca(
                    label: 'Harga jual per kg',
                    ikon: Ikon.tag,
                    controller: _harga,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [FormatRupiahInput()],
                    akhiran: Text('/kg', style: AppText.akhiranIsian),
                    bantuan: 'Harga yang disepakati dengan pengepul',
                    galat: _galatHarga,
                  ),
                  _KartuTotal(berat: berat, harga: harga),
                  const CatatanBiru(
                    'Setelah disimpan, stok panen berkurang dan tagihan pengepul masuk ke catatan pembayaran.',
                  ),
                ],
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// M10 Catat Pembayaran

class CatatPembayaranScreen extends StatefulWidget {
  const CatatPembayaranScreen({super.key, required this.id});

  final String id;

  @override
  State<CatatPembayaranScreen> createState() => _CatatPembayaranScreenState();
}

class _CatatPembayaranScreenState extends State<CatatPembayaranScreen> {
  late final AppStore _store = context.read<AppStore>();
  late DateTime _tanggal = _store.hariIni;
  // Awalnya "Lunas semua": jumlah = sisa tagihan.
  late final _jumlah = TextEditingController(text: Format.rupiah(_store.cariPengambilan(widget.id)?.ambil.sisa ?? 0))
    ..addListener(() => setState(() {}));
  String? _galat;

  @override
  void dispose() {
    _jumlah.dispose();
    super.dispose();
  }

  void _simpan(Pengambilan t) {
    final jumlah = Format.angka(_jumlah.text);
    if (jumlah == null || jumlah <= 0 || jumlah > t.sisa) {
      setState(() => _galat = 'Isi antara Rp 1 dan ${Format.rupiah(t.sisa)}');
      return;
    }
    _store.catatPembayaran(t.id, tanggal: _tanggal, jumlah: jumlah);
    context.pushReplacement(Rute.pembayaranTersimpan(t.id));
  }

  @override
  Widget build(BuildContext context) {
    final g = context.watch<AppStore>().cariPengambilan(widget.id);
    final t = g?.ambil;
    final jumlah = Format.angka(_jumlah.text) ?? 0;
    final lunasSemua = t != null && jumlah == t.sisa;
    final statusNanti = lunasSemua ? StatusTransaksi.lunas : StatusTransaksi.dibayarSebagian;

    return KerangkaHalaman(
      header: const HeaderRingkas(
        judul: 'Catat Pembayaran',
        keterangan: 'Boleh dicicil atau langsung lunas',
        kiri: TombolKembali(),
      ),
      bilahBawah: t == null
          ? null
          : BilahTombol(
              tombol: [TombolUtama(label: 'Simpan Pembayaran', ikon: Ikon.check, onTap: () => _simpan(t))],
            ),
      isi: t == null
          ? const SizedBox(height: 200)
          : IsiFormulir(
              bawah: 94 - 17,
              jarak: 14,
              children: [
                KotakKaca(
                  radius: 14,
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NamaDanStatus(
                        nama: '${g!.komoditas}${t.pengepul == null ? '' : ' · ${t.pengepul}'}',
                        status: t.status,
                      ),
                      const SizedBox(height: 6),
                      Text('Sisa yang belum dibayar', style: AppText.labelSisa),
                      const SizedBox(height: 6),
                      Text(Format.rupiah(t.sisa), style: AppText.angkaSisa.copyWith(color: t.status.warna)),
                      const SizedBox(height: 6),
                      Text(
                        'Sudah dibayar ${Format.rupiah(t.totalDibayar)} dari ${Format.rupiah(t.total)}',
                        style: AppText.isiKartu,
                      ),
                    ],
                  ),
                ),
                IsianKaca(
                  label: 'Tanggal uang diterima',
                  ikon: Ikon.calendar,
                  nilaiTetap: Format.hariTanggal(_tanggal),
                  onTap: () async {
                    final d = await _pilihTanggal(context, _tanggal, _store.hariIni, terawal: t.tanggal);
                    if (d != null) setState(() => _tanggal = d);
                  },
                  akhiran: const AppIcon(Ikon.chevronDown, size: 24, color: AppColors.teksKedua),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Berapa yang dibayar?', style: AppText.labelIsian),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _PilihanCepat(
                          teks: 'Lunas semua',
                          aktif: lunasSemua,
                          onTap: () => _jumlah.text = Format.rupiah(t.sisa),
                        ),
                        _PilihanCepat(teks: 'Sebagian dulu', aktif: !lunasSemua, onTap: () => _jumlah.clear()),
                      ],
                    ),
                  ],
                ),
                IsianKaca(
                  label: 'Jumlah uang diterima',
                  ikon: Ikon.banknote,
                  controller: _jumlah,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [FormatRupiahInput()],
                  bantuan: 'Paling banyak ${Format.rupiah(t.sisa)} (sisa tagihan)',
                  galat: _galat,
                ),
                KotakLembut(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Setelah disimpan, status jadi', style: AppText.isiKartu),
                      BadgeStatus(status: statusNanti, tinggi: 38),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// Chip pilihan cepat jumlah bayar (tinggi 41): hijau tua bila aktif, kaca bila tidak.
class _PilihanCepat extends StatelessWidget {
  const _PilihanCepat({required this.teks, required this.aktif, required this.onTap});

  final String teks;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!aktif) {
      return KotakKaca(
        radius: 21,
        height: 41,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        onTap: onTap,
        label: teks,
        child: Center(widthFactor: 1, child: Text(teks, style: AppText.labelIsian)),
      );
    }
    return Semantics(
      button: true,
      selected: true,
      label: teks,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 41,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(color: AppColors.headerTengah, borderRadius: BorderRadius.circular(21)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppIcon(Ikon.check, size: 20, color: Color(0xFFFFFFFF)),
              const SizedBox(width: 6),
              Text(teks, style: AppText.labelIsian.copyWith(color: const Color(0xFFFFFFFF))),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// M14 Pembayaran Tersimpan

class PembayaranTersimpanScreen extends StatelessWidget {
  const PembayaranTersimpanScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final g = context.watch<AppStore>().cariPengambilan(id);
    final t = g?.ambil;
    final bayar = t == null || t.pembayaran.isEmpty ? null : t.pembayaran.last;

    return KerangkaHalaman(
      statusBarGelap: true,
      bilahBawah: BilahTombol(
        tombol: [
          TombolUtama(label: 'Kembali ke Beranda', ikon: Ikon.home, onTap: () => context.go(Rute.beranda)),
          TombolGaris(label: 'Lihat & Cetak Nota', onTap: () => context.push(Rute.notaPembayaran(id))),
          TombolGaris(
            label: 'Lihat Rincian',
            ikon: Ikon.fileText,
            onTap: () => context.push(Rute.detail(g?.panen.id ?? id)),
          ),
        ],
      ),
      isi: Padding(
        padding: EdgeInsets.fromLTRB(17, 79 + AppLayout.ekstraAtas(context), 17, 199 + AppLayout.ekstraBawah(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: LingkaranSukses()),
            const SizedBox(height: 11),
            MunculBertahap(
              jeda: const Duration(milliseconds: 350),
              child: Text('Pembayaran tersimpan', style: AppText.judulSukses, textAlign: TextAlign.center),
            ),
            if (t != null && bayar != null) ...[
              const SizedBox(height: 11),
              MunculBertahap(
                jeda: const Duration(milliseconds: 450),
                child: Text(
                  '${g!.komoditas}: uang ${Format.rupiah(bayar.jumlah)} diterima ${Format.tanggalSingkat(bayar.tanggal)}. '
                  '${t.status == StatusTransaksi.lunas ? 'Semua sudah dibayar.' : 'Sisa ${Format.rupiah(t.sisa)}.'}',
                  style: AppText.keteranganKartu,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 11),
              MunculBertahap(
                jeda: const Duration(milliseconds: 550),
                child: KartuStatusGelap(
                  status: t.status,
                  catatan: 'Riwayat pembayaran bisa dilihat di rincian transaksi.',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
