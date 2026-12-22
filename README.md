# Kosanku Flutter

Aplikasi reservasi penginapan Kosanku dengan desain hijau tua, krem, dan aksen emas. Project ini sudah disiapkan untuk menggunakan database Supabase melalui paket Flutter resmi.

## Fitur aplikasi
- Tamu: beranda, kalender check-in/check-out, daftar kamar, reservasi online, kode booking, dan cek status booking.
- Petugas: login dengan Supabase Auth, dashboard, pencarian reservasi, ubah status reservasi/pembayaran, kelola kamar, daftar tamu, dan ringkasan laporan.
- Data kamar, tamu, dan reservasi tersimpan di PostgreSQL Supabase saat konfigurasi database diaktifkan.
- Build APK otomatis menggunakan GitHub Actions.

## Setup database
Ikuti petunjuk lengkap di [DATABASE_SETUP.md](DATABASE_SETUP.md). Jalankan SQL dari [supabase/schema.sql](supabase/schema.sql) di Supabase SQL Editor, lalu tambahkan GitHub repository variables:
- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`

Sampai project Supabase dan kedua variable tersebut dikonfigurasi, aplikasi tetap berjalan dalam mode demo lokal. Jangan memasukkan database password, service_role key, atau secret key ke APK.

## Build APK
1. Buka tab **Actions**.
2. Pilih workflow **Build APK Kosanku**.
3. Klik **Run workflow**.
4. Setelah status **Success**, unduh artifact **kosanku-release-apk**.
5. Ekstrak ZIP dan instal `app-release.apk` pada perangkat Android.

## Catatan keamanan dan operasional
- RLS (Row Level Security) aktif pada tabel.
- Akun staf harus dibuat melalui Supabase Authentication dan diberi role `staff` atau `admin` di tabel `profiles`.
- Jangan mengaktifkan pendaftaran akun publik untuk petugas.
- Pembayaran pada aplikasi hanya mencatat status manual; belum terhubung dengan payment gateway.
- Sebelum penggunaan operasional, uji RLS, backup, pemulihan data, dan alur reservasi di project terpisah.
