# Changelog

Semua perubahan penting pada proyek **KelolaKos** dicatat di berkas ini.

## [gate-2] — Data, REST API, & Offline Sync (2026-12-06)

### 1. Ringkasan Fitur
- **Autentikasi (Daftar & Masuk) + Sesi Persisten**: menambahkan `AuthScreen` untuk registrasi dan login melalui REST API (`POST /auth/register`, `POST /auth/login`), dengan token tersimpan aman di `flutter_secure_storage` (`SecureAuthStorage`) sehingga pengguna tetap masuk saat aplikasi ditutup lalu dibuka kembali.
- **CRUD Kamar via REST API (`http`)**: operasi baca (`GET /rooms`), tambah (`POST /rooms`), ubah (`PATCH /rooms/:id`), dan hapus (`DELETE /rooms/:id`) terhubung ke backend REST Dart (`backend/server.dart`).
- **Penyimpanan Lokal & Dukungan Offline**: daftar kamar dan antrean perubahan (`PendingMutation`) disimpan ke `SharedPreferences` (`SharedPreferencesRoomStorage`). Saat offline (mode pesawat / server mati), data lama tetap terbaca dan perubahan baru masuk ke antrean lokal untuk disinkronkan saat koneksi pulih.
- **Pembedaan Kegagalan**: memisahkan pesan dan aksi antara `offline` (gagal jaringan/timeout), `sessionExpired` (`401` + tombol *Masuk Ulang*), `validationRejected` (`400/422`), `conflict` (`409`), dan `serverError` (`5xx`).

### 2. Keputusan Teknis & Strategi Konflik
- **Akses HTTP Langsung**: seluruh komunikasi backend memakai paket `http` secara eksplisit di `lib/services/api_client.dart` tanpa SDK pihak ketiga, serta URL server dapat dikonfigurasi via `--dart-define=API_BASE_URL=...` tanpa menyimpan rahasia di repositori.
- **Strategi Konflik (Optimistic Local Queue + Last-Write-Wins)**:
  - Setiap perubahan offline diberi timestamp `updatedAt` (UTC) dan digabung (*coalescing*) di antrean lokal per `roomId` (`create` + `update` menjadi `create` terbaru; `create` + `delete` yang belum pernah ke server langsung dibatalkan).
  - Saat sinkronisasi, jika server mendeteksi `updatedAt` klien lebih lama daripada versi server (`409 Conflict`), aplikasi menerapkan **Last-Write-Wins (Server Wins on Stale Write)** dengan mengambil versi terbaru dari server dan menampilkan notifikasi penyelesaian konflik kepada pengguna.

### 3. Deklarasi AI
- Dibantu oleh **Antigravity (Gemini 4 Hydrogen)** untuk merancang backend REST Dart (`backend/server.dart`), lapisan `ApiClient`, `AuthStorage`, `SharedPreferencesRoomStorage`, antrean sinkronisasi offline di `RoomRepository`, layar `AuthScreen`, pembaruan UI error/sync, serta pengujian widget/unit di `test/widget_test.dart`.
- Seluruh alur diuji melalui `flutter analyze`, `flutter test`, serta verifikasi skenario offline dan token kedaluwarsa.

### 4. Video Demo
- Link YouTube (Unlisted, maks. 5 menit): `[TEMPEL_LINK_YOUTUBE_UNLISTED_G2_DI_SINI]`

## [gate-1] — Fondasi (2026-12-06)

### 1. Ringkasan Fitur
- **Alur utama utuh (Kelola Kamar Kos)**: melihat daftar kamar beserta ringkasan jumlah kamar (Total, Tersedia, Terisi), mencari kamar berdasarkan nomor/tipe/fasilitas, memfilter status hunian, menambahkan kamar baru melalui form tervalidasi, serta melihat detail kamar dan mengubah status hunian (Tersedia ↔ Terisi).
- **Navigasi 3 layar konsisten**: `RoomListScreen` → `AddRoomScreen` dan `RoomListScreen` → `RoomDetailScreen`, lengkap dengan pengembalian data dan notifikasi `SnackBar`.
- **Responsif di 3 konfigurasi layar & skala teks 150%**: pembatasan lebar konten (`maxWidth: 820` pada daftar dan `720` pada detail/form) agar nyaman di tablet/jendela lebar, serta penggunaan `Expanded`, `Flexible`, `Wrap`, dan `FittedBox` untuk mencegah overflow pada potret, landscape, dan skala teks 150%.

### 2. Keputusan Teknis
- **Pemisahan data dari tampilan (`RoomRepository`)**: daftar kamar dan logika filter/ID dipindahkan dari state widget `RoomListScreen` ke `lib/data/room_repository.dart` (`ChangeNotifier`) yang disediakan lewat `KelolaKosApp`. Widget UI hanya membaca data dan memicu pembaruan melalui repository.
- **Ekstraksi helper ikon fasilitas (`facilityIconFor`)**: pemetaan nama fasilitas ke ikon dipusatkan di `lib/utils/facility_icons.dart` untuk menghindari duplikasi antara `RoomCard` dan `RoomDetailScreen`.
- **Penyimpanan sementara di memori**: sesuai cakupan G1, data kamar masih disimpan di memori tanpa persistensi lokal atau jaringan.

### 3. Deklarasi AI
- Dibantu oleh **Antigravity (Gemini 4 Hydrogen)** untuk audit kepatuhan G1, pemisahan layer data (`RoomRepository`), perbaikan ketahanan tata letak terhadap skala teks 150% dan orientasi landscape, penulisan unit/widget test di `test/widget_test.dart`, serta penyusunan draf `CHANGELOG.md`.
- Seluruh perubahan kode ditinjau dan diverifikasi langsung oleh pengembang sebelum dikomit.

### 4. Video Demo
- Link YouTube (Unlisted, maks. 5 menit): `[TEMPEL_LINK_YOUTUBE_UNLISTED_DI_SINI]`
