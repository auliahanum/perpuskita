# Pustaka Kita (Frontend Flutter)

Aplikasi Flutter yang terhubung ke backend `api-perpuskita`.

## Cara menjalankan
1. Jalankan backend dulu (lihat README di `api-perpuskita`), pastikan `http://localhost:8080/healthz` menjawab 200.
2. `flutter pub get`
3. Jalankan dengan alamat API yang sesuai perangkatmu:

| Perangkat | Perintah |
|---|---|
| Emulator Android | `flutter run --dart-define=API_URL=http://10.0.2.2:8080` |
| HP asli (satu Wi-Fi dengan laptop) | `flutter run --dart-define=API_URL=http://<IP-laptop>:8080` |
| Chrome | `flutter run -d chrome --dart-define=API_URL=http://localhost:8080` |

Tanpa `--dart-define`, alamat bawaan adalah `http://10.69.137.200:8080` (lihat `lib/service/api_service.dart`).

## Fitur (semua terhubung ke API)
- Daftar, login, tetap login saat aplikasi dibuka lagi, logout
- Katalog buku bersama: cari judul atau penulis, scroll untuk memuat halaman berikutnya, tarik untuk refresh
- Tambah buku; ubah/hapus hanya untuk buku yang kamu tambahkan
- Baca buku langsung di aplikasi selama dipinjam (ukuran huruf bisa diatur); isi buku bisa ditulis saat menambah buku
- Pinjam dan kembalikan buku (stok otomatis berubah, jatuh tempo 7 hari)
- Halaman "Peminjaman Saya": tab Aktif (dengan sisa hari / terlambat) dan Riwayat
- Profil: ubah nama/email, ubah password, jumlah buku yang sedang dipinjam
- Sesi habis (token 24 jam) -> otomatis kembali ke halaman login
