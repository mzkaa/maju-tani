import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_store.dart';
import '../data/format.dart';
import '../models/transaksi.dart';
import '../router.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_icon.dart';
import '../widgets/bilah_tombol.dart';
import '../widgets/header_ringkas.dart';
import '../widgets/isi_formulir.dart';
import '../widgets/isian_kaca.dart';
import '../widgets/kerangka_halaman.dart';
import '../widgets/lingkaran_sukses.dart';
import '../widgets/kotak_kaca.dart';
import '../widgets/layar_tambahan.dart';
import '../widgets/tombol.dart';

/// M18 Ubah Data Transaksi.
class UbahTransaksiScreen extends StatefulWidget {
  const UbahTransaksiScreen({super.key, required this.id});

  final String id;

  @override
  State<UbahTransaksiScreen> createState() => _UbahTransaksiScreenState();
}

class _FormAmbil {
  _FormAmbil(this.asal, this.tanggal)
    : pengepul = TextEditingController(text: asal.pengepul ?? ''),
      berat = TextEditingController(text: '${asal.beratKg}'),
      harga = TextEditingController(text: Format.rupiah(asal.hargaPerKg));

  final Pengambilan asal;
  DateTime tanggal;
  final TextEditingController pengepul;
  final TextEditingController berat;
  final TextEditingController harga;
  String? galatBerat;
  String? galatHarga;

  void dispose() {
    for (final c in [pengepul, berat, harga]) {
      c.dispose();
    }
  }
}

class _UbahTransaksiScreenState extends State<UbahTransaksiScreen> {
  late final AppStore _store = context.read<AppStore>();
  late final Transaksi? _awal = _store.cariTransaksi(widget.id);
  late DateTime _tanggalPanen = _awal?.tanggalPanen ?? _store.hariIni;
  late final _beratPanen = TextEditingController(text: '${_awal?.beratPanenKg ?? ''}');
  late final List<_FormAmbil> _ambil = [
    for (final a in _awal?.pengambilan ?? const <Pengambilan>[]) _FormAmbil(a, a.tanggal),
  ];
  String? _galatPanen;

  @override
  void dispose() {
    _beratPanen.dispose();
    for (final f in _ambil) {
      f.dispose();
    }
    super.dispose();
  }

  /// [terawal] = batas awal kalender; catatan lama tetap bisa dibuka (tidak dibatasi tahun lalu).
  Future<DateTime?> _pilih(DateTime awal, {DateTime? terawal}) {
    final batas = terawal ?? DateTime(_store.hariIni.year - 1);
    return showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: awal.isBefore(batas) ? DateUtils.dateOnly(awal) : DateUtils.dateOnly(batas),
      lastDate: _store.hariIni,
    );
  }

  Future<void> _simpan(Transaksi t) async {
    // Berat harus angka bulat: "91,5" ditolak, bukan dibaca 915.
    final panen = int.tryParse(_beratPanen.text.trim());
    final panenSalah = panen == null || panen <= 0;
    var salah = panenSalah;
    var diambil = 0;
    final hasil = <Pengambilan>[];
    for (final f in _ambil) {
      final berat = int.tryParse(f.berat.text.trim());
      final harga = Format.angka(f.harga.text);
      f.galatBerat = null;
      f.galatHarga = null;
      if (berat == null || berat <= 0) {
        f.galatBerat = 'Isi berat yang diambil';
      } else if (DateUtils.dateOnly(f.tanggal).isBefore(DateUtils.dateOnly(_tanggalPanen))) {
        f.galatBerat = 'Tanggal diambil tidak boleh sebelum tanggal panen';
      } else {
        diambil += berat;
        if (!panenSalah && diambil > panen) {
          f.galatBerat = 'Total yang diambil melebihi berat panen (${Format.kg(panen)})';
        }
      }
      if (harga == null || harga <= 0) {
        f.galatHarga = 'Isi harga jual per kg';
      } else if (f.galatBerat == null && berat! * harga < f.asal.totalDibayar) {
        // Total tagihan tidak boleh di bawah uang yang sudah diterima.
        f.galatHarga = 'Total jadi lebih kecil dari yang sudah dibayar (${Format.rupiah(f.asal.totalDibayar)})';
      }
      if (f.galatBerat != null || f.galatHarga != null) {
        salah = true;
      } else {
        final nama = f.pengepul.text.trim();
        hasil.add(
          f.asal.copyWith(
            pengepul: () => nama.isEmpty ? null : nama,
            tanggal: f.tanggal,
            beratKg: berat,
            hargaPerKg: harga,
          ),
        );
      }
    }
    setState(() => _galatPanen = panenSalah ? 'Isi berat panen dalam kg' : null);
    if (salah) return;
    _store.ubahTransaksi(t.id, tanggalPanen: _tanggalPanen, beratPanenKg: panen!, pengambilan: hasil);
    await tampilkanBerhasil(context, 'Perubahan tersimpan');
    if (mounted) context.kembali();
  }

  @override
  Widget build(BuildContext context) {
    final t = _awal;
    final kiri = const TombolKembali();
    return KerangkaHalaman(
      header: HeaderRingkas(
        judul: 'Ubah Data',
        keterangan: t == null ? '' : '${t.komoditas} · No. ${t.nomor}',
        kiri: kiri,
      ),
      bilahBawah: t == null
          ? null
          : BilahTombol(
              tombol: [
                TombolUtama(label: 'Simpan Perubahan', ikon: Ikon.check, onTap: () => _simpan(t)),
                TombolGaris(label: 'Batal', ikon: Ikon.x, onTap: () => context.kembali()),
              ],
            ),
      isi: t == null
          ? const SizedBox(height: 200)
          : IsiFormulir(
              tepi: 14,
              jarak: 11,
              bawah: 158.0 + 145 - 17,
              children: [
                const JudulKecil(label: 'DATA PANEN', judul: 'Hasil panen'),
                IsianKaca(
                  label: 'Tanggal panen',
                  ikon: Ikon.calendar,
                  nilaiTetap: Format.tanggal(_tanggalPanen),
                  onTap: () async {
                    final d = await _pilih(_tanggalPanen);
                    if (d != null) setState(() => _tanggalPanen = d);
                  },
                ),
                IsianKaca(
                  label: 'Berat panen',
                  ikon: Ikon.scale,
                  controller: _beratPanen,
                  keyboardType: TextInputType.number,
                  akhiran: Text('kg', style: AppText.akhiranIsian),
                  galat: _galatPanen,
                ),
                for (final (i, f) in _ambil.indexed) ...[
                  JudulKecil(
                    label: 'DATA PENGAMBILAN',
                    judul: _ambil.length == 1 ? 'Hasil jual' : 'Pengambilan ke-${i + 1}',
                  ),
                  IsianKaca(label: 'Pengepul', ikon: Ikon.user, controller: f.pengepul),
                  IsianKaca(
                    label: 'Tanggal diambil',
                    ikon: Ikon.calendar,
                    nilaiTetap: Format.tanggal(f.tanggal),
                    onTap: () async {
                      final d = await _pilih(f.tanggal, terawal: _tanggalPanen);
                      if (d != null) setState(() => f.tanggal = d);
                    },
                  ),
                  IsianKaca(
                    label: 'Berat diambil',
                    ikon: Ikon.scale,
                    controller: f.berat,
                    keyboardType: TextInputType.number,
                    akhiran: Text('kg', style: AppText.akhiranIsian),
                    galat: f.galatBerat,
                  ),
                  IsianKaca(
                    label: 'Harga jual per kg',
                    ikon: Ikon.tag,
                    controller: f.harga,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [FormatRupiahInput()],
                    akhiran: Text('/kg', style: AppText.akhiranIsian),
                    galat: f.galatHarga,
                  ),
                ],
                const KotakKaca(
                  radius: 19,
                  padding: EdgeInsets.all(12),
                  child: BarisIkon(
                    ikon: Ikon.info,
                    warna: AppColors.biruIkonTambahan,
                    judul: 'Perubahan akan dicatat',
                    keterangan: 'Muncul di "Perjalanan transaksi" supaya jelas',
                    panah: false,
                  ),
                ),
              ],
            ),
    );
  }
}
