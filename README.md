# Mitra Maju Tani

Aplikasi pencatatan **panen, penjualan, dan pembayaran** untuk UMKM pertanian, dibuat dengan Flutter.
Satu kode yang sama berjalan di **browser (web)**, **iOS**, dan **Android**.

Semua data (akun, catatan panen, penjualan, pembayaran, komoditas) disimpan di **database SQLite lokal**
di perangkat, lalu disalin ke **server Supabase** tim bila aplikasi dijalankan dengan file `.env`:

```bash
flutter run --dart-define-from-file=.env
```

Isi `.env` (lihat `.env.example`): `SUPABASE_URL` dan `SUPABASE_ANON_KEY` (kunci publishable). Tabel server dibuat
dengan `supabase/schema.sql`. Tanpa `.env`, aplikasi berjalan lokal saja dan data tiap perangkat terpisah.

---

## 1. Persiapan (sekali saja)

### Flutter SDK

Flutter di Mac ini ada di `~/Developer/flutter`. Agar perintah `flutter` dikenal di terminal,
tambahkan ke PATH (taruh di `~/.zshrc` supaya permanen):

```bash
export PATH="$HOME/Developer/flutter/bin:$PATH"
```

Buka terminal baru, lalu cek:

```bash
flutter --version
```

### Paket proyek

Dari folder proyek:

```bash
flutter pub get
```

> File `web/sqlite3.wasm` dan `web/sqflite_sw.js` (database untuk versi web) sudah ada di repo.
> Bila hilang atau versi `sqflite_common_ffi_web` diperbarui, buat ulang dengan
> `dart run sqflite_common_ffi_web:setup`.

---

## 2. Menjalankan di browser (paling mudah)

```bash
flutter run -d web-server --web-port 8080
```

1. Tunggu sampai muncul `lib/main.dart is being served at http://localhost:8080`
   (kompilasi pertama bisa beberapa menit).
2. Buka **http://localhost:8080** di browser. Bila halaman masih putih, muat ulang (refresh) sekali.
3. Selama perintah di atas berjalan, setelah mengubah kode tekan di terminal:
   - `r` — *hot reload*: perubahan tampilan langsung terlihat.
   - `R` — *hot restart*: aplikasi dimulai ulang (perlu untuk perubahan di `main.dart`).
   - `q` — berhenti.

Alternatif dengan Chrome yang dibuka otomatis:

```bash
flutter run -d chrome
```

**Mencoba di HP lewat browser:** jalankan dengan `--web-hostname 0.0.0.0`, lalu buka
`http://<IP-Mac>:8080` dari HP yang tersambung ke Wi-Fi yang sama.

---

## 3. Menjalankan di simulator iPhone

Butuh **Xcode** (sudah terpasang di Mac ini).

Nyalakan simulator (daftar nama: `xcrun simctl list devices available`), lalu jalankan:

```bash
xcrun simctl boot "iPhone 18 Pro"
flutter run -d iPhone
```

`-d iPhone` memilih perangkat yang namanya diawali "iPhone". Lihat semua perangkat dengan
`flutter devices`, lalu `flutter run -d <id-perangkat>` bila perlu.

---

## 4. Menjalankan di iPhone asli

Butuh **Xcode**, **Apple ID** (akun gratis cukup), dan iPhone dengan iOS 15 atau lebih baru.
Kabel USB diperlukan **sekali** di awal; setelah itu bisa lewat Wi-Fi.

### A. Siapkan signing di Xcode (sekali saja)

1. Buka proyek di Xcode:
   ```bash
   open ios/Runner.xcworkspace
   ```
2. **Xcode → Settings → Accounts** → **+** → **Apple ID**, lalu login. Tanpa langkah ini Xcode menulis
   **"No Accounts"** dan terminal menolak dengan `could not code sign the application` /
   `No profiles for 'com.majutani.majuTani' were found`.
3. Klik **Runner** (ikon biru) → target **Runner** → tab **Signing & Capabilities**.
4. Centang **Automatically manage signing**, lalu pilih akunmu di **Team** (mis. "Nama (Personal Team)").
5. Bila muncul **"Failed to register bundle identifier"**, ganti **Bundle Identifier** dengan yang unik,
   mis. `com.namamu.majutani`.

> **Untuk kontributor lain:** pengaturan Team dan Bundle Identifier ini khusus akun Apple masing-masing.
> Cukup ubah di Xcode di komputermu sendiri dan **jangan ikut di-commit** ke `main`
> (`ios/Runner.xcodeproj/project.pbxproj`).

### B. Siapkan iPhone

1. **Pengaturan → Privasi & Keamanan → Mode Pengembang** → hidupkan, iPhone restart lalu konfirmasi.
2. Colok iPhone ke Mac dengan kabel, buka kunci layarnya, lalu pilih **Percayai** (*Trust*).
3. (Opsional, supaya kabel bisa dicabut) di Xcode: **Window → Devices and Simulators** → pilih iPhone →
   centang **Connect via network**. Mac dan iPhone harus di Wi-Fi yang sama.

### C. Jalankan

```bash
flutter devices
flutter run -d <id-iPhone>
```

Ambil `<id-iPhone>` dari daftar `flutter devices` (contoh: `00008130-0011793E3C0A001C`).
Biarkan perintah ini yang membuka aplikasi di iPhone, lalu tekan `r` (hot reload), `R` (restart), `q` (berhenti).

> **Penting:** aplikasi versi *debug* di iOS 14+ **tidak bisa dibuka dengan mengetuk ikonnya** di layar utama
> (layar hitam bertuliskan "In iOS 14+, debug mode Flutter apps can only be launched from Flutter tooling…").
> Buka lewat `flutter run`, atau pakai versi release di bawah.

### D. Pasang versi release (bisa diketuk dari layar utama, tanpa Mac)

```bash
flutter run --release -d <id-iPhone>
```

Tidak ada hot reload; setiap perubahan kode harus dipasang ulang dengan perintah yang sama.
Data (akun dan catatan) tetap tersimpan di iPhone.

### E. Percayai developer (sekali saja)

Bila iPhone menampilkan **"Untrusted Developer"**: **Pengaturan → Umum → VPN & Manajemen Perangkat** →
pilih profil **Apple Development: email-kamu** → **Percayai**.

### Masalah umum

| Pesan / gejala | Penyebab dan jalan keluar |
|---|---|
| `could not code sign the application`, Xcode: **No Accounts** | Apple ID belum ditambahkan di Xcode. Ikuti langkah A. |
| `No profiles for '…' were found` | Profil belum dibuat. Pilih Team (langkah A), lalu jalankan sekali dari Xcode dengan **Cmd+R**. |
| `Failed to register bundle identifier` | Bundle Identifier sudah dipakai orang lain. Ganti dengan yang unik. |
| Layar hitam "debug mode Flutter apps can only be launched from Flutter tooling" | Jangan ketuk ikonnya. Jalankan lewat `flutter run`, atau pakai versi release (langkah D). |
| `The Dart VM Service was not discovered after 60 seconds` | (1) macOS: **Pengaturan Sistem → Privasi & Keamanan → Otomasi**, izinkan terminal/VS Code mengontrol **Xcode**, dan klik **Izinkan** bila muncul dialog. (2) iPhone: **Privasi & Keamanan → Jaringan Lokal**, hidupkan untuk aplikasi ini. (3) Pakai kabel, bukan Wi-Fi: Wi-Fi di iOS 26 lebih lambat. (4) Atau pakai versi release. |
| iPhone menolak membuka aplikasi: "Untrusted Developer" | Langkah E. |
| Aplikasi tidak mau terbuka setelah seminggu | Akun Apple gratis hanya berlaku **7 hari**. Pasang ulang dengan `flutter run`. |

---

## 5. Menjalankan di Android

Kode sudah siap untuk Android, tetapi Mac ini **belum punya Android SDK**.
Pasang salah satu:

- **Android Studio** (https://developer.android.com/studio) — SDK & emulator dipasang lewat wizard, atau
- SDK saja (command-line tools), lalu arahkan Flutter: `flutter config --android-sdk <lokasi-sdk>`.

Cek dengan `flutter doctor`, nyalakan emulator atau colok HP Android (aktifkan *USB debugging*),
lihat id-nya dengan `flutter devices`, lalu:

```bash
flutter run -d <id-perangkat>
```

Membuat file APK untuk dipasang di HP:

```bash
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`.

---

## 6. Pemakaian pertama

1. Saat pertama dibuka, layar **Buat Akun** muncul. Isi nama pengguna dan kata sandi
   (minimal 8 huruf/angka dan ada angkanya).
2. Dengan server (`.env`), boleh banyak akun; tiap akun punya datanya sendiri. Bila akun lain masuk di HP yang sama,
   data akun sebelumnya dihapus dari HP (sudah tersimpan di server). Tanpa server, satu perangkat = satu akun.
   Setelah akun dibuat, berikutnya cukup **Masuk**.
3. Kata sandi disimpan sebagai hash (PBKDF2-SHA256), bukan teks asli.
4. Cadangkan data dari **Akun › Pengaturan › Cadangkan data**.

Akun dan data di tiap perangkat/browser terpisah: akun yang dibuat di simulator iPhone
tidak ada di browser, dan sebaliknya.

---

## 7. Prakiraan harga

Riwayat Harga dan Prakiraan Harga menampilkan harga jual rata-rata per kg dan
estimasi untuk **bulan kalender berjalan**, yaitu satu bulan setelah bulan terakhir
yang sudah selesai. Model tidak memakai penjualan bulan berjalan yang belum lengkap.

### Persiapan data

- Kelompokkan setiap pengambilan pengepul berdasarkan komoditas dan **tanggal pengambilan masing-masing**,
  bukan tanggal pengambilan terakhir dari suatu panen.
- Harga bulanan adalah total nilai penjualan (kg × harga) / total kg terjual.
  Pelunasan tidak memengaruhi harga. Berat/harga nonpositif dan tanggal pengambilan
  di luar rentang panen sampai hari ini dilewati dari analitik saja; catatan asli tidak dihapus.
- Harga bulan berjalan diberi label sementara. Ambil maksimal enam bulan lengkap
  berurutan tepat sebelum target untuk model; bulan tanpa catatan tidak dianggap nol.
  Harga yang sah tetapi ekstrem tidak dihapus otomatis; perlu konfirmasi ke petani.
- Kode persiapan data berada di `lib/data/riwayat_prakiraan.dart`, pemanggilan model
  di `lib/data/app_store.dart`, dan model di `lib/data/prakiraan.dart`.

### Model dan pengujian

Misalkan deret harga bulanan `y₁ … yₙ` (lama → baru).

| Metode | Rumus prakiraan periode berikutnya |
|---|---|
| **Naive** (baseline) | `ŷ = yₙ` |
| **Rata-rata bergerak 3 bulan** | rata-rata 3 nilai terakhir (atau 2 jika baru tersedia 2) |
| **Pemulusan eksponensial** (α = 0,5) | `S₁ = y₁`, `Sₜ = α·yₜ + (1 − α)·Sₜ₋₁`, `ŷ = Sₙ` |
| **Tren linear** | regresi kuadrat terkecil `ŷ = a + b·n`, dengan indeks waktu `x = 0, …, n−1` |

Metode diuji dengan expanding-window backtesting satu bulan ke depan:
pakai data sebelum periode uji untuk meramal periode tersebut, kemudian bandingkan
hasil prediksi yang sudah dibulatkan dengan aktual. Semua metode menggunakan periode
uji yang sama. Pemilihan memakai **MAE terkecil** (jika seri, Naive diprioritaskan);
MAPE juga dilaporkan sebagai persentase kesalahan.

- MAE = Σ |aktual − prediksi| / jumlah periode uji (Rp/kg atau kg).
- MAPE = 100 × Σ |aktual − prediksi| / aktual / jumlah aktual positif.
  Aktual nol tetap masuk MAE, tetapi tidak masuk MAPE.
- Nilai prakiraan dibatasi 80% harga/volume terendah sampai 120% tertinggi pada data latih
  sebagai pembatas heuristik, bukan interval kepercayaan. Batas yang sama berlaku pada uji mundur.

| Bulan lengkap berurutan sebelum target | Yang ditampilkan |
|---|---|
| 0–1 | Status data belum siap, riwayat yang tersedia tetap ditampilkan |
| 2–3 | Estimasi rata-rata, tanpa metrik akurasi |
| 4–6 | Metode dengan MAE terkecil; jumlah periode uji, MAE, MAPE per metode |

Contoh sintetis dari `SampleData` Sawi, Mei–Oktober 2026: 4.200, 4.500, 4.300, 4.600, 4.800, 5.000.
Dengan empat periode uji, Naive memprediksi Rp5.000/kg dengan MAE Rp225/kg
dan MAPE sekitar 4,83%. Ini ilustrasi cara kerja model, bukan bukti akurasi data petani.

Volume panen dihitung dari jumlah kg panen bulanan lengkap dan berurutan untuk
target yang sama. Bila kedua prakiraan tersedia, **potensi penjualan bruto** =
prakiraan harga × prakiraan panen dengan asumsi semua panen terjual; bukan laba,
pendapatan terealisasi, atau uang yang pasti diterima.

Batasan: hanya memakai data historis transaksi internal, bukan harga pasar, cuaca,
musim, atau permintaan. Enam bulan data membatasi jumlah periode uji (maksimal empat).
Galat uji mundur digunakan untuk memilih model, bukan evaluasi independen; tidak
menjamin akurasi prediksi berikutnya. Tidak ada harga yang diimputasi atau data palsu.

---

## 8. Test

```bash
flutter analyze
flutter test
```

Test layar memakai **data contoh** (`lib/data/sample_data.dart`) dengan tanggal tetap
5 Nov 2026 agar posisi teks bisa dibandingkan dengan desain Figma.

Merender satu layar ke PNG untuk dibandingkan dengan Figma:

```bash
flutter test test_pratinjau/pratinjau_test.dart --dart-define=RUTE=/beranda --dart-define=KELUAR=/tmp/beranda.png
```

---

## 9. Struktur kode

| Folder / file | Isi |
|---|---|
| `lib/main.dart` | Titik awal: membuka database lalu menjalankan aplikasi |
| `lib/router.dart` | Semua rute layar (kode M00–M30 sesuai frame Figma) dan penjaga login |
| `lib/data/app_store.dart` | Sumber data aplikasi (Provider); setiap perubahan ditulis ke database |
| `lib/data/database.dart` | Tabel SQLite dan baca/tulis data |
| `lib/data/kata_sandi.dart` | Hash dan pemeriksaan kata sandi |
| `lib/data/dokumen.dart` | Pembuatan laporan PDF/Excel dan nota pembayaran |
| `lib/data/prakiraan.dart` | Empat metode prakiraan, uji mundur MAE dan MAPE |
| `lib/data/riwayat_prakiraan.dart` | Validasi, agregasi tertimbang, dan pemilihan rangkaian bulanan |
| `lib/data/sample_data.dart` | Data contoh untuk test dan pratinjau |
| `lib/models/` | Model data (transaksi, komoditas, notifikasi, ...) |
| `lib/screens/` | Layar-layar aplikasi |
| `lib/widgets/`, `lib/theme/` | Komponen tampilan, warna, dan tipografi |

## 10. Belum tersedia

- Server backend (sinkron antar perangkat, lupa kata sandi lewat SMS/WhatsApp).
- Mengembalikan data dari file cadangan.
- Pengingat harian "lengkapi harga".
- Nomor WhatsApp tim pengembang di menu Akun.
