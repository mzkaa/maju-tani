# readAI — Konteks Lengkap Proyek Mitra Maju Tani untuk AI

> File ini untuk dilampirkan ke Claude Chat (atau AI lain) agar pembahasan selaras dengan kondisi proyek terbaru:
> isi aplikasi, cara kerjanya, lingkungan kerja, masalah yang pernah muncul, dan status terakhir.
> Panduan pemasangan untuk manusia ada di `README.md`.
>
> **Terakhir diperbarui:** 20 Desember 2026
>
> Untuk AI yang membaca: semua isi di sini sudah dicek dengan kode. Yang belum ada di kode ditulis di
> bagian "Belum tersedia" atau "Keterbatasan", jangan dianggap sebagai fitur.

---

## Daftar isi

1. Identitas proyek
2. Teknologi
3. Lingkungan kerja (folder, GitHub, perangkat)
4. Struktur kode
5. Daftar layar dan rute
6. Fitur per layar
7. Data dan aturan bisnis
8. Prakiraan harga (inti "prediksi tren")
9. Notifikasi, pengaturan, dan dokumen
10. Menjalankan aplikasi
11. Kualitas kode dan test
12. Masalah yang pernah muncul dan solusinya
13. Keterbatasan dan hal yang perlu diperhatikan
14. Belum tersedia
15. Dokumen capstone
16. Riwayat perubahan

---

## 1. Identitas proyek

| | |
|---|---|
| Nama aplikasi | **Mitra Maju Tani**: pencatatan panen, penjualan, dan pembayaran |
| Judul capstone | Analisis dan Perancangan Sistem Prediksi Tren Penjualan Hasil Panen pada Maju Tani Kertawangi |
| Tim | **3 maung**: Muhammad Azka Azkiyaa, Muhammad Zakiyy Mujahid, Dendi Prawira |
| Program studi | Sistem Informasi, Telkom University |
| Mitra | Maju Tani Kertawangi (UMKM sayur) |
| Prototype Figma | https://www.figma.com/design/WBj9wTdofxAQDWAsWHaQ8J |
| Repository | https://github.com/mzkaa/maju-tani (branch `main`) |

**Masalah yang diselesaikan:** pemilik usaha menjual sayur lewat pengepul. Harga jual baru diketahui setelah
pengepul menjual ke pasar, dan pembayaran sering dicicil. Aplikasi mencatat alur
**panen (masuk stok) → pengambilan oleh pengepul → pembayaran**, merekap penjualan per periode dan per sayur, lalu mengolah riwayat harga
menjadi **prakiraan harga bulan berjalan** (bulan kalender sesudah bulan lengkap terakhir).

**Pengguna:** pemilik usaha; dengan server boleh banyak akun (data terpisah per akun), satu akun masuk per perangkat. Antarmuka berbahasa Indonesia, huruf besar, alur langkah demi langkah.

## 2. Teknologi

- **Flutter** 3.47.5 (Dart ^3.13). Satu kode untuk web, iOS, dan Android.
- State: **Provider** dengan satu `AppStore` (`ChangeNotifier`) untuk seluruh aplikasi.
- Navigasi: **go_router** dengan penjaga login (`_penjaga` di `lib/router.dart`).
- Database: **SQLite lokal** (`sqflite`; di web `sqflite_common_ffi_web` dengan `web/sqlite3.wasm` dan `web/sqflite_sw.js`)
  sebagai penyimpanan utama, ditambah **server Supabase** (`supabase_flutter`) untuk akun pemilik dan salinan data
  (lihat bagian 7a). Tanpa `.env` saat build, aplikasi berjalan lokal saja seperti sebelumnya.
- Dokumen: `pdf` + `printing` (PDF), `excel` (Excel `.xlsx`), `share_plus` (lembar bagikan).
- Kata sandi: PBKDF2-HMAC-SHA256, 100.000 putaran, garam acak 16 byte per akun (`lib/data/kata_sandi.dart`).
- Lain-lain: `intl` (format tanggal/rupiah `id_ID`), `flutter_svg` (ikon), `crypto`, `path`.
- Font: Plus Jakarta Sans (400–800). Gaya visual: hijau tua, latar gradasi, kartu kaca ("liquid glass").
- Bundle id iOS: `com.majutani.majuTani`.

## 3. Lingkungan kerja

- **Folder proyek yang dipakai:** `~/Developer/maju-tani` (Mac milik Azka).
- Pernah ada salinan clone kedua di `~/Developer/Untitled` (30 Nov 2026) yang membuat file baru tidak terlihat
  di VS Code. Salinan itu isinya sama dengan GitHub dan disarankan dihapus; **pakai hanya `~/Developer/maju-tani`**.
- Flutter SDK: `~/Developer/flutter` (perlu `export PATH="$HOME/Developer/flutter/bin:$PATH"` di terminal).
- Editor: VS Code (ekstensi Dart/Flutter perlu diarahkan ke `~/Developer/flutter` lewat "Locate SDK").
- Git: GitHub Desktop dan terminal. Commit tidak memakai baris atribusi AI.
- Browser terpasang: **Brave** (Google Chrome tidak terpasang).
- Simulator iOS: iPhone 18 Pro (iOS 27).
- **Android SDK** (30 Nov 2026, tanpa Android Studio/emulator): Homebrew `android-commandlinetools` di
  `/opt/homebrew/share/android-commandlinetools` (±3,3 GB) berisi platform-tools, `platforms;android-36`, `build-tools;36.0.0`,
  `ndk;28.2.13676358`; lisensi sudah disetujui. `flutter config --android-sdk` ke folder itu dan `--jdk-dir` ke JDK 17.
  `flutter doctor`: Android toolchain ✓. Hapus: `brew uninstall --cask android-commandlinetools` lalu `rm -rf ~/.gradle ~/.android`.
- File yang belum di-commit per 30 Nov 2026: `readAI.md`, `CLAUDE.md`, `screenshots/`, `.env.example`, perubahan `.gitignore`.
- **`.env`**: berisi `SUPABASE_URL` dan `SUPABASE_ANON_KEY` (kunci publishable `sb_publishable_…`) proyek Supabase tim
  `mitra-maju-tani` (milik akun Dendi, project ref `htjxfosgvjkcejrtnojj`). Diabaikan git; templatnya `.env.example`.
  Dibaca saat build lewat `--dart-define-from-file=.env` (bukan paket dotenv). Jangan menaruh secret key di sini.
- Router WiFi rumah pernah menyimpan jawaban DNS lama (NXDOMAIN) untuk alamat Supabase setelah proyek di-Restore;
  DNS publik sudah benar. Bila "Could not resolve host", matikan-nyalakan WiFi.

## 4. Struktur kode

| Lokasi | Isi |
|---|---|
| `lib/main.dart` | Buka database, jalankan aplikasi, terapkan ukuran huruf/tampilan dari Pengaturan |
| `lib/router.dart` | Semua rute (kode M00–M33; M00–M31 = nama frame Figma, M32 dan M33 belum ada di Figma), transisi, penjaga login |
| `lib/data/app_store.dart` | Sumber data: akun, ringkasan Beranda/Laporan, penjualan/pembayaran, notifikasi, pengaturan, komoditas, draft panen |
| `lib/data/database.dart` | Skema SQLite (versi 5) dan baca/tulis |
| `lib/data/gabung.dart` | Penggabungan satu catatan panen dari dua HP saat sinkronisasi (`gabungkanTransaksi`, `samaIsi`), fungsi murni |
| `lib/data/server.dart` | Server Supabase: masuk/daftar/ubah sandi/keluar, unduh & unggah data, ganti nama komoditas |
| `supabase/schema.sql` | SQL tabel `komoditas` & `transaksi` + RLS + grant di Supabase (sudah dijalankan 30 Nov 2026) |
| `supabase/banyak_akun.sql` | SQL yang membuka batas satu akun di `owner_profiles` (sudah dijalankan 9 Des 2026) |
| `supabase/functions/register-owner/index.ts` | Salinan kode Edge Function `register-owner` yang ter-deploy (banyak akun, nama unik) |
| `lib/widgets/kartu_prakiraan.dart` | `KartuPrakiraanUtama` (kartu hijau besar, Beranda & M31) dan `KartuPrakiraan` (rincian metode/keandalan, M19 & M31) |
| `lib/data/piutang.dart` | Hitungan piutang pengepul (`Piutang.hitung`, `PiutangPengepul`), dipakai `AppStore.piutangPengepul` |
| `lib/data/prakiraan.dart` | Prakiraan bulanan (4 metode: Naive, rata-rata bergerak, pemulusan eksponensial, tren linear; uji mundur expanding-window, dipilih MAE terkecil, MAPE dilaporkan), untuk harga dan berat panen |
| `lib/data/riwayat_prakiraan.dart` | `RiwayatPrakiraan`: validasi pengambilan, harga bulanan berbobot kg per **tanggal pengambilan**, dan pemilihan rangkaian bulan lengkap berurutan sebelum bulan target |
| `lib/data/dokumen.dart` | Laporan PDF/Excel (termasuk Piutang Pengepul) dan nota pembayaran |
| `lib/data/kata_sandi.dart` | Hash dan pemeriksaan kata sandi |
| `lib/data/format.dart` | Format rupiah dan tanggal |
| `lib/data/sample_data.dart` | Data contoh untuk test & pratinjau (tanggal tetap 5 Nov 2026) |
| `lib/models/` | `Transaksi`, `Pengambilan`, `Pembayaran`, `Komoditas`, `Notifikasi`, `DraftPanen`, `HargaBulanan`, `VolumeBulanan`, `RingkasanPeriode`, `RingkasanSayur` |
| `lib/screens/` | Layar-layar aplikasi (lihat bagian 5) |
| `lib/widgets/` | Komponen: kotak/isian kaca, header, nav bawah, grafik garis, cincin persen, kartu harga/transaksi, badge status, dll. Blur latar (`BackdropFilter`) hanya bila `KotakKaca.kaburKaca` diisi: kini tidak dipakai di layar mana pun (nav bawah dan bilah tombol memakai putih 90–92% tanpa blur). Layar dengan daftar panjang memakai `KerangkaHalaman.daftar`. |
| `lib/theme/` | Warna, gradasi, bayangan, tipografi, ukuran tata letak |
| `test/` | 20 file test unit & widget (layout dibandingkan dengan posisi di Figma; `sinkron_test.dart` memakai server tiruan) |
| `docs/analisis-data-bersama.md` | Analisis (bukan kode) data bersama pemilik dan anak: opsi satu akun dua HP vs akun terpisah dalam satu usaha, risiko, dan rekomendasi untuk capstone; Opsi A (satu akun dua HP dengan penggabungan) sudah dikerjakan 20 Des 2026, Opsi B tidak |
| `test_pratinjau/` | Render satu layar ke PNG untuk dibandingkan dengan Figma |
| `screenshots/` | 16 screenshot iOS Simulator untuk dokumen capstone |
| `CLAUDE.md` | Aturan untuk Claude Code: selalu perbarui `readAI.md` saat proyek berubah |

## 5. Daftar layar dan rute

| Kode | Rute | Layar | Kelas |
|---|---|---|---|
| M00 | `/splash` | Splash (1,8 detik, lalu ke Masuk) | `SplashScreen` |
| M01 | `/masuk` | Masuk / Buat Akun | `MasukScreen` |
| M02 | `/beranda` | Beranda (tab) | `BerandaScreen` |
| M03 | `/riwayat` | Riwayat (tab) | `RiwayatScreen` |
| M04 | `/transaksi/:id` | Detail Transaksi | `DetailTransaksiScreen` |
| M05 | `/catat-panen` | Catat Panen 1: pilih sayur | `PilihSayurScreen` |
| M06 | `/catat-panen/berat` | Catat Panen 2: berat & tanggal | `BeratTanggalScreen` |
| M07 | `/catat-panen/periksa` | Catat Panen 3: periksa & simpan | `PeriksaPanenScreen` |
| M08 | `/catat-panen/berhasil/:id` | Data panen tersimpan | `PanenTersimpanScreen` |
| M09 | `/pengambilan/:id` (id panen) | Catat Pengambilan: pengepul mengambil sebagian/seluruh stok | `CatatPengambilanScreen` |
| M10 | `/pembayaran/:id` (id **pengambilan**) | Catat Pembayaran | `CatatPembayaranScreen` |
| M11 | `/laporan` | Laporan (tab) | `LaporanScreen` |
| M12 | `/komoditas` | Daftar Komoditas (tab) | `DataKomoditasScreen` |
| M13 | `/komoditas/tambah` | Tambah komoditas | `FormKomoditasScreen` |
| M14 | `/pembayaran/:id/tersimpan` | Pembayaran tersimpan | `PembayaranTersimpanScreen` |
| M15 | `/akun` | Akun | `AkunScreen` |
| M16 | `/notifikasi` | Pemberitahuan | `NotifikasiScreen` |
| M17 | `/cari` | Cari Catatan | `CariScreen` |
| M18 | `/transaksi/:id/ubah` | Ubah Data transaksi | `UbahTransaksiScreen` |
| M19 | `/harga` | Riwayat Harga Jual + prakiraan | `RiwayatHargaScreen` |
| M20 | `/laporan/rekap` | Rekap per Sayur | `RekapSayurScreen` |
| M21 | `/komoditas/ubah/:nama` | Ubah komoditas | `FormKomoditasScreen(namaLama)` |
| M22 | `/lupa-sandi` | Lupa Kata Sandi | `LupaSandiScreen` |
| M23 | `/akun/ubah-sandi` | Ubah Kata Sandi | `UbahSandiScreen` |
| M24 | `/laporan/periode` | Pilih periode | `PilihPeriodeScreen` |
| M25 | `/laporan/cetak` | Cetak & Unduh | `CetakLaporanScreen` |
| M26 | `/laporan/pratinjau` | Pratinjau Dokumen | `PratinjauDokumenScreen` |
| M27 | `/laporan/berhasil` | Dokumen berhasil dibuat | `DokumenBerhasilScreen` |
| M28 | `/pembayaran/:id/nota` (id pengambilan) | Nota pembayaran | `NotaPembayaranScreen` |
| M29 | `/komoditas/filter` | Filter komoditas | `FilterKomoditasScreen` |
| M30 | `/akun/pengaturan` | Pengaturan | `PengaturanScreen` |
| M31 | `/prakiraan` (`?sayur=Nama`) | Prakiraan Harga: tab Semua + tab per sayur | `PrakiraanScreen` |
| M33 | `/stok` | Stok Sayur: sisa kg per sayur dan per panen; ketuk panen → M09 (belum punya frame Figma) | `StokScreen` (`stok_screens.dart`) |
| M32 | `/piutang` | Piutang Pengepul: total + daftar pengepul yang belum membayar | `PiutangScreen` |
| — | `/piutang/pengepul?nama=<kunci>` | Rincian utang satu pengepul (anak M32, belum punya kode sendiri) | `PiutangPengepulScreen` |

**Navigasi:** nav bawah berisi Beranda, Riwayat, tombol **+** (Catat Panen), Laporan, Komoditas.
Mengetuk sebuah catatan: belum ada yang mengambil (di stok) → M09, belum dibayar sama sekali → M10 (pengambilan pertama yang belum lunas), selain itu → M04.
M32 dibuka dari Beranda (ketuk baris "… belum dibayar" di kartu saldo) dan dari Laporan (kartu "Piutang Pengepul" di bagian paling bawah).
**Penjaga login:** sebelum masuk, hanya Splash, Masuk, dan Lupa Sandi yang bisa dibuka; langkah Catat Panen yang dibuka
langsung tanpa draft lengkap dikembalikan ke langkah 1.
**Transisi (dari prototype Figma):** geser masuk 300 ms, pudar antar tab 200 ms, Splash → Masuk pudar 400 ms,
tombol + membuka Catat Panen dengan lingkaran menyebar.

## 6. Fitur per layar

- **Masuk (M01):** pertama kali dibuka menjadi **Buat Akun** (nama pengguna + kata sandi). Setelah ada akun menjadi **Masuk**.
  Tombol "Lihat" menampilkan kata sandi. Nama pengguna tidak membedakan huruf besar/kecil. Sesi tetap tersimpan sampai keluar.
- **Beranda (M02):** sapaan sesuai jam (pagi < 11.00, siang < 15.00, sore < 18.00, lalu malam) + nama pengguna, tanggal hari ini, kartu ringkasan (uang masuk bulan ini,
  cincin % dibayar, total belum dibayar [bisa diketuk, membuka M32], hasil panen kg), menu cepat **Catat Pengambilan** (satu panen berstok → langsung M09; lebih dari satu → layar Stok M33) / **Catat Bayaran** (dengan angka badge)
  / **Lihat Laporan**, daftar **Perlu diurus**, dan kartu grafik **Harga [sayur] per kg** yang membuka M19, dengan **kartu Prakiraan hijau pekat** di atasnya (setelah "Perlu diurus") (huruf besar, untuk pemilik usia 35–60): "Perkiraan harga [sayur]" / "untuk bulan [bulan]", harga/kg,
  "Naik/Turun n% dari [bulan terakhir]", dan "Perkiraan uang masuk Rp …" bila data panen cukup; diketuk membuka M31 (tab sayur itu). Ikon lonceng ke M16, ikon profil ke M15.
- **Catat Panen (M05–M08):** pilih sayur aktif (ubin **Tambah sayur** di akhir daftar membuka M13; sayur baru langsung terpilih) → isi tanggal panen (default hari ini) dan berat kg (**tanpa pengepul**; panen langsung masuk ke stok)
  → periksa → simpan dengan status *Di Stok*. Setelah tersimpan: Kembali ke Beranda atau Catat Panen Lagi.
- **Catat Pengambilan (M09, 18 Des 2026):** dibuka dari Beranda, Stok (M33), Riwayat/Detail, atau pemberitahuan. Isi nama pengepul (opsional; ada
  pilihan cepat dari nama yang pernah dicatat), tanggal diambil (terisi tanggal panen, tidak melewati hari ini), berat yang diambil (terisi
  seluruh sisa stok; maksimal sisa stok) dan harga per kg; total dihitung otomatis. Satu panen boleh diambil beberapa kali oleh pengepul
  berbeda dengan harga berbeda. Data contoh: Pak Dadang, 118 kg, Rp 5.200 (seperti Figma).
- **Catat Pembayaran (M10/M14):** per **pengambilan** (judul: sayur · pengepul); tanggal uang diterima, pilihan **Lunas semua** atau **Sebagian dulu**, jumlah (maksimal sisa tagihan),
  pratinjau status setelah disimpan. Setelah tersimpan bisa melihat & mencetak nota (M28) dan membagikannya ke WhatsApp lewat lembar bagikan.
- **Riwayat (M03):** semua catatan dengan saringan Semua / Belum dijual / Belum lunas / Lunas (dengan jumlah), ikon cari ke M17.
- **Detail Transaksi (M04):** status, sisa tagihan, bilah % dibayar, tombol Catat Pembayaran, linimasa "Perjalanan transaksi"
  (panen dicatat → tiap pengambilan → pembayarannya), tombol Catat Pembayaran per pengambilan yang belum lunas, **Catat Pengambilan**
  bila masih ada stok, dan akses Ubah Data (M18).
- **Ubah Data (M18):** ubah tanggal/berat panen (berat tidak boleh di bawah total yang sudah diambil) dan tiap pengambilan (pengepul, tanggal, berat, harga).
- **Stok Sayur (M33, 18 Des 2026):** total sisa stok (kg) dan rincian per sayur, satu kartu per panen yang masih berstok (paling lama di atas,
  menampilkan "sudah diambil n kg"), ketuk membuka M09; tombol Catat panen baru. Stok kosong: "Stok kosong".
- **Cari (M17):** cari catatan menurut nama sayur atau nama pengepul/pembeli, bisa digabung dengan saringan status
  (Semua / Belum dijual / Belum lunas / Lunas); menampilkan jumlah catatan ditemukan.
- **Laporan (M11, dirancang ulang 20 Des 2026):** periode Bulan ini / Bulan lalu / Pilih tanggal (M24); lalu (1) kartu **Ringkasan periode ini**: 3–4 kalimat bahasa
  sehari-hari dari `kalimatRingkasan` (mis. "Pada periode ini pengepul mengambil 375 kg sayur. Uang yang sudah diterima Rp 1.491.000. Masih ada Rp 534.000 yang belum dibayar
  oleh 2 pengepul. Sayur paling banyak diambil: Sawi."); (2) kartu angka utama: **Uang sudah diterima** (besar), **Belum dibayar**, **Masih di stok**; (3) kartu
  **Rincian per sayur** yang tertutup dulu dan dibuka dengan diketuk (diambil pengepul, nilai pengambilan, harga rata-rata, hasil panen, batang per sayur);
  (4) tombol **Unduh Laporan** (membuka Cetak & Unduh, di sana pilih PDF/Excel) dan **Rekap per Sayur**; (5) kartu **Piutang Pengepul** (total + jumlah pengepul, membuka M32) di bagian paling bawah.
  Catatan "Keuntungan belum bisa dihitung…" dan tombol Unduh Excel terpisah sudah dihapus dari layar ini.
- **Piutang Pengepul (M32, 18 Des 2026):** kartu total "Total belum dibayar" (jumlah pengepul dan catatan), lalu satu kartu per pengepul
  urut sisa utang terbesar: nama, "n catatan belum lunas", "sejak [tanggal jual tertua yang belum lunas]", sisa utang. Diketuk membuka
  rincian pengepul: sisa total, lalu satu kartu per catatan belum lunas (sayur, tanggal jual, status, tagihan, sudah dibayar, sisa);
  mengetuk catatan membuka Catat Pembayaran (M10). Bila tidak ada utang: "Semua pengepul sudah lunas" (rincian: "Sudah lunas semua").
- **Rekap per Sayur (M20):** "Hal penting" (paling banyak diambil, harga rata-rata tertinggi [hanya sayur yang diambil], paling banyak belum dibayar [sampai hari ini]) dan rincian
  tiap sayur (panen, diambil pengepul, nilai pengambilan, harga rata-rata, belum dibayar, masih di stok; dua yang terakhir keadaan sampai hari ini, tertulis satu baris
  keterangan di atas kartu); tombol Unduh Tabel (Excel).
- **Prakiraan Harga (M31, 3 Des 2026):** dibuka dengan mengetuk kartu prakiraan hijau di Beranda (langsung ke tab sayur di kartu).
  Chip **Semua** + satu chip per komoditas aktif (kini semua tampil, juga yang datanya belum cukup). Tab Semua: satu baris per sayur
  (bulan yang diramal, harga/kg, Naik/Turun n% dari bulan terakhir); sayur yang belum siap menampilkan "Prakiraan belum tersedia" + alasannya.
  Tab sayur: kartu **Kesiapan data** (indikator `ProgresBulan`: lingkaran per bulan yang dibutuhkan + "n/2 bulan", satu keterangan pendek, dan jumlah catatan yang dilewati karena tidak valid), lalu kartu hijau
  "Perkiraan harga [sayur] untuk bulan [bulan]", grafik dengan titik prakiraan, dan rincian (perkiraan panen, **potensi penjualan bruto**,
  metode, perbandingan MAE/MAPE tiap metode).
- **Riwayat Harga (M19):** pilih sayur, grafik harga per kg maksimal 6 bulan, catatan harga per bulan, grafik diberi titik prakiraan putus-putus (label bulan bertanda `*`),
  kartu **Prakiraan** bulan berjalan (harga, % perubahan, **perkiraan panen kg**, **potensi penjualan bruto** = harga × panen
  bila data panen ≥ 2 bulan, metode, jumlah periode uji, MAE/MAPE). Harga bulan berjalan diberi label "sementara" dan tidak dipakai model.
- **Cetak & Unduh (M25–M27):** pilih jenis dokumen (Laporan Penjualan, Rekap per Sayur, Riwayat Harga, **Piutang Pengepul**), format PDF/Excel, periode (untuk Piutang diganti kotak "Posisi: Per [hari ini]", tidak bisa diubah); pratinjau; Cetak / Unduh PDF / Bagikan;
  layar berhasil menampilkan nama file, ukuran, jumlah halaman, tombol Buka File.
- **Komoditas (M12/M13/M21/M29):** daftar sayur dengan status aktif/nonaktif, tambah, ubah (nama, satuan, aktif), saring aktif/nonaktif.
  Mengganti nama sayur ikut mengganti nama di semua catatan lamanya.
- **Akun (M15):** nama pengguna, Ubah Kata Sandi (M23), Pengaturan (M30), bantuan ("Cara memakai aplikasi", "Hubungi lewat WhatsApp",
  "Tentang aplikasi"), Keluar dari Akun.

## 7. Data dan aturan bisnis

**Tabel SQLite (versi 5):**
`komoditas(nama PK, aktif, satuan, harga_acuan, diubah)`,
`transaksi(id PK, nomor, komoditas, tanggal_panen, berat_panen_kg, diubah)` (kolom lama `tanggal_jual`, `berat_terjual_kg`, `harga_per_kg`, `pembeli`
masih ada di database yang diupgrade tetapi tidak dipakai lagi),
`pengambilan(id PK, transaksi_id FK cascade, pengepul, tanggal, berat_kg, harga_per_kg)`,
`pembayaran(id, transaksi_id FK cascade, pengambilan_id, tanggal, jumlah, kode)`, `sinkron_dasar(transaksi_id PK, json)`,
`pengaturan(kunci PK, nilai)`, `notif_dibaca(id PK)`, `akun(id = 1, nama_pengguna, garam, hash_sandi)`.
Tanggal disimpan dalam milidetik. File database: `maju_tani.db`. Versi 3 menambah kolom `diubah` (waktu terakhir diubah,
0 = belum pernah diubah di HP itu) untuk sinkronisasi. Versi 4 menambah tabel `pengambilan` dan kolom `pembayaran.pengambilan_id`;
migrasi otomatis: catatan yang sudah dijual menjadi satu pengambilan berid `p<id catatan>` dan pembayarannya menempel ke situ.
Versi 5 (20 Des 2026) menambah kolom `pembayaran.kode` (id tetap tiap pembayaran, teks) dan tabel `sinkron_dasar` (salinan JSON terakhir yang tersinkron per catatan panen,
pembanding saat menggabung). Upgrade hanya menambah; `kode` pembayaran lama diisi dengan id tetap `lama:<id pengambilan>:<tanggal ms>:<jumlah>:<nomor kembar>`.

- Satu catatan = satu kali panen (masuk stok). Pengepul, harga, dan tagihan baru ada saat ada **pengambilan** (`Pengambilan`: id, pengepul, tanggal, berat, harga, daftar pembayaran). Nomor otomatis `PJ-001`, `PJ-002`, … (angka terbesar + 1).
  Id catatan baru `t<mikrodetik>` supaya unik antar-HP (catatan lama tetap `t1`, `t2`, …).
- **Status dihitung, tidak disimpan:**
  - belum ada pengambilan → *Di Stok* (enum `menungguPenjualan`)
  - ada pengambilan, belum ada pembayaran → *Menunggu Pembayaran*
  - masih ada sisa tagihan → *Dibayar Sebagian*
  - sisa 0 → *Lunas*
- Urutan tampil: belum dijual, belum dibayar, dibayar sebagian, lalu lunas; dalam status yang sama, terbaru dulu.
- Sisa stok panen = berat panen − jumlah berat semua pengambilan (`Transaksi.stokKg`); pengambilan tidak boleh melebihi sisa stok.
- Tagihan satu pengambilan = berat × harga per kg; total penjualan panen = jumlah semua pengambilan. Pembayaran menempel ke pengambilan, boleh dicicil, maksimal sebesar sisa tagihan pengambilan itu. Getter lama `Transaksi.pembeli/tanggalJual/beratTerjualKg/hargaPerKg/pembayaran` kini ringkasan dari semua pengambilan.
- **Pembayaran punya id** (`Pembayaran.id`, dibuat acak saat dicatat: `Pembayaran.baru`). Pembayaran lama tanpa id (data lama di SQLite dan di JSON server) diberi id tetap dari isinya
  (`Pembayaran.dariLama`: id pengambilan, tanggal, jumlah, nomor urut di antara yang kembar), jadi dua HP yang membaca data lama yang sama mendapat id yang sama dan dua pembayaran yang kembar tetap dua.
- **Sisa dan stok tidak pernah negatif:** `Pengambilan.sisa` dan `Transaksi.stokKg` dibatasi minimal 0; selisihnya ada di `Pengambilan.kelebihanBayar` dan `Transaksi.kelebihanAmbilKg`
  (`Transaksi.perluDiperiksa`). Data tidak dibuang; Detail Transaksi menampilkan tanda "Pembayaran lebih … Mungkin tercatat dua kali, mohon periksa." `Transaksi.sisaTagihan` = jumlah `sisa` tiap pengambilan.
- Waktu kejadian = tanggal yang dipilih + jam saat menyimpan.
- **Akun:** dengan server banyak akun, masing-masing datanya sendiri; tanpa server satu akun per HP; kata sandi minimal 8 karakter dan mengandung angka (aturan aplikasi; server minimal 8).
- **Piutang pengepul** (`lib/data/piutang.dart`): dihitung **per pengambilan** (`Tagihan` = panen + pengambilan) yang masih ada sisanya.
  Sisa = berat × harga per kg − pembayaran pengambilan itu. Dikelompokkan menurut nama pengepul pengambilan
  (spasi tepi dibuang, huruf besar/kecil sama); kosong/null/"Tanpa nama" masuk grup "Tanpa nama". Nama tampil mengikuti
  penulisan pengambilan terbaru. Urut sisa terbesar, bila sama yang tertuanya lebih lama dulu. Pengambilan dalam satu pengepul urut
  tanggal ambil tertua dulu. Tanpa batas periode (sama seperti "Belum dibayar" di Beranda).
- **Periode ringkasan** Beranda/Laporan default: tanggal 1 bulan ini s.d. hari ini.
  - "Uang masuk" / "Uang sudah diterima" dihitung dari **tanggal pembayaran** di periode itu.
  - "Diambil pengepul" dan nilainya (Laporan, Rekap, dokumen) dihitung dari **tanggal pengambilan** di periode itu; "Hasil panen" dari **tanggal panen**.
  - "Belum dibayar" = semua sisa tagihan, tanpa batas periode, dan **sama dengan total Piutang Pengepul (M32)**; "Masih di stok" = stok saat ini.
  - Hitungannya di `RingkasanPeriode.hitung` (`lib/models/ringkasan.dart`); kalimat ringkasan di `kalimatRingkasan` (`lib/data/kalimat_laporan.dart`), bisa dites tanpa widget.
    Aturan kalimat: tanpa data → "Belum ada pengambilan atau pembayaran…"; satu pengepul belum lunas disebut namanya, banyak → "oleh n pengepul"; tanpa utang → "Semua pengepul sudah lunas.";
    satu sayur → "Sayur yang diambil: X.", lebih dari satu → "Sayur paling banyak diambil: X."; tidak ada kalimat yang menebak.
- **Komoditas awal:** Sawi, Bayam, Kangkung, Selada, Daun Bawang. Nonaktif = tidak muncul di Catat Panen.
  `harga_acuan` dipakai sebagai harga terakhir bila sayur belum pernah terjual.

## 7a. Server Supabase (sejak 30 Nov 2026)

- **Proyek:** `mitra-maju-tani` di akun Supabase Dendi. URL & kunci publishable ada di `.env`.
- **Akun pemilik (dibuat Dendi):** tabel `owner_profiles(id int PK identity, user_id uuid FK auth.users unik, username unik, created_at)`
  dan Edge Function `register-owner` (boleh banyak akun sejak 9 Des 2026; 409 "Nama pengguna sudah dipakai" bila nama ada) serta
  `login-owner`. Akun yang ada per 9 Des 2026: `dendi`.
  Nama pengguna dipetakan ke email internal `<username>@owner.mitramajutani.invalid` di Supabase Auth.
  `register-owner` sempat error (variabel `secretKey`/`publishableKey` dideklarasikan dua kali, `secretKeys` tidak ada);
  diperbaiki dan di-deploy ulang 30 Nov 2026 (membaca `SUPABASE_SECRET_KEYS`/`SUPABASE_PUBLISHABLE_KEYS`).
- **Tabel data (dibuat 30 Nov 2026, `supabase/schema.sql`):**
  `komoditas(owner_id, nama, aktif, satuan, harga_acuan, urutan, diubah; PK owner_id+nama)`,
  `transaksi(owner_id, id, nomor, komoditas, tanggal_panen, berat_panen_kg, tanggal_jual, berat_terjual_kg, harga_per_kg,
  pembeli, pembayaran jsonb [{tanggal, jumlah}], pengambilan jsonb, diubah; PK owner_id+id)`. `owner_id` default `auth.uid()`.
  Kolom `pengambilan` (jsonb `[{id, pengepul, tanggal, berat_kg, harga_per_kg, pembayaran:[…]}]`) ditambahkan di `schema.sql`
  (`alter table … add column if not exists`) dan **sudah dijalankan di server pada 18 Des 2026** (oleh pemilik, di SQL Editor);
  aplikasi tetap mengisi kolom ringkasan lama dan membaca baris lama (pengambilan kosong + `tanggal_jual` terisi) sebagai satu pengambilan.
  RLS: hanya akun yang login, hanya barisnya sendiri. Anon tidak punya akses.
- **Login di aplikasi:** langsung `auth.signInWithPassword` dengan email internal di atas (sama dengan yang dilakukan
  `login-owner`); Buat Akun memanggil `register-owner` lalu masuk. Sesi Supabase disimpan oleh `supabase_flutter`.
  Setelah berhasil, hash kata sandi juga disimpan di HP sehingga **tanpa internet** masih bisa masuk dengan akun terakhir.
  Ubah kata sandi perlu internet (sandi lama diperiksa di server, lalu `updateUser`).
- **Layar Masuk:** dengan server, mode awal "Masuk" dan pilihan "Belum punya akun? Buat akun" selalu tampil (akun server
  bisa belum ada walau HP punya akun lokal lama). Tanpa server, perilaku lama (Buat Akun hanya saat HP belum punya akun).
- **Ganti akun di HP yang sama:** saat Keluar, data dikirim dulu ke server lalu sesi server ditutup (Masuk berikutnya
  menunggu proses ini). Bila yang masuk/buat akun berbeda dari akun terakhir di HP, catatan, komoditas (kembali ke bawaan),
  notifikasi dibaca, dan draft di HP dihapus (`Penyimpanan.kosongkanData`), lalu data akun baru diunduh dari server.
- **Sinkronisasi (`AppStore.sinkronkan`):** SQLite tetap sumber utama (aplikasi tetap jalan tanpa internet).
  Dijalankan saat aplikasi dibuka, setelah masuk/buat akun, dan 2 detik setelah ada perubahan data.
  **Komoditas:** per baris, versi dengan `diubah` terbaru yang dipakai; yang hanya ada di satu sisi disalin.
  **Catatan panen: digabung, bukan ditimpa** (sejak 20 Des 2026, untuk satu akun di dua HP; `lib/data/gabung.dart`, dipanggil di `AppStore._sinkronSekali`):
  - Pengambilan dan pembayaran: gabungan menurut **id** dari kedua sisi (aplikasi tidak punya hapus, jadi yang ada di satu sisi berarti tambahan baru).
  - Field (sayur, tanggal panen, berat panen; pada pengambilan: pengepul, tanggal, berat, harga): dibandingkan dengan salinan terakhir yang tersinkron (`sinkron_dasar`).
    Bila hanya satu sisi yang berubah dari salinan itu, perubahannya dipakai. Bila kedua sisi mengubah field yang sama menjadi isi berbeda, atau belum ada salinan, dipakai sisi yang `diubah`-nya lebih baru (sama → server).
  - Waktu `diubah` hasil gabungan = yang terbaru dari kedua sisi (bukan jam sinkron), supaya menyinkron tidak mengalahkan edit yang lebih baru di HP lain.
  - Hasilnya diurutkan tetap dan baris yang isinya sudah sama dilewati, jadi menyinkron berulang tidak mengubah apa pun. Server dan skema tidak diubah: `id` pembayaran hanya tambahan di dalam JSON `pembayaran`; baris lama tanpa `id` tetap terbaca.
  HP baru: komoditas bawaan (`diubah` 0) diganti versi server. Ganti nama komoditas dicatat di pengaturan
  `ganti_nama_tertunda` dan dikirim ke server sebelum data lain. Galat sinkronisasi hanya dicatat ke log.

## 8. Prakiraan harga, panen, dan potensi penjualan (inti "prediksi tren")

Diganti dengan versi teman pemilik pada 19 Des 2026 (patch `maju-tani-forecasting`); uraian lengkap ada di `README.md` bagian 7.

- **Data harga** (`RiwayatPrakiraan.harga`): tiap **pengambilan** dihitung pada bulan **tanggal pengambilannya sendiri**; harga bulanan =
  Σ(kg × harga) ÷ Σ kg. Pelunasan tidak memengaruhi harga. Pengambilan dengan berat/harga ≤ 0, atau tanggal di luar rentang tanggal panen
  s.d. hari ini, dilewati dari analitik saja (catatan asli tetap); jumlahnya ditampilkan di kartu "Kesiapan data".
- **Target** = bulan kalender berjalan (`AppStore.targetPrakiraan`). Model hanya memakai maksimal 6 **bulan lengkap berurutan** tepat sebelum
  target (`RiwayatPrakiraan.berurutan`): bulan tanpa catatan memutus rangkaian dan tidak diisi nol. Harga bulan berjalan tampil sebagai
  "sementara" dan tidak ikut melatih model. Prakiraan panen memakai aturan rangkaian yang sama untuk bulan target yang sama.
- **Metode** (`lib/data/prakiraan.dart`): Naive (ŷ = yₙ, pembanding), rata-rata bergerak 3 bulan, pemulusan eksponensial (α = 0,5),
  tren linear. Hasil dibatasi 80%–120% dari nilai terendah–tertinggi data latih (pembatas heuristik; berlaku juga di uji mundur).
- **Pemilihan:** uji mundur *expanding window* satu bulan ke depan (minimal 2 periode uji; semua metode di periode yang sama); dipilih
  **MAE terkecil**, seri → Naive. MAPE dilaporkan (aktual 0 masuk MAE, tidak masuk MAPE). Tidak ada lagi label keandalan Tinggi/Cukup/Rendah;
  kartu menampilkan jumlah bulan uji dan MAE/MAPE tiap metode.
- **Aturan data (bulan lengkap berurutan):** 0–1 → belum siap (status dijelaskan, riwayat tetap tampil); 2–3 → estimasi rata-rata tanpa
  metrik; 4–6 → metode MAE terkecil + metrik. `AppStore.jumlahBulanPrakiraan` memberi jumlah bulan lengkap untuk indikator kesiapan.
- **Potensi penjualan bruto** = prakiraan harga × prakiraan panen, dengan asumsi semua panen terjual (bukan laba atau kas pasti); dihitung di
  kartu, tidak disimpan. Muncul bila kedua prakiraan tersedia.
- **Contoh di simulator (data contoh 5 Nov 2026):** Sawi Mei–Okt, prakiraan Nov **Rp 5.000/kg (Naive)**, MAE Rp 225, MAPE ±4,83% dari 4 periode uji.
- **Perubahan lain di patch:** `catatPengambilan` menolak harga ≤ 0; Beranda memilih sayur yang prakiraannya siap lebih dulu; grafik harga
  hanya digambar bila ≥ 2 bulan berurutan; label bulan grafik memakai `Wrap`.
- **Batasan:** hanya dari data historis transaksi sendiri; tidak memperhitungkan harga pasar, cuaca, musim, atau permintaan; galat uji mundur
  dipakai untuk memilih metode sehingga bukan evaluasi independen. Hasil prakiraan tidak muncul bila data belum 2 bulan lengkap berurutan.

## 9. Notifikasi, pengaturan, dan dokumen

- **Notifikasi (M16)** dibuat dari data, bukan dari server:
  - catatan belum dijual ("… belum ada harga jual · n hari lalu")
  - catatan belum dibayar ("… Rp … belum dibayar · sudah n hari")
  - pembayaran masuk dalam 3 hari terakhir (otomatis dianggap sudah dibaca)
  Status dibaca disimpan di tabel `notif_dibaca`.
- **Pengaturan (M30):**
  - Ukuran huruf: Sedang 0,9 / **Besar 1,0 (default, = Figma)** / Sangat Besar 1,15.
  - Ukuran tampilan: Kecil 0,8 / **Sedang 0,88 (default)** / Normal 1,0 (= Figma).
  - Cadangkan data: mengirim salinan file database lewat lembar bagikan (simpan ke Files/Drive atau kirim ke HP lain),
    lalu mencatat tanggal terakhir dicadangkan.
- **Dokumen:** jenis Laporan Penjualan, Rekap per Sayur, Riwayat Harga, **Piutang Pengepul**; format PDF atau Excel.
  Laporan Penjualan dan Rekap per Sayur memuat kalimat ringkasan (`kalimatRingkasan`) di atas tabel dan ringkasan "Nilai pengambilan / Uang sudah diterima / Belum dibayar (sampai hari ini)".
  Nama file contoh `Laporan-Penjualan-Nov-2026.pdf`.
  **Piutang Pengepul** (`TabelDokumen.piutang`, 20 Des 2026) adalah jenis tersendiri karena isinya posisi saat dicetak, bukan isi suatu periode: kolom Pengepul /
  Belum lunas (jumlah pengambilan) / Sisa utang / Sejak (tanggal ambil tertua), satu baris per pengepul urut sisa terbesar (sama dengan layar M32, datanya
  dari `AppStore.piutangPengepul` = `Piutang.hitung`, tanpa hitung ulang), ditutup baris **Total piutang**. Kepala dokumen "per [tanggal cetak]" (Excel: "Posisi per …"),
  nama file memuat tanggal cetak (`Piutang-Pengepul-5-Nov-2026.pdf`). Bila tidak ada utang: tanpa total, tertulis "Semua pengepul sudah lunas."
  Pengambilan tanpa nama tergabung di "Tanpa nama". Pratinjau, PDF, dan Excel memakai satu `TabelDokumen`, jadi isinya sama. Dibagikan lewat lembar bagikan sistem (di browser = diunduh).
  Nota pembayaran (M28) bisa dibagikan ke WhatsApp.

## 10. Menjalankan aplikasi

Selalu dari folder `~/Developer/maju-tani`:

```bash
cd ~/Developer/maju-tani
export PATH="$HOME/Developer/flutter/bin:$PATH"
flutter pub get
```

**Agar tersambung ke Supabase, tambahkan `--dart-define-from-file=.env`** di setiap `flutter run`/`flutter build`.
Tanpa itu aplikasi berjalan lokal saja.

**Simulator iPhone**

```bash
xcrun simctl boot "iPhone 18 Pro"
open -a "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app"
flutter run -d "iPhone 18 Pro" --dart-define-from-file=.env
```

**Browser (Brave, karena Chrome tidak terpasang)**

```bash
export CHROME_EXECUTABLE="/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"
flutter run -d chrome --dart-define-from-file=.env
```

Atau `flutter run -d web-server --web-port 8080` lalu buka http://localhost:8080.

**iPhone asli:** perlu Apple ID di Xcode (Signing & Capabilities), Mode Pengembang di iPhone, lalu `flutter run -d <id-iPhone>`
atau `flutter run --release -d <id-iPhone>`. Detail di README bagian 4.

**APK Android** (dipasang manual, tanpa Play Store):

```bash
flutter build apk --release --dart-define-from-file=.env
```

Hasil: `build/app/outputs/flutter-apk/app-release.apk` (±68 MB, semua jenis prosesor). Versi kecil per prosesor:
`flutter build apk --release --split-per-abi --dart-define-from-file=.env` → `app-arm64-v8a-release.apk` (±24 MB, untuk
hampir semua HP Android sekarang), `app-armeabi-v7a-release.apk` (HP lama), `app-x86_64-release.apk` (emulator).
Folder `build/` ditimpa tiap build dan boleh dihapus kapan saja (isinya hasil kompilasi, ±5 GB bila dibiarkan). Salinan APK yang ingin disimpan ada di `apk/` (diabaikan git),
mis. `apk/maju-tani-20-des-2026-arm64.apk`.
Paket `com.majutani.maju_tani`, label "Maju Tani", versi 1.0.0 (1), minSdk 24 (Android 7). Ditandatangani **kunci debug**
laptop ini (`CN=Android Debug`); APK dari laptop lain tidak bisa dipasang menimpa versi ini.

Saat `flutter run` berjalan: `r` hot reload, `R` hot restart, `q` berhenti.

## 11. Kualitas kode dan test

- **18 Des 2026 (setelah model stok):** `flutter analyze` bersih; `flutter test` lulus semua (112 test).
- **19 Des 2026 (setelah patch prakiraan):** `flutter analyze` bersih; `flutter test` lulus semua (116 test).
- **20 Des 2026 (setelah penggabungan data dua HP):** `flutter analyze` bersih; `flutter test` lulus semua (155 test).
- **20 Des 2026 (setelah Laporan dirancang ulang):** `flutter analyze` bersih; `flutter test` lulus semua (137 test).
- **18 Des 2026 (setelah ringan di HP):** `flutter analyze` → *No issues found*; `flutter test` → **102 test lulus** semua.
- 18 Des 2026 (setelah Piutang Pengepul): 98 test lulus.
- 3 Des 2026 (setelah prakiraan panen/pendapatan): 82 test lulus.
- 30 Nov 2026 (setelah sambung Supabase): 70 test lulus.
- File test: `beranda_layout`, `catat_panen`, `database`, `dokumen`, `input`, `laporan_komoditas`, `layar_tambahan`, `masuk_layout`,
  `penjualan_pembayaran`, `perbaikan_bug`, `performa`, `piutang`, `prakiraan`, `riwayat_detail`, `sinkron`, `splash`, `stok_pengambilan`, `widget` (+ `figma_helper.dart`).
- Test layar memakai `AppStore()` dengan data contoh bertanggal tetap 5 Nov 2026 agar posisi teks bisa dibandingkan dengan Figma.
- Render satu layar ke PNG:
  `flutter test test_pratinjau/pratinjau_test.dart --dart-define=RUTE=/beranda --dart-define=KELUAR=/tmp/beranda.png`

## 12. Masalah yang pernah muncul dan solusinya

| Masalah | Penyebab | Solusi |
|---|---|---|
| Aplikasi di simulator layar hitam saat ikon diketuk | Build debug Flutter di iOS hanya jalan lewat tooling | Selalu buka lewat `flutter run` (atau pakai `--release` di iPhone asli) |
| `flutter: command not found` | Flutter belum di PATH | `export PATH="$HOME/Developer/flutter/bin:$PATH"` (taruh di `~/.zshrc` agar permanen) |
| VS Code: "Could not find a Flutter SDK" | Ekstensi Dart belum tahu lokasi SDK | Klik **Locate SDK** → pilih `~/Developer/flutter` |
| `flutter run -d chrome` gagal / Chrome tidak ditemukan | Google Chrome tidak terpasang | Set `CHROME_EXECUTABLE` ke Brave, atau pakai `-d web-server` |
| "The Dart compiler exited unexpectedly" saat `flutter run -d chrome` (30 Nov 2026) | Belum diketahui; terjadi saat dijalankan dari folder clone `Untitled` dengan SDK yang belum dikenali VS Code | Jalankan ulang dari `~/Developer/maju-tani` setelah PATH benar; bila berulang, kirim log lengkapnya |
| File baru (`readAI.md`, `CLAUDE.md`, `screenshots/`) tidak terlihat di VS Code | VS Code membuka clone kedua `~/Developer/Untitled`, sedangkan file itu belum di-push | Buka `~/Developer/maju-tani` (File → Open Folder); hapus clone `Untitled` |
| Halaman web masih putih saat pertama dibuka | Kompilasi web pertama lama | Tunggu pesan "is being served at", lalu muat ulang sekali |
| Data di simulator, browser, dan HP berbeda | Dijalankan tanpa `--dart-define-from-file=.env` (lokal saja), atau belum masuk dengan akun server | Jalankan dengan `.env`, lalu masuk dengan akun pemilik yang sama |
| "Could not resolve host …supabase.co" (30 Nov 2026) | Proyek Supabase sempat di-pause; setelah Restore, router masih menyimpan DNS lama | Restore di Dashboard, tunggu beberapa menit, matikan-nyalakan WiFi |
| Login/daftar gagal di APK, data tidak masuk Supabase (9 Des 2026) | Proyek Supabase gratis otomatis di-pause setelah ±1 minggu tidak dipakai (alamat jadi NXDOMAIN di semua DNS) | Restore di Dashboard; di HP keluar lalu masuk lagi dengan akun pemilik server agar sinkronisasi jalan |
| Build gagal: `dart:typed_data`, `Locale`, `FontWeight` tidak ditemukan (9 Des 2026) | File di cache Flutter SDK (`bin/cache/pkg/sky_engine`) dan font proyek `assets/fonts/*.ttf` terhapus 4 Des 2026 (penyebab di luar proyek) | `git restore assets/fonts`; di `~/Developer/flutter`: `git restore .`, `rm -rf bin/cache`, `flutter precache --android` |
| APK release tidak punya izin internet (30 Nov 2026) | Template Flutter hanya menaruh `INTERNET` di manifest debug/profile | Ditambahkan di `android/app/src/main/AndroidManifest.xml` |
| `register-owner` gagal (30 Nov 2026) | Deklarasi variabel dobel di kode fungsi | Diperbaiki & di-deploy ulang |
| Dialog iOS "Save Password?" muncul setelah masuk | Fitur iOS, bukan dari aplikasi | Pilih "Not Now"; jangan ikut di screenshot |
| Signing iPhone asli gagal (`No Accounts`, `No profiles…`, `Failed to register bundle identifier`) | Apple ID/Team/Bundle ID | Lihat tabel "Masalah umum" di README bagian 4 |
| Akun Apple gratis: aplikasi tidak terbuka setelah 7 hari | Batas profil gratis | Pasang ulang dengan `flutter run` |

## 13. Keterbatasan dan hal yang perlu diperhatikan

- **Lupa Kata Sandi (M22) masih tampilan prototype:** isian nomor HP dan kode (terisi contoh), tombol "Kirim Kode" hanya kembali ke Masuk.
  Kata sandi belum bisa diatur ulang dari aplikasi; pengguna diarahkan menghubungi tim pengembang (atur ulang di Supabase Auth).
- Banyak akun hanya berarti data terpisah per akun; belum ada data bersama antar-akun atau peran (pemilik/karyawan).
  Pemilik dan anak bisa memakai **satu akun di dua HP** (Opsi A di `docs/analisis-data-bersama.md`): catatan digabung saat sinkronisasi, bukan ditimpa (lihat 7a).
- Ganti akun saat offline: catatan akun lama yang belum terkirim ke server hilang dari HP saat akun lain masuk.
- **Dua HP, satu akun (sisa risiko setelah penggabungan 20 Des 2026):**
  - Pengambilan dan pembayaran dari dua HP tidak saling menghapus. Hanya bila dua HP **mengubah field yang sama** (mis. berat panen yang sama) menjadi isi berbeda, yang `diubah`-nya lebih baru menang dan yang lain hilang.
  - Jam HP dipakai untuk menentukan "lebih baru" dalam kasus itu; jam yang berbeda jauh bisa memilih yang salah.
  - Dua orang yang mencatat hal fisik yang sama (pembayaran atau pengambilan yang sama) menghasilkan dua catatan; aplikasi tidak menebak dan tidak membuang, hanya menandai (kelebihan bayar/ambil) di Detail Transaksi.
  - Penghapusan tidak disinkronkan (aplikasi memang tidak punya hapus catatan/komoditas); ini yang membuat penggabungan aman.
  - Sinkronisasi tidak real-time: perubahan HP lain baru terlihat setelah sinkron (buka aplikasi atau 2 detik setelah ada perubahan di HP itu). Komoditas tetap "yang terbaru menang" per baris.
  - Semua HP harus memakai versi aplikasi baru. PWA atau APK lama yang masih terpakai menulis pembayaran tanpa id dan bisa membuat pembayaran terhitung ganda di HP lain.
  - Cara pakai aman: satu akun untuk berdua; jangan mengedit panen yang sama pada saat bersamaan; sinkron dulu (buka aplikasi dengan internet) sebelum mulai mencatat; periksa tanda "mohon periksa" di Detail Transaksi.
- Akun lokal lama (mis. `azkaazkiyaa` di simulator) tidak ada di server; setelah masuk dengan akun server, data HP itu ikut
  terkirim ke akun server tersebut.
- Belum ada tanda di layar apakah data sudah tersinkron.
- Laporan memakai tanggal kejadian masing-masing: pengambilan menurut tanggal ambil, uang menurut tanggal bayar, hasil panen menurut tanggal panen. "Belum dibayar" dan
  "Masih di stok" selalu keadaan sampai hari ini (bukan per periode), jadi tidak berubah saat periode diganti.
- Prakiraan memakai rata-rata bulanan **berbobot kg** per tanggal pengambilan, hanya dari bulan lengkap yang berurutan (bulan kosong memutus rangkaian, tidak dilewati).
- Excel tidak punya jumlah halaman; dokumen di browser diunduh, bukan dibuka lembar bagikan.
- `AppStore()` tanpa database = mode data contoh (dipakai test/pratinjau); tanggal "hari ini" di mode itu tetap 5 Nov 2026.

## 14. Belum tersedia

- Lupa kata sandi lewat SMS/WhatsApp (butuh layanan SMS di server).
- Indikator status sinkronisasi di layar.
- Mengembalikan (restore) data dari file cadangan.
- Pengingat harian "lengkapi harga".
- Nomor WhatsApp tim pengembang di menu Akun.
- APK belum pernah dicoba di HP Android asli/emulator (build terakhir 20 Des 2026 sore, memuat penggabungan data dua HP / SQLite versi 5; belum di-commit saat dibangun). Distribusi direncanakan lewat GitHub Releases/Google Drive.
- Ikon iOS (`ios/Runner/Assets.xcassets/AppIcon.appiconset`) masih logo Flutter bawaan.
- Keystore rilis sendiri (APK masih ditandatangani kunci debug laptop ini).

## 15. Dokumen capstone

- **Hasil Pengembangan Prototype** (`Hasil_Pengembangan_Prototype_3maung.pdf`, 11 halaman A4), dibuat 20 Nov 2026.
  Halaman judul, ringkasan + 8 fitur utama, 16 layar (2 per halaman) dengan keterangan, dan link Figma di halaman terakhir.
  File PDF sudah dipindahkan dari folder proyek oleh pemilik.
- Gambar dari 16 screenshot iOS Simulator di `screenshots/` (`01-splash` s.d. `16-laporan-berhasil`), semuanya dari aplikasi
  (tidak ada mockup), dengan data contoh 60 catatan sawi, bayam, kangkung, selada, daun bawang (Jun–Nov 2026) + 1 panen
  Bayam 85 kg yang dicatat lewat layar.
- Urutan layar: splash, masuk, beranda, catat panen (3 langkah + tersimpan), riwayat, detail transaksi, catat pembayaran,
  laporan, rekap per sayur, grafik & prakiraan harga, unduh laporan (atur, pratinjau, berhasil).
- Data contoh itu sudah dihapus dari simulator; database simulator dikembalikan ke data asli pemilik (akun `azkaazkiyaa`, 1 catatan).

## 16. Riwayat perubahan

Catatan terbaru di atas.

- **20 Des 2026**: APK dibangun ulang (`--split-per-abi`, `.env`) dari kode dengan penggabungan data dua HP; salinan arm64 di `apk/maju-tani-20-des-2026-arm64.apk` diganti. Tanpa perubahan kode.

- **20 Des 2026**: **Opsi A data bersama dikerjakan (disetujui pemilik): satu akun di dua HP, catatan digabung saat sinkronisasi.** `Pembayaran` punya `id` (pembayaran lama diberi id tetap dari isinya), SQLite versi 5
  (`pembayaran.kode`, tabel `sinkron_dasar`), `lib/data/gabung.dart` (`gabungkanTransaksi`, gabung tiga arah dengan salinan terakhir yang tersinkron), `AppStore._sinkronSekali` memakainya;
  `sisa` dan stok tidak pernah negatif dan Detail Transaksi menandai kelebihan bayar/ambil. Server dan skema Supabase tidak diubah. 18 test baru (`sinkron_test.dart`, `riwayat_detail_test.dart`); total 155 lulus.

- **20 Des 2026**: Folder `build/` dihapus (±5,4 GB) dan APK dibangun ulang (`--split-per-abi`, `.env`) dari kode terbaru; salinan arm64 disimpan di `apk/` (masuk `.gitignore`). Tanpa perubahan kode.

- **20 Des 2026**: **Laporan (M11) dan Rekap per Sayur (M20) dirancang ulang agar mudah dipahami** (disetujui pemilik): ringkasan 3–4 kalimat bahasa sehari-hari di atas Laporan,
  tiga angka besar (Uang sudah diterima, Belum dibayar, Masih di stok), rincian per sayur yang bisa dibuka, satu tombol Unduh Laporan. Dasar angka diseragamkan dengan Beranda dan
  Piutang (pengambilan menurut tanggal ambil, uang menurut tanggal bayar, belum dibayar dan stok sampai hari ini), sehingga "Belum dibayar" tidak lagi berbeda dengan M32.
  Model `Ringkasan` diganti `RingkasanPeriode` (`lib/models/ringkasan.dart`), kalimat di `lib/data/kalimat_laporan.dart`. Dokumen Laporan Penjualan dan Rekap per Sayur
  memakai angka dan istilah baru (Nilai pengambilan, Uang sudah diterima, Belum dibayar (sampai hari ini)) dan memuat kalimat ringkasan di bagian atas (PDF, Excel, pratinjau);
  baris Laporan Penjualan kini per pengambilan. Test: `ringkasan_laporan_test.dart` baru (10 + 1), test posisi M11/M20/M26 dan `dokumen_test.dart` disesuaikan (137 test). Tanpa perubahan skema.

- **20 Des 2026**: Menambah `docs/analisis-data-bersama.md` (analisis saja, tidak ada perubahan kode/skema): dua opsi data bersama pemilik dan anak, risiko (terutama sinkronisasi
  menimpa seluruh baris `transaksi` beserta pengambilan dan pembayarannya), perkiraan pekerjaan, cara uji, dan rekomendasi. Menunggu keputusan pemilik.

- **20 Des 2026**: **Piutang Pengepul masuk dokumen PDF/Excel** sebagai jenis dokumen keempat (`JenisDokumen.piutang`, `TabelDokumen.piutang`): tabel per pengepul + Total
  piutang, "per [tanggal cetak]" menggantikan periode (M25 menampilkan kotak "Posisi" tetap), nama file memakai tanggal cetak. `FileDokumen.perPeriode` dan
  `TabelDokumen.waktu/pesanKosong` ditambahkan. Dipilih jenis tersendiri, bukan bagian laporan, karena piutang tidak per periode. Posisi di M25 untuk bagian di bawah
  kartu jenis turun 77 px (test `layar_tambahan_test.dart` disesuaikan). 6 test baru di `dokumen_test.dart` (126 test). Tanpa perubahan skema.

- **20 Des 2026**: Teks panjang soal kesiapan data prakiraan diganti **indikator visual** `ProgresBulan` (dua lingkaran terisi centang sesuai jumlah
  bulan lengkap + "0/2 bulan") di kartu Beranda, kartu per sayur di tab Semua M31, dan kartu Kesiapan data. `statusPrakiraanHarga` dihapus,
  diganti `jumlahBulanPrakiraan`. Teks pengantar M31 menjadi satu baris. Test `database_test.dart` disesuaikan (117 test).

- **20 Des 2026**: **Grafik garis per pengambilan** untuk data bulanan yang belum cukup: `RiwayatPrakiraan.hargaPerPengambilan` (pengambilan valid, urut
  tanggal, maksimal 6 terakhir) dan `AppStore.hargaPerPengambilan(sayur)` diteruskan ke `KartuHarga(titik: …)` di Beranda, M19 dan M31. Bila ada ≥ 2
  pengambilan dan grafik bulanan belum bisa digambar, garis memakai harga tiap pengambilan dengan label tanggal ("5 Des"); data ini tidak masuk model
  prakiraan. Dengan 1 pengambilan tetap kartu ringkas di bawah. 3 test baru di `prakiraan_test.dart` (120 test). Tanpa perubahan skema.
- **20 Des 2026**: Kartu harga (`KartuHarga`) yang belum punya 2 bulan berurutan **tidak lagi menggambar grafik kosong**: hanya harga, `ProgresBulan`
  ("1/2 bulan") dan label bulan, jadi kartunya pendek dan tanpa kalimat. Grafik penuh (≥ 2 bulan berurutan) tidak berubah, kalimat
  "Harga bulan berjalan (sementara)" dihapus (label bulan tetap bertanda `~`; catatan lengkap ada di Riwayat Harga M19). Jarak bawah isi Beranda
  dilebarkan dari 94 ke 160 px supaya kartu terakhir tidak masuk ke area pudar di belakang nav bawah.

- **20 Des 2026**: Beranda mendapat kartu **"Prakiraan harga [sayur]: Belum tersedia"** (`KartuPrakiraanBelumSiap` di `kartu_prakiraan.dart`) yang tampil
  menggantikan kartu hijau bila prakiraan belum bisa dihitung (mis. belum ada pengambilan berharga). Isinya judul dan indikator bulan (`ProgresBulan`, "0/2 bulan", tanpa kalimat panjang; jumlahnya dari
  `AppStore.jumlahBulanPrakiraan`); diketuk membuka layar Prakiraan Harga (M31, tab Semua). Sebelumnya, akun dengan data sedikit tidak punya
  pintu masuk ke M31. Hanya tampil bila ada komoditas aktif. Test baru di `database_test.dart` (117 test lulus).

- **20 Des 2026**: Deploy otomatis Vercel dari GitHub terbukti jalan (build Flutter di server Vercel lewat `vercel.json` berhasil untuk push
  `3596451`); catatan "belum diuji" diperbarui.

- **19 Des 2026**: Fitur **prakiraan diganti dengan patch dari teman pemilik** (`maju-tani-forecasting.patch`, diterapkan bersih dengan `git apply`
  karena dasarnya sama dengan HEAD): `lib/data/riwayat_prakiraan.dart` baru (validasi + harga per tanggal pengambilan + rangkaian bulan
  lengkap), `prakiraan.dart` kini 4 metode dengan uji mundur expanding-window dan pemilihan **MAE** (Naive sebagai pembanding), target prakiraan
  = bulan berjalan, kartu "Kesiapan data", istilah "potensi penjualan bruto". Tanpa perubahan skema SQLite/Supabase. Penyesuaian saya:
  dua catatan gaya analyzer di `prakiraan.dart` dan `beranda_layout_test.dart` (prakiraan Sawi kini Rp 5.000, sama dengan harga grafik, jadi
  pencarian teks dibuat tidak ambigu). 116 test lulus (4 baru dari patch).

- **18 Des 2026**: **Blur latar dihapus total** untuk meringankan HP: pil nav bawah (`nav_bawah.dart`, putih 90%) dan bilah tombol bawah
  (`bilah_tombol.dart`, putih 92%) tidak lagi memakai `BackdropFilter`, sehingga tidak ada `BackdropFilter` sama sekali di aplikasi. `performa_test.dart`
  kini menjaga "tanpa blur latar". Build web WebAssembly (`flutter build web --release --wasm`) dicoba di lokal dan termuat normal, belum diukur di HP
  dan di-deploy ke Vercel pada hari yang sama (situs memuat `main.dart.wasm` + `skwasm.wasm`; browser tanpa WasmGC memakai cadangan `main.dart.js`).
  `vercel.json` di akar repo memasang Flutter 3.47.5, menjalankan `flutter build web --release --wasm` dengan `--dart-define` dari env Vercel, dan
  mengambil `build/web` sebagai keluaran. Push ke `main` membangun dan men-deploy ulang otomatis (diimpor dari GitHub). Terbukti 20 Des 2026: push
  commit `3596451` (patch prakiraan) menghasilkan status Vercel "success" dan situs live memuat teks baru ("Kesiapan data").

- **18 Des 2026**: **PWA tayang di Vercel milik pemilik** (tim `hei`, proyek `maju-tani`): https://maju-tani.vercel.app. Proyek ini diimpor langsung
  dari repo GitHub `mzkaa/maju-tani` (cabang `main`) dan dibangun di server Vercel memakai `vercel.json`; env `SUPABASE_URL` dan `SUPABASE_ANON_KEY`
  diisi pemilik di dashboard Vercel. Build pertama berhasil dan situs memuat layar Masuk. Deploy sebelumnya di akun Vercel lain
  (`mitra-maju-tani.vercel.app`) tidak dipakai lagi. Proyek Supabase `mitra-maju-tani` sempat **paused** (paket gratis menjeda proyek tak terpakai; DNS server tak ditemukan dan
  aplikasi menampilkan "Tidak tersambung ke internet"); dipulihkan lewat **Resume project** di dashboard. Akun server berasal dari "Buat akun"
  (akun lokal di simulator tidak otomatis ada di server).

- **18 Des 2026**: Animasi nav bawah: efek karet memantul (`elasticOut`, 800 ms) diganti tarikan halus (kurva `Cubic(0.25, 0.9, 0.3, 1.08)`, 420 ms,
  lewat ±3% lalu menetap, tanpa memantul berulang); efek ditekan juga tanpa memantul. Lebih ringan dan tenang di HP.

- **18 Des 2026**: **Model stok & pengambilan.** Panen kini masuk ke stok tanpa pengepul/harga (kolom pengepul dihapus dari Catat Panen M06/M07).
  Pengepul mengambil sebagian stok lewat **Catat Pengambilan (M09, menggantikan Lengkapi Penjualan)**: satu panen bisa punya banyak
  pengambilan (pengepul, berat, harga berbeda), pembayaran menempel ke pengambilan, Piutang Pengepul dihitung per pengambilan. Layar baru
  **Stok Sayur (M33)**; Beranda: menu cepat "Catat Pengambilan" (menggantikan "Lengkapi Harga"); status "Menunggu Penjualan" kini berlabel
  "Di Stok". Detail (M04) dan Ubah Data (M18) menampilkan/ mengubah tiap pengambilan; rute M10/M14/M28 memakai id pengambilan. **SQLite versi 4 (kini 5, lihat bagian 7)**
  (tabel `pengambilan`, migrasi otomatis dari data lama); sinkron server menyimpan `pengambilan` jsonb (kolom baru di `supabase/schema.sql`,
  dijalankan di server 18 Des 2026). Test baru `stok_pengambilan_test.dart`; test Figma M05–M09/M16/M18/M28 disesuaikan karena tata letak dan teks
  sengaja berubah.

- **18 Des 2026**: Catat Panen langkah 1 (M05) punya ubin **Tambah sayur** yang membuka form Tambah Komoditas (M13); setelah disimpan kembali
  ke M05 dengan sayur baru terpilih. Catatan biru di bawah daftar disesuaikan. Test baru di `catat_panen_test.dart`.

- **18 Des 2026**: `Gumpalan` (5 bulatan warna di latar) kini digambar dengan gradien radial yang mengikuti kurva blur Gaussian, bukan
  `MaskFilter.blur`; tampilan hampir sama, jauh lebih murah. 

- **18 Des 2026**: Revisi Tahap 5, **siap pameran**. Ikon aplikasi (Android `mipmap-*`, web `icons/*`, `favicon.png`) diganti ikon tunas
  hijau (sebelumnya logo Flutter bawaan; ikon iOS belum diganti). `web/manifest.json` dan `web/index.html`: warna tema hijau `#1C5E3E`
  (sebelumnya biru bawaan), deskripsi bahasa Indonesia, `lang="id"`, meta viewport/theme-color. `flutter build web --release` dan APK
  release split-per-abi di-build ulang (`--dart-define-from-file=.env`); `sqlite3.wasm` dan `sqflite_sw.js` ikut di `build/web`. Belum di-deploy.

- **18 Des 2026**: Revisi Tahap 2, **aplikasi lebih ringan di HP**. `KotakKaca` tidak lagi memakai `BackdropFilter` secara bawaan (`kaburKaca`
  jadi pilihan; blur hanya di 2 pil nav bawah dan bilah tombol bawah; overlay "berhasil" juga tanpa blur). Bayangan kotak kini hanya
  digambar di luar bentuk kotak (`_BayanganLuar`) supaya tidak tembus ke dalam kartu semi-transparan. Isi layar dibungkus `RepaintBoundary`
  (juga nav, bilah bawah, dan tiap gumpalan warna). `KerangkaHalaman.daftar` (sliver, `SliverList.separated`) dipakai Riwayat, Cari, dan
  Pemberitahuan agar daftar dibangun malas; di layar daftar gumpalan warna diam di tempat. Kartu daftar memakai `AppShadows.ringan`.
  Beranda memakai `select` agar tidak dibangun ulang tiap data berubah. Test baru `performa_test.dart`.

- **18 Des 2026**: Revisi Tahap 1, **Piutang Pengepul (M32)**: layar daftar utang per pengepul + rincian per pengepul (ketuk catatan → Catat
  Pembayaran), hitungan di `lib/data/piutang.dart` (`AppStore.piutangPengepul`), pintu masuk dari Beranda (baris "belum dibayar" kini
  bisa diketuk) dan Laporan (kartu di bagian bawah). Tanpa ubah skema SQLite/Supabase. Test baru `piutang_test.dart` (98 test lulus).

- **9 Des 2026**: Banyak akun. Supabase: batas `id = 1` di `owner_profiles` dihapus (`supabase/banyak_akun.sql`) dan
  `register-owner` di-deploy ulang (nama unik, 409 "Nama pengguna sudah dipakai"). Aplikasi: pesan galat daftar dari server,
  Keluar mengirim data dulu, ganti akun mengosongkan data HP. Test baru di `sinkron_test.dart`. APK di-build ulang.
- **9 Des 2026**: APK release di-build ulang dari kode terbaru (`--split-per-abi --dart-define-from-file=.env`). Font proyek dan cache
  Flutter SDK yang terhapus dipulihkan. Server Supabase sempat ter-pause lalu aktif lagi. Akun pemilik di simulator: `dendi`.
- **3 Des 2026**: Prakiraan diperbaiki dan dibuatkan halaman: (1) hasil dibatasi 80%–120% kisaran harga yang pernah terjadi dan data
  2–3 bulan memakai rata-rata, bukan tren linear (sebelumnya bisa meramal Rp 700/kg); (2) halaman baru **Prakiraan Harga (M31)** dengan
  tab Semua + per sayur; (3) kartu prakiraan di Beranda kini menyebut nama sayur dan bulannya, dan membuka M31. Widget
  `KartuPrakiraanUtama`/`KartuPrakiraan` dipindah ke `lib/widgets/kartu_prakiraan.dart`. Test baru (82 lulus). Menjalankan `dart format`
  tanpa sengaja merapikan 5 file lain (`dokumen.dart`, `laporan_screen.dart`, `header_ringkas.dart`, `input_test.dart`, `perbaikan_bug_test.dart`), hanya format.

- **3 Des 2026**: Lengkapi Penjualan: tanggal terjual kini terisi tanggal panen (data asli). Tombol **Lengkapi Harga** di Beranda:
  bila ada lebih dari satu catatan belum dijual, membuka Riwayat dengan saringan "Belum dijual" supaya pemilik memilih catatannya
  (`Rute.riwayatBelumDijual`, `RiwayatScreen(belumDijualDulu)`); satu catatan tetap langsung ke M09. Test baru di `database_test.dart` (78 lulus).

- **3 Des 2026**: Kartu Prakiraan Beranda dipindah ke atas kartu grafik harga.
- **3 Des 2026**: Lengkapi Penjualan (M09) kini mengisi berat terjual otomatis dengan berat panen (data asli; data contoh tetap 118 kg
  seperti Figma). Prakiraan di Beranda diganti kartu hijau pekat berhuruf besar (`_KartuPrakiraanBeranda`) agar lebih menonjol.
  Test baru di `database_test.dart` (76 test lulus, analyze bersih).

- **3 Des 2026**: Fitur prakiraan diperluas dari catatan sendiri: prakiraan berat panen bulanan dan perkiraan pendapatan
  (harga × panen) di kartu Prakiraan M19; grafik M19 menampilkan titik prakiraan putus-putus dengan label bulan `*`;
  Beranda menambah satu baris prakiraan harga di bawah kartu grafik. `HasilPrakiraan.hargaPerKg` diganti `nilai`;
  `Prakiraan.hitung`/`trenLinear` punya parameter `langkah`; model baru `VolumeBulanan`. Tanpa perubahan skema database/Supabase.
  Test baru di `prakiraan_test.dart` (75 test lulus, analyze bersih). Tampilan M19/M02 berubah, screenshot capstone dan Figma belum disesuaikan.

- **30 Nov 2026**: APK release pertama di-build (`--dart-define-from-file=.env`); izin `INTERNET` ditambahkan ke manifest utama
  Android (sebelumnya hanya debug/profile, sehingga APK tidak bisa ke Supabase). Build pertama ±7,5 menit (Gradle juga
  mengunduh CMake 3.22.1). Belum dicoba di HP Android.
- **30 Nov 2026**: Android SDK dipasang lewat Homebrew (command-line tools, platform 36, build-tools 36.0.0, NDK 28.2);
  `flutter doctor` Android toolchain ✓. APK belum di-build.
- **30 Nov 2026**: Aplikasi disambungkan ke Supabase: `lib/data/server.dart`, akun lewat Supabase Auth (+ cadangan masuk
  tanpa internet), sinkronisasi dua arah (`AppStore.sinkronkan`), SQLite versi 3 (kolom `diubah`), id catatan unik antar-HP,
  `supabase/schema.sql` (tabel `komoditas`/`transaksi` + RLS + grant) dijalankan di proyek Dendi, `register-owner`
  diperbaiki & di-deploy ulang, `buatAkun`/`masuk`/`ubahSandi` kini mengembalikan pesan galat. Test baru `sinkron_test.dart`.
  Akun pemilik dibuat lewat aplikasi di simulator; sinkronisasi pertama terbukti: `owner_profiles` 1, `transaksi` 1, `komoditas` 5 baris.
- **30 Nov 2026**: Dibuat `.env` (URL + anon key Supabase) dan `.env.example`; `.env` ditambahkan ke `.gitignore`.
  Aplikasi belum terhubung ke Supabase.
- **30 Nov 2026**: `readAI.md` dilengkapi: lingkungan kerja, fitur per layar, notifikasi/pengaturan/dokumen, hasil test
  (analyze bersih, 66 test lulus), masalah & solusi, keterbatasan.
- **30 Nov 2026**: `readAI.md` dibuat sebagai konteks untuk Claude Chat; aturan pembaruan otomatis ditambahkan di `CLAUDE.md`.
  Ditemukan clone kedua di `~/Developer/Untitled` yang membuat file baru tidak terlihat di VS Code.
- **20 Nov 2026**: 16 screenshot simulator di `screenshots/` dan PDF Hasil Pengembangan Prototype dibuat. Kode aplikasi tidak berubah.
- Sebelumnya (git): `d2dd836` aplikasi awal → `da87d27` perbaikan bug → `e52ec33` pembaruan → `eccf82e` perbaikan tampilan.
