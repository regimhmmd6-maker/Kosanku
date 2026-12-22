# Kosanku Flutter

Prototipe aplikasi reservasi penginapan Kosanku, mengikuti referensi visual berwarna hijau tua, krem, dan aksen emas.

## Fitur prototipe
- Beranda, pemilihan tanggal, jumlah tamu, dan daftar kamar.
- Formulir reservasi, ringkasan pesanan, dan kode booking demo.
- Pengecekan status booking untuk booking yang dibuat pada sesi aplikasi.
- Dashboard resepsionis, daftar reservasi contoh, data kamar, data tamu, dan laporan contoh.
- GitHub Actions untuk membangun APK Android release.

## Build APK
1. Buka tab Actions.
2. Pilih workflow Build APK Kosanku.
3. Klik Run workflow untuk menjalankan build manual.
4. Setelah status workflow hijau, buka run tersebut dan unduh artifact kosanku-release-apk.
5. Ekstrak ZIP dan instal app-release.apk pada perangkat Android.

## Batasan prototipe
Belum ada backend atau database. Data reservasi dan statistik masih contoh/lokal, tidak sinkron antarperangkat, dan tidak dijamin tersimpan setelah aplikasi ditutup. Login petugas, otorisasi, pembayaran, validasi ketersediaan real-time, serta pencegahan double booking belum tersedia. Jangan gunakan untuk transaksi atau reservasi produksi sebelum fitur-fitur tersebut diterapkan.
