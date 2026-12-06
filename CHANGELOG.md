# Changelog

Semua perubahan penting pada proyek **KelolaKos** dicatat di berkas ini.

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
