import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:p03_kelolakos/data/local_room_store.dart';
import 'package:p03_kelolakos/data/room_repository.dart';
import 'package:p03_kelolakos/main.dart';
import 'package:p03_kelolakos/models/auth_user.dart';
import 'package:p03_kelolakos/models/room.dart';
import 'package:p03_kelolakos/services/api_client.dart';
import 'package:p03_kelolakos/services/auth_storage.dart';

class _FakeBackend {
  final List<Map<String, dynamic>> rooms = [
    {
      'id': 'KOS-101',
      'roomNumber': '101',
      'roomType': 'Standard',
      'monthlyPrice': 1200000,
      'facilities': 'Kasur Single, Lemari, WiFi',
      'isOccupied': true,
      'updatedAt': '2026-12-06T00:00:00Z',
    },
  ];
  bool isOffline = false;
  bool forceUnauthorized = false;

  ApiClient createClient() {
    return ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClient: MockClient((request) async {
        if (isOffline) {
          throw http.ClientException('Connection refused', request.url);
        }

        if (request.url.path == '/auth/login' && request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'token': 'valid-token-123',
              'user': {
                'id': 'USR-1',
                'name': 'Pengelola Kos',
                'email': 'admin@kelolakos.id',
              },
            }),
            200,
          );
        }

        if (forceUnauthorized ||
            request.headers['Authorization'] != 'Bearer valid-token-123') {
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
          if ((body['roomNumber'] as String? ?? '').toLowerCase() == 'error') {
            return http.Response(
              jsonEncode({
                'code': 'REJECTED_BY_SERVER',
                'message': 'Nomor kamar "error" ditolak oleh aturan server.',
              }),
              422,
            );
          }
          rooms.add(body);
          return http.Response(jsonEncode({'room': body}), 201);
        }

        if (request.url.path.startsWith('/rooms/') &&
            request.method == 'PATCH') {
          final id = request.url.path.substring('/rooms/'.length);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final idx = rooms.indexWhere((r) => r['id'] == id);
          if (idx == -1) {
            return http.Response(
              jsonEncode({'message': 'Not found'}),
              404,
            );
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

Future<RoomRepository> _createAuthenticatedRepo(_FakeBackend backend) async {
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
  );
  await repo.initialize();
  return repo;
}

void main() {
  testWidgets('Alur utama: tambah kamar dan ubah status 3x tanpa crash',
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

    expect(find.text('KelolaKos'), findsOneWidget);
    expect(find.text('Kamar 101'), findsOneWidget);

    for (var i = 1; i <= 3; i++) {
      await tester.tap(find.text('Tambah Kamar'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nomor / Nama Kamar *'),
        '30$i',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Harga Sewa per Bulan (Rp) *'),
        '1500000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Fasilitas Kamar *'),
        'AC, WiFi',
      );

      await tester.ensureVisible(find.text('Simpan Kamar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Kamar'));
      await tester.pumpAndSettle();

      final roomTitle = find.text('Kamar 30$i');
      await tester.scrollUntilVisible(
        roomTitle,
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(roomTitle, findsOneWidget);
      await tester.ensureVisible(roomTitle);
      await tester.pumpAndSettle();
      await tester.tap(roomTitle);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Tandai Sebagai Terisi (Ditempati)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tandai Sebagai Terisi (Ditempati)'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Kembali ke Daftar Kamar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kembali ke Daftar Kamar'));
      await tester.pumpAndSettle();
    }

    expect(repository.totalCount, 4);
    expect(backend.rooms.length, 4);
  });

  testWidgets('Offline: perubahan disimpan ke antrean lalu sync saat online',
      (WidgetTester tester) async {
    final backend = _FakeBackend();
    final localStore = InMemoryLocalRoomStorage();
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
      localStorage: localStore,
      authStorage: authStorage,
    );
    await repo.initialize();
    expect(repo.totalCount, 1);

    // Matikan jaringan lalu tambah kamar offline
    backend.isOffline = true;
    await repo.addRoom(
      Room(
        id: 'KOS-999',
        roomNumber: '999',
        roomType: 'VIP',
        monthlyPrice: 2500000,
        facilities: 'AC, WiFi',
      ),
    );
    expect(repo.isOffline, isTrue);
    expect(repo.pendingCount, 1);
    expect(repo.rooms.last.isPendingSync, isTrue);

    // Simulasikan aplikasi ditutup lalu dibuka lagi saat masih offline
    final reopenedRepo = RoomRepository(
      apiClient: backend.createClient(),
      localStorage: localStore,
      authStorage: authStorage,
    );
    await reopenedRepo.initialize();
    expect(reopenedRepo.isAuthenticated, isTrue);
    expect(reopenedRepo.totalCount, 2);
    expect(reopenedRepo.pendingCount, 1);

    // Koneksi pulih -> sync ulang
    backend.isOffline = false;
    await reopenedRepo.refreshFromServer();
    expect(reopenedRepo.pendingCount, 0);
    expect(reopenedRepo.rooms.last.isPendingSync, isFalse);
    expect(backend.rooms.length, 2);
  });

  testWidgets('Error dibedakan: token rusak 401 tampilkan sesi berakhir',
      (WidgetTester tester) async {
    final backend = _FakeBackend();
    final repo = await _createAuthenticatedRepo(backend);

    await tester.pumpWidget(
      KelolaKosApp(repository: repo, autoInitialize: false),
    );
    await tester.pumpAndSettle();

    await repo.corruptTokenForTesting();
    await repo.refreshFromServer();
    await tester.pumpAndSettle();

    expect(find.textContaining('Sesi Anda telah berakhir'), findsOneWidget);
    expect(find.text('Masuk Ulang'), findsOneWidget);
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
