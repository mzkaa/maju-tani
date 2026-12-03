-- Tabel data Mitra Maju Tani di Supabase (salinan server dari database SQLite di HP).
-- Jalankan sekali di Supabase Dashboard > SQL Editor. Aman dijalankan ulang.
-- Setiap baris milik akun pemilik yang login (owner_id = auth.uid()); RLS memastikan
-- pemilik hanya bisa membaca dan mengubah datanya sendiri.

create table if not exists public.komoditas (
  owner_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  nama        text not null,
  aktif       boolean not null default true,
  satuan      text not null default 'kg',
  harga_acuan integer,
  urutan      integer not null default 0,
  diubah      timestamptz not null default now(),
  primary key (owner_id, nama)
);

create table if not exists public.transaksi (
  owner_id         uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id               text not null,
  nomor            text not null,
  komoditas        text not null,
  tanggal_panen    timestamptz not null,
  berat_panen_kg   integer not null,
  tanggal_jual     timestamptz,
  berat_terjual_kg integer,
  harga_per_kg     integer,
  pembeli          text,
  -- Daftar pembayaran (cicilan): [{"tanggal": "...", "jumlah": 50000}, ...]
  pembayaran       jsonb not null default '[]'::jsonb,
  diubah           timestamptz not null default now(),
  primary key (owner_id, id)
);

alter table public.komoditas enable row level security;
alter table public.transaksi enable row level security;

drop policy if exists "pemilik mengelola komoditas sendiri" on public.komoditas;
create policy "pemilik mengelola komoditas sendiri" on public.komoditas
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop policy if exists "pemilik mengelola transaksi sendiri" on public.transaksi;
create policy "pemilik mengelola transaksi sendiri" on public.transaksi
  for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- Proyek ini tidak memberi hak tabel otomatis: hanya akun yang login yang boleh mengakses
-- (RLS di atas tetap membatasi ke baris miliknya sendiri). Pengguna anonim tidak diberi akses.
grant select, insert, update, delete on public.komoditas, public.transaksi to authenticated;
