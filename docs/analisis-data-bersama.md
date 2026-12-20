# Analisis: data bersama pemilik dan anak

Dibuat 20 Des 2026. Hanya analisis dari membaca kode; tidak ada kode, SQL, atau server yang diubah.

## Kondisi sekarang (fakta dari kode)

- Server: tabel `komoditas` dan `transaksi` dibatasi RLS `owner_id = auth.uid()` (`supabase/schema.sql`). Banyak akun berarti data terpisah per akun (`banyak_akun.sql`, `register-owner`). Tabel `owner_profiles` dipakai fungsi tetapi definisinya tidak ada di repo.
- Satu `transaksi` adalah **satu baris** yang memuat seluruh `pengambilan` dan `pembayaran` sebagai JSON (`server.dart`). Sinkronisasi (`app_store.dart`, `_sinkronSekali`) membandingkan waktu `diubah` per baris dan **menimpa seluruh baris**. Waktu itu berasal dari jam HP. Sinkronisasi berjalan saat ada perubahan dan saat aplikasi dibuka, bukan langsung (real-time).
- `Pembayaran` tidak punya id (hanya tanggal dan jumlah), sedangkan `Pengambilan` punya.
- Ganti akun di satu HP mengosongkan data lokal (`_kosongkanBilaGantiAkun`) lalu mengunduh data akun baru.

## Opsi A. Satu akun usaha dipakai di dua HP

**Yang berubah:** secara teknis tidak ada; anak masuk dengan nama pengguna dan kata sandi yang sama.

**Risiko:**
1. **Kehilangan catatan, risiko utama.** Pemilik mencatat pengambilan baru di panen Sawi (HP 1) sementara anak mencatat pembayaran di panen yang sama (HP 2). Salah satu HP yang sinkron lebih akhir **menimpa seluruh baris**, jadi catatan yang lain hilang tanpa tanda. Ini lebih buruk daripada "terakhir diubah menang" per catatan, karena yang hilang bisa bermacam-macam item sekaligus.
2. Jam HP yang berbeda: HP yang jamnya maju selalu menang.
3. Offline: perubahan di HP yang lama offline akan kalah dari versi server yang lebih baru.
4. Penjualan anak sendiri tercampur di akun bapak. Bila anak memakai akun sendiri untuk usahanya, tiap ganti akun menghapus data lokal; catatan yang belum terkirim (offline) hilang.

**Perbaikan kecil yang masih mungkin (tanpa ubah skema server):** saat sinkronisasi, **gabungkan** isi baris: `pengambilan` digabung menurut id, `pembayaran` digabung menurut (tanggal, jumlah). Cukup di `app_store.dart` dan `server.dart` (+ `transaksi.dart` bila pembayaran diberi id).

- **Besar pekerjaan:** tanpa perbaikan, kecil (nol kode). Dengan penggabungan, sedang (3–4 berkas + test), sekitar 1–2 hari.
- **Risiko ke data asli:** tanpa perbaikan, tinggi saat dua HP aktif bersamaan. Dengan penggabungan, sedang; server tidak disentuh, jadi mudah dibatalkan.
- **Cara menguji tanpa merusak data asli:** `sinkron_test.dart` sudah memakai `_ServerPalsu`; tambahkan dua `AppStore` pada satu server palsu dengan edit bersamaan. Uji manual memakai akun uji baru, bukan akun pemilik.

## Opsi B. Akun terpisah dalam satu "usaha"

**Perubahan:**
- Tabel baru `usaha` (id, nama, kode gabung) dan `anggota` (usaha_id, user_id, peran pemilik/anggota).
- `komoditas` dan `transaksi` memakai `usaha_id` menggantikan `owner_id` sebagai kunci. Kebijakan RLS menjadi "usaha_id termasuk usaha milik `auth.uid()`", lewat fungsi `security definer` agar tidak berputar.
- Edge function: `buat-kode-undangan` dan `gabung-usaha`. Penambahan anggota harus lewat fungsi karena RLS menolak insert langsung.
- Alur: pemilik membuka Akun, memilih "Undang anggota", lalu mendapat kode 6 karakter (berlaku 24 jam). Anak membuat akun (`register-owner`) dan memasukkan kode.
- Aplikasi: `server.dart` (kunci `usaha_id`), `app_store.dart` (usaha aktif; pengosongan data saat ganti akun dinilai per usaha, bukan per nama), layar Akun, dan layar gabung. Sinkronisasi per baris **tetap rawan bertabrakan**, jadi penggabungan seperti di opsi A tetap diperlukan.
- Satu akun hanya satu usaha. Bila anak juga ingin usaha sendiri, ia butuh akun kedua dan berpindah akun (masalah yang sama seperti opsi A butir 4), kecuali aplikasi mendukung banyak usaha per akun (jauh lebih besar).

**Migrasi tanpa menghilangkan data:** buat satu `usaha` per akun yang ada, isi kolom baru `usaha_id` dari `owner_id` (kolom `owner_id` **tidak dihapus**), baru ganti kebijakan RLS. Bila gagal, kebijakan lama dipulihkan dan data utuh.

- **Besar pekerjaan:** besar. Sekitar 6–8 berkas (SQL, 2 fungsi, `server.dart`, `app_store.dart`, layar Akun, test) dan sekitar 4–6 hari, termasuk deploy fungsi dan pengujian.
- **Risiko ke data asli:** sedang–tinggi. Salah kebijakan RLS bisa mengunci pemilik dari datanya, atau membuka datanya ke akun lain.
- **Cara menguji:** ekspor tabel dulu, **jangan uji di proyek produksi**. Buat proyek Supabase uji (gratis), isi dengan salinan data, jalankan migrasi di sana dulu, lalu uji alur undangan dengan dua akun uji. Cek bahwa akun usaha lain tidak bisa membaca data.

## Rekomendasi untuk capstone

**Jangan kerjakan opsi B.** Risikonya (migrasi RLS pada data pemilik asli, fungsi server baru) lebih besar daripada manfaat bagi demo yang tinggal beberapa minggu.

Kerjakan **opsi A dengan penggabungan baris saat sinkronisasi**, karena itu menutup risiko terbesar (kehilangan catatan) tanpa menyentuh server. Sebagai cara pakai: bapak dan anak memakai **satu akun yang sama**, anak tidak memakai akun itu untuk penjualan pribadinya.

Bila waktu tidak cukup, tulis di laporan sebagai **keterbatasan**: "dua HP pada satu akun aman bila tidak mengubah panen yang sama pada waktu bersamaan; belum ada peran pemilik/anggota". Itu jujur dan sesuai kondisi aplikasi (sudah tertulis di `readAI.md` bagian 13).

## Status (20 Des 2026): Opsi A sudah dikerjakan

Dikerjakan atas persetujuan pemilik, **tanpa menyentuh server atau skema Supabase**:

- Pembayaran kini punya `id`; data lama tanpa id diberi id tetap dari isinya (data lama tetap terbaca, tidak berganda).
- Sinkronisasi menggabung catatan panen: pengambilan dan pembayaran digabung menurut id; field lain memakai perubahan dari sisi yang mengubahnya (dibandingkan dengan salinan terakhir yang tersinkron), dan baris yang lebih baru hanya menentukan bila kedua HP mengubah field yang sama.
- Pembayaran atau pengambilan yang melebihi wajar (misalnya tercatat dua kali) tidak dibuang; sisa dan stok tidak negatif dan Detail Transaksi menandainya.
- Diuji dengan dua `AppStore` pada satu server palsu: pengambilan + pembayaran bersamaan, dua pengambilan berbeda, pembayaran kembar, edit berat + pembayaran, data lama tanpa id (idempoten), dan perubahan offline lama.

**Masih tersisa (jadi keterbatasan untuk laporan):**
1. Dua HP mengubah **field yang sama** (misalnya berat panen yang sama) menjadi isi berbeda: yang barisnya lebih baru menang, yang lain hilang. Jam HP yang berbeda jauh bisa memilih yang salah.
2. Dua orang yang mencatat kejadian fisik yang sama dua kali menghasilkan dua catatan; hanya ditandai, tidak digabung otomatis.
3. Penghapusan tidak disinkronkan (aplikasi tidak punya hapus).
4. Sinkronisasi tidak real-time.
5. Berganti akun di HP mengosongkan data lokal (data akun sebelumnya dikirim dulu ke server).
6. Semua HP harus memakai versi baru; versi lama menulis pembayaran tanpa id.
7. Belum ada peran pemilik/anggota (Opsi B tidak dikerjakan).

**Cara pakai aman untuk pemilik dan anak:** satu akun untuk berdua; jangan mengedit panen yang sama pada waktu bersamaan; sinkron dulu (buka aplikasi dengan internet) sebelum mulai mencatat; periksa tanda "mohon periksa" di Detail Transaksi.
