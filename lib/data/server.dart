import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/komoditas.dart';
import '../models/transaksi.dart';

/// Satu baris data beserta waktu terakhir diubah (untuk sinkronisasi: yang terbaru menang).
typedef Berwaktu<T> = ({T data, DateTime diubah});

/// Hasil masuk ke server.
enum HasilMasuk { berhasil, salah, gagalTerhubung }

/// Server Supabase tim (proyek `mitra-maju-tani`): akun pemilik dan salinan data.
///
/// Alamat dan kunci dibaca dari `.env` saat build
/// (`flutter run --dart-define-from-file=.env`). Tanpa itu aplikasi berjalan tanpa server.
/// Tabelnya dibuat dengan `supabase/schema.sql`.
class Server {
  Server(this._sb);

  final SupabaseClient _sb;

  static const _url = String.fromEnvironment('SUPABASE_URL');
  static const _kunci = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Null bila `.env` tidak diberikan saat build.
  static Future<Server?> hubungkan() async {
    if (_url.isEmpty || _kunci.isEmpty) return null;
    await Supabase.initialize(url: _url, publishableKey: _kunci);
    return Server(Supabase.instance.client);
  }

  /// Sama seperti fungsi `register-owner`/`login-owner`: nama pengguna dipetakan ke email internal.
  static String _email(String nama) => '$nama@owner.mitramajutani.invalid';

  bool get sudahMasuk => _sb.auth.currentSession != null;

  Future<HasilMasuk> masuk(String nama, String sandi) async {
    try {
      await _sb.auth.signInWithPassword(email: _email(nama), password: sandi);
      return HasilMasuk.berhasil;
    } on AuthRetryableFetchException {
      return HasilMasuk.gagalTerhubung;
    } on AuthException {
      return HasilMasuk.salah;
    } catch (_) {
      return HasilMasuk.gagalTerhubung;
    }
  }

  /// Membuat akun pemilik lewat fungsi `register-owner` (hanya boleh satu akun).
  /// Mengembalikan pesan galat, atau null bila berhasil.
  Future<String?> daftar(String nama, String sandi) async {
    try {
      await _sb.functions.invoke('register-owner', body: {'username': nama, 'password': sandi});
      return null;
    } on FunctionException catch (e) {
      if (e.status == 409) return 'Akun pemilik sudah ada. Pilih "Masuk" lalu pakai akun itu.';
      final pesan = e.details is Map ? (e.details as Map)['error'] : null;
      return pesan is String ? pesan : 'Gagal membuat akun. Coba lagi.';
    } catch (_) {
      return 'Tidak tersambung ke internet. Coba lagi.';
    }
  }

  /// Kata sandi lama sudah diperiksa pemanggil lewat [masuk].
  Future<void> ubahSandi(String baru) => _sb.auth.updateUser(UserAttributes(password: baru));

  Future<void> keluar() async {
    try {
      await _sb.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Sesi lokal tetap dihapus walau server tidak terjangkau.
    }
  }

  // ---------------------------------------------------------------------------
  // Data

  Future<({List<Berwaktu<Transaksi>> transaksi, List<Berwaktu<Komoditas>> komoditas})> unduh() async {
    final t = await _sb.from('transaksi').select();
    final k = await _sb.from('komoditas').select().order('urutan');
    return (
      transaksi: [for (final r in t) (data: _keTransaksi(r), diubah: DateTime.parse(r['diubah'] as String))],
      komoditas: [for (final r in k) (data: _keKomoditas(r), diubah: DateTime.parse(r['diubah'] as String))],
    );
  }

  Future<void> unggahTransaksi(List<Berwaktu<Transaksi>> daftar) async {
    if (daftar.isEmpty) return;
    await _sb.from('transaksi').upsert([for (final b in daftar) _dariTransaksi(b)], onConflict: 'owner_id,id');
  }

  /// [urutan] = posisi komoditas di daftar HP.
  Future<void> unggahKomoditas(List<({Komoditas data, DateTime diubah, int urutan})> daftar) async {
    if (daftar.isEmpty) return;
    await _sb.from('komoditas').upsert([
      for (final b in daftar)
        {
          'nama': b.data.nama,
          'aktif': b.data.aktif,
          'satuan': b.data.satuan,
          'harga_acuan': b.data.hargaAcuan,
          'urutan': b.urutan,
          'diubah': b.diubah.toUtc().toIso8601String(),
        },
    ], onConflict: 'owner_id,nama');
  }

  /// Nama komoditas di server diganti; bila nama baru sudah ada, baris lama dihapus.
  Future<void> gantiNamaKomoditas(String lama, String baru) async {
    final ada = await _sb.from('komoditas').select('nama').eq('nama', baru);
    if (ada.isEmpty) {
      await _sb.from('komoditas').update({'nama': baru}).eq('nama', lama);
    } else {
      await _sb.from('komoditas').delete().eq('nama', lama);
    }
    await _sb.from('transaksi').update({'komoditas': baru}).eq('komoditas', lama);
  }

  static Map<String, Object?> _dariTransaksi(Berwaktu<Transaksi> b) {
    final t = b.data;
    return {
      'id': t.id,
      'nomor': t.nomor,
      'komoditas': t.komoditas,
      'tanggal_panen': _iso(t.tanggalPanen),
      'berat_panen_kg': t.beratPanenKg,
      'tanggal_jual': _iso(t.tanggalJual),
      'berat_terjual_kg': t.beratTerjualKg,
      'harga_per_kg': t.hargaPerKg,
      'pembeli': t.pembeli,
      'pembayaran': [
        for (final p in t.pembayaran) {'tanggal': _iso(p.tanggal), 'jumlah': p.jumlah},
      ],
      'diubah': _iso(b.diubah),
    };
  }

  static Transaksi _keTransaksi(Map<String, dynamic> r) => Transaksi(
    id: r['id'] as String,
    nomor: r['nomor'] as String,
    komoditas: r['komoditas'] as String,
    tanggalPanen: _tanggal(r['tanggal_panen'])!,
    beratPanenKg: r['berat_panen_kg'] as int,
    tanggalJual: _tanggal(r['tanggal_jual']),
    beratTerjualKg: r['berat_terjual_kg'] as int?,
    hargaPerKg: r['harga_per_kg'] as int?,
    pembeli: r['pembeli'] as String?,
    pembayaran: [
      for (final p in (r['pembayaran'] as List? ?? const []))
        Pembayaran(tanggal: _tanggal(p['tanggal'])!, jumlah: p['jumlah'] as int),
    ],
  );

  static Komoditas _keKomoditas(Map<String, dynamic> r) => Komoditas(
    nama: r['nama'] as String,
    aktif: r['aktif'] as bool,
    satuan: r['satuan'] as String,
    hargaAcuan: r['harga_acuan'] as int?,
  );

  static String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

  static DateTime? _tanggal(Object? s) => s == null ? null : DateTime.parse(s as String).toLocal();
}
