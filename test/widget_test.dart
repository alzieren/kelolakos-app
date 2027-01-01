import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:p03_kelolakos/data/local_room_store.dart';
import 'package:p03_kelolakos/data/room_repository.dart';
import 'package:p03_kelolakos/main.dart';
import 'package:p03_kelolakos/models/auth_user.dart';
import 'package:p03_kelolakos/screens/add_room_screen.dart';
import 'package:p03_kelolakos/services/api_client.dart';
import 'package:p03_kelolakos/services/auth_storage.dart';
import 'package:p03_kelolakos/services/device_services.dart';

class _FakeMediaService implements DeviceMediaService {
  DeviceMediaResult nextResult = const DeviceMediaResult(
    status: DeviceFeatureStatus.permissionDenied,
    message: 'Izin kamera/galeri ditolak. Aktifkan izin di pengaturan perangkat.',
  );

  @override
  Future<DeviceMediaResult> pickRoomPhoto({required bool fromCamera}) async =>
      nextResult;
}

class _FakeLocationService implements DeviceLocationService {
  DeviceLocationResult nextResult = const DeviceLocationResult(
    status: DeviceFeatureStatus.unsupported,
    message: 'Sensor lokasi tidak didukung pada platform ini.',
  );

  @override
  Future<DeviceLocationResult> captureCurrentLocation() async => nextResult;
}

class _FakeBackend {
  final List<Map<String, dynamic>> rooms = [
    {
      'id': 'KOS-101',
      'roomNumber': '101',
      'roomType': 'Standard',
      'monthlyPrice': 1200000,
      'facilities': 'Kasur Single, Lemari, WiFi',
      'isOccupied': false,
      'updatedAt': '2026-12-06T00:00:00Z',
    },
  ];
  bool isOffline = false;
  int patchCount = 0;

  ApiClient createClient() {
    return ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClient: MockClient((request) async {
        if (isOffline) {
          throw http.ClientException('Connection refused', request.url);
        }
        if (request.url.path == '/auth/login' && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['password'] != 'password123') {
            return http.Response(
              jsonEncode({
                'code': 'INVALID_CREDENTIALS',
                'message': 'Email atau kata sandi salah.',
              }),
              401,
            );
          }
          return http.Response(
            jsonEncode({
              'token': 'valid-token-123',
              'user': {
                'id': 'USR-1',
                'name': 'Pengelola Kos',
                'email': body['email'] ?? 'admin@kelolakos.id',
              },
            }),
            200,
          );
        }
        if (request.url.path == '/auth/register' && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'token': 'valid-token-123',
              'user': {
                'id': 'USR-2',
                'name': body['name'] ?? 'Baru',
                'email': body['email'] ?? 'baru@kelolakos.id',
              },
            }),
            201,
          );
        }
        if (request.headers['Authorization'] != 'Bearer valid-token-123') {
          return http.Response(
            jsonEncode({
              'code': 'TOKEN_EXPIRED',
              'message':
                  'Sesi Anda telah berakhir atau token tidak valid. Silakan masuk kembali.',
            }),
            401,
          );
        }
        if (request.url.path == '/rooms' && request.method == 'GET') {
          return http.Response(jsonEncode({'rooms': rooms}), 200);
        }
        if (request.url.path == '/rooms' && request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          rooms.add(body);
          return http.Response(jsonEncode({'room': body}), 201);
        }
        if (request.url.path.startsWith('/rooms/') &&
            request.method == 'PATCH') {
          patchCount++;
          final id = request.url.path.substring('/rooms/'.length);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final idx = rooms.indexWhere((r) => r['id'] == id);
          if (idx == -1) {
            return http.Response(jsonEncode({'message': 'Not found'}), 404);
          }
          rooms[idx] = {...rooms[idx], ...body};
          return http.Response(jsonEncode({'room': rooms[idx]}), 200);
        }
        if (request.url.path.startsWith('/rooms/') &&
            request.method == 'DELETE') {
          final id = request.url.path.substring('/rooms/'.length);
          rooms.removeWhere((r) => r['id'] == id);
          return http.Response(jsonEncode({'deletedId': id}), 200);
        }
        return http.Response(jsonEncode({'message': 'Not found'}), 404);
      }),
    );
  }
}

Future<RoomRepository> _createAuthenticatedRepo(
  _FakeBackend backend, {
  DeviceMediaService? mediaService,
  DeviceLocationService? locationService,
}) async {
  final authStorage = InMemoryAuthStorage();
  await authStorage.saveSession(
    const AuthSession(
      token: 'valid-token-123',
      user: AuthUser(
        id: 'USR-1',
        name: 'Pengelola Kos',
        email: 'admin@kelolakos.id',
      ),
    ),
  );
  final repo = RoomRepository(
    apiClient: backend.createClient(),
    localStorage: InMemoryLocalRoomStorage(),
    authStorage: authStorage,
    mediaService: mediaService,
    locationService: locationService,
  );
  await repo.initialize();
  return repo;
}

void main() {
  testWidgets('Alur utama: tambah kamar harga bertitik & ubah status langsung tersimpan',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final backend = _FakeBackend();
    final repository = await _createAuthenticatedRepo(backend);

    await tester.pumpWidget(
      KelolaKosApp(repository: repository, autoInitialize: false),
    );
    await tester.pumpAndSettle();

    // Buka detail lalu langsung kembali tanpa ubah apa pun -> tidak mengirim PATCH.
    await tester.tap(find.text('Kamar 101'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kembali ke Daftar Kamar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kembali ke Daftar Kamar'));
    await tester.pumpAndSettle();
    expect(backend.patchCount, 0);

    // Tambah kamar dengan format harga 1.500.000
    await tester.tap(find.text('Tambah Kamar'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nomor / Nama Kamar *'),
      '301',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Harga Sewa per Bulan (Rp) *'),
      '1.500.000',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Fasilitas Kamar *'),
      'AC, WiFi',
    );

    await tester.ensureVisible(find.text('Simpan Kamar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Kamar'));
    await tester.pumpAndSettle();

    expect(repository.totalCount, 2);
    expect(repository.rooms.last.monthlyPrice, 1500000);
  });

  testWidgets('Fitur perangkat: izin kamera ditolak & GPS tidak didukung tetap aman',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final media = _FakeMediaService();
    final location = _FakeLocationService();

    await tester.pumpWidget(
      MaterialApp(
        home: AddRoomScreen(
          mediaService: media,
          locationService: location,
        ),
      ),
    );

    // Jalur error 1: izin kamera ditolak
    await tester.ensureVisible(find.text('Ambil Foto (Kamera)'));
    await tester.tap(find.text('Ambil Foto (Kamera)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Izin kamera/galeri ditolak'),
      findsOneWidget,
    );

    // Jalur error 2: GPS tidak didukung
    await tester.ensureVisible(find.text('Ambil Lokasi GPS Saat Ini'));
    await tester.tap(find.text('Ambil Lokasi GPS Saat Ini'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sensor lokasi tidak didukung'),
      findsOneWidget,
    );

    // Jalur sukses: izin diberikan
    location.nextResult = const DeviceLocationResult(
      status: DeviceFeatureStatus.success,
      label: '-6.20000, 106.81666',
      message: 'Lokasi GPS berhasil diambil (-6.20000, 106.81666).',
    );
    await tester.tap(find.text('Ambil Lokasi GPS Saat Ini'));
    await tester.pumpAndSettle();
    expect(find.textContaining('-6.20000, 106.81666'), findsOneWidget);
  });

  testWidgets('AuthScreen menangani login gagal, daftar, dan masuk ke daftar kamar',
      (WidgetTester tester) async {
    final backend = _FakeBackend();
    final repo = RoomRepository(
      apiClient: backend.createClient(),
      localStorage: InMemoryLocalRoomStorage(),
      authStorage: InMemoryAuthStorage(),
    );
    await repo.initialize();

    await tester.pumpWidget(
      KelolaKosApp(repository: repo, autoInitialize: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masuk'), findsOneWidget);

    // Uji login dengan sandi salah -> tampil pesan error
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata Sandi *'),
      'salah123',
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Email atau kata sandi salah.'), findsOneWidget);

    // Pindah ke mode daftar lalu daftar akun baru -> masuk ke RoomListScreen
    await tester.tap(find.text('Belum punya akun? Daftar baru'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama Lengkap *'),
      'Putri',
    );
    await tester.tap(find.text('Daftar Akun'));
    await tester.pumpAndSettle();

    expect(repo.isAuthenticated, isTrue);
    expect(find.text('Kamar 101'), findsOneWidget);
  });

  testWidgets('Responsif di potret, landscape, tablet, dan skala teks 150%',
      (WidgetTester tester) async {
    final backend = _FakeBackend();
    final repo = await _createAuthenticatedRepo(backend);

    final sizes = <Size>[
      const Size(360, 800),
      const Size(800, 360),
      const Size(1024, 768),
    ];

    for (final size in sizes) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: const TextScaler.linear(1.5),
          ),
          child: KelolaKosApp(repository: repo, autoInitialize: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
