# Kosanku Flutter

Aplikasi prototipe reservasi penginapan Kosanku dengan tampilan hijau tua, krem, dan aksen emas yang mengikuti referensi desain.

## Isi aplikasi
- Beranda tamu, pemilihan tanggal dan jumlah tamu.
- Daftar Standard Room, Deluxe Room, dan Family Suite.
- Form reservasi, ringkasan pesanan, dan kode booking demo.
- Pengecekan status booking yang dibuat selama sesi aplikasi.
- Dashboard resepsionis, data reservasi demo, master kamar, data tamu, dan laporan contoh.

## Mengunduh APK
1. Buka tab **Actions**.
2. Pilih workflow **Build APK Kosanku**.
3. Klik **Run workflow** untuk menjalankan build manual (push ke main juga memicu build).
4. Buka run yang berstatus hijau **Success**.
5. Di bagian **Artifacts**, unduh **kosanku-release-apk**.
6. Ekstrak file ZIP dan instal `app-release.apk` pada Android.

## Batasan prototipe
Belum ada backend atau database. Data reservasi dan statistik bersifat contoh/lokal, tidak tersinkron antarperangkat, dan tidak dijamin tersimpan setelah aplikasi ditutup. Login petugas, otorisasi, pembayaran, validasi ketersediaan real-time, serta pencegahan double booking belum tersedia. Jangan gunakan untuk transaksi atau reservasi produksi sebelum fitur tersebut diterapkan.