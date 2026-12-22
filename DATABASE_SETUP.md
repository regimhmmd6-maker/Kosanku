# Menyiapkan database online Kosanku (Supabase)

Database ini menggunakan Supabase PostgreSQL. Anda dapat melihat dan mengubah baris data melalui Supabase Dashboard > Table Editor, sedangkan aplikasi Flutter akan berkomunikasi melalui Supabase API.

## Langkah membuat project
1. Buka https://supabase.com dan buat akun / login.
2. Klik **New project**.
3. Pilih organisasi, beri nama project **Kosanku**, buat database password yang kuat dan simpan sendiri di password manager.
4. Pilih region terdekat yang tersedia untuk pengguna aplikasi Anda.
5. Tunggu sampai project aktif.

## Membuat tabel
1. Di project Supabase, buka **SQL Editor**.
2. Klik **New query**.
3. Buka file `supabase/schema.sql` pada repository ini.
4. Salin seluruh isinya ke SQL Editor.
5. Klik **Run**.
6. Buka **Table Editor** dan pastikan tabel `rooms`, `profiles`, dan `reservations` sudah muncul. Tabel kamar contoh Standard, Deluxe, dan Family sudah dimasukkan.

## Membuat akun petugas/admin
1. Buka **Authentication > Users** dan buat user menggunakan email dan password yang Anda pegang.
2. Salin UUID user dari daftar Authentication > Users.
3. Buka SQL Editor dan jalankan perintah berikut dengan mengganti UUID dan nama:
   `insert into public.profiles (id, full_name, role) values ('UUID-DARI-AUTH', 'Nama Admin', 'admin');`
4. Untuk petugas lain, buat user baru dan masukkan profil dengan role `staff`.
5. Matikan public sign-ups agar pengunjung aplikasi tidak dapat mendaftarkan diri sebagai petugas.

## Ambil konfigurasi aplikasi
1. Buka **Project Settings > API Keys** atau tombol **Connect** di dashboard.
2. Salin **Project URL**.
3. Salin **Publishable key** (key yang biasanya berawalan `sb_publishable_`).
4. Kirim hanya dua nilai itu melalui percakapan ini agar saya bisa menghubungkannya ke Flutter.
5. **Jangan pernah mengirim database password, secret key, atau service_role key.** Key publik aman dipakai aplikasi hanya jika Row Level Security dan policy sudah benar. SQL schema ini mengaktifkan RLS.

## Memasukkan konfigurasi untuk build APK
Aplikasi akan memakai database online hanya jika kedua variabel ini ditambahkan ke GitHub:
1. Buka repository GitHub **Kosanku**.
2. Pilih **Settings** → **Secrets and variables** → **Actions** → tab **Variables**.
3. Klik **New repository variable**.
4. Buat variable bernama `SUPABASE_URL`, isi dengan Project URL dari Supabase.
5. Buat variable bernama `SUPABASE_PUBLISHABLE_KEY`, isi dengan Publishable key dari Supabase (bukan secret key).
6. Setelah kedua variable tersimpan, buka **Actions** → **Build APK Kosanku** → **Run workflow** → **Run workflow**.
7. Setelah status **Success**, unduh artifact `kosanku-release-apk`. APK baru ini yang berisi koneksi ke database online.

Tanpa kedua variable tersebut, build masih berjalan dalam mode pratinjau/demo dan tidak menyimpan reservasi online.

## Mengelola data
- Buka **Table Editor > rooms** untuk mengubah harga, kapasitas, jumlah unit, atau status aktif kamar.
- Buka **Table Editor > reservations** untuk melihat reservasi, mengubah status menjadi `confirmed`, `checked_in`, `checked_out`, atau `cancelled`.
- Data akan disimpan di database online, bukan hanya di memori aplikasi.

## Catatan
Schema memberi tamu akses membaca kamar aktif dan membuat reservasi / memeriksa status melalui fungsi database. Akses pengelolaan tabel diberikan kepada akun yang memiliki profil staff/admin. Lakukan pengujian keamanan dan pemesanan sebelum dipakai untuk operasional.
