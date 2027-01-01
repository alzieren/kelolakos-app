import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:p03_kelolakos/data/local_room_store.dart';
import 'package:p03_kelolakos/data/room_repository.dart';
import 'package:p03_kelolakos/models/auth_user.dart';
import 'package:p03_kelolakos/models/room.dart';
import 'package:p03_kelolakos/services/api_client.dart';
import 'package:p03_kelolakos/services/api_exception.dart';
import 'package:p03_kelolakos/services/auth_storage.dart';
import 'package:p03_kelolakos/services/device_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeConnectivityWatcher implements ConnectivityWatcher {
  final _controller = StreamController<bool>.broadcast();

  @override
  Stream<bool> get onOnlineChanged => _controller.stream;

  void emitOnline(bool online) => _controller.add(online);

  Future<void> dispose() => _controller.close();
}

class _DomainFakeBackend {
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
  bool forceConflictOnPatch = false;
  bool forceUnauthorized = false;

  ApiClient createClient() {
    return ApiClient(
      baseUrl: 'http://localhost:8080',
      httpClient: MockClient((request) async {
        if (isOffline) {
          throw http.ClientException('Connection refused', request.url);
        }

        if (forceUnauthorized ||
            request.headers['Authorization'] != 'Bearer valid-token') {
          return http.Response(
            jsonEncode({
              'code': 'TOKEN_EXPIRED',
              'message': 'Sesi Anda telah berakhir.',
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
                'message': 'Nomor kamar "error" ditolak server.',
              }),
              422,
            );
          }
          // Do not overwrite existing ID on POST.
          if (rooms.any((r) => r['id'] == body['id'])) {
            body['id'] = 'KOS-${200 + rooms.length + 1}';
          }
          rooms.add(body);
          return http.Response(jsonEncode({'room': body}), 201);
        }

        if (request.url.path.startsWith('/rooms/') &&
            request.method == 'PATCH') {
          final id = request.url.path.substring('/rooms/'.length);
          final idx = rooms.indexWhere((r) => r['id'] == id);
          if (idx == -1) {
            return http.Response(jsonEncode({'message': 'Not found'}), 404);
          }
          if (forceConflictOnPatch) {
            return http.Response(
              jsonEncode({
                'code': 'CONFLICT_STALE_DATA',
                'message': 'Versi server lebih baru.',
                'serverRoom': {
                  ...rooms[idx],
                  'isOccupied': true,
                  'updatedAt': '2027-01-01T00:00:00Z',
                },
              }),
              409,
            );
          }
          final body = jsonDecode(request.body) as Map<String, dynamic>;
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

Future<RoomRepository> _buildRepo(
  _DomainFakeBackend backend, {
  ConnectivityWatcher? connectivityWatcher,
}) async {
  final auth = InMemoryAuthStorage();
  await auth.saveSession(
    const AuthSession(
      token: 'valid-token',
      user: AuthUser(id: 'USR-1', name: 'Admin', email: 'admin@kelolakos.id'),
    ),
  );
  final repo = RoomRepository(
    apiClient: backend.createClient(),
    localStorage: InMemoryLocalRoomStorage(),
    authStorage: auth,
    connectivityWatcher: connectivityWatcher,
  );
  await repo.initialize();
  return repo;
}

void main() {
  group('Domain & Logic Tests (G3)', () {
    test('Room.parsePrice menerima pemisah ribuan dan menolak input invalid', () {
      expect(Room.parsePrice('1.500.000'), 1500000);
      expect(Room.parsePrice('2,200,000'), 2200000);
      expect(Room.parsePrice('750000'), 750000);
      expect(Room.parsePrice('0'), isNull);
      expect(Room.parsePrice('-1000'), isNull);
      expect(Room.parsePrice('abc'), isNull);
      expect(Room.parsePrice('   '), isNull);
    });

    test('State terpusat RoomRepository menyaring kamar sesuai filter dan query', () async {
      final backend = _DomainFakeBackend();
      backend.rooms.add({
        'id': 'KOS-102',
        'roomNumber': '102',
        'roomType': 'VIP',
        'monthlyPrice': 2200000,
        'facilities': 'AC, Smart TV',
        'isOccupied': true,
        'updatedAt': '2026-12-06T00:00:00Z',
      });

      final repo = await _buildRepo(backend);
      expect(repo.totalCount, 2);
      expect(repo.availableCount, 1);
      expect(repo.occupiedCount, 1);

      repo.setSelectedFilter('Terisi');
      expect(repo.filteredRooms.length, 1);
      expect(repo.filteredRooms.first.roomNumber, '102');

      repo.setSelectedFilter('Semua');
      repo.setSearchQuery('smart tv');
      expect(repo.filteredRooms.length, 1);
      expect(repo.filteredRooms.first.roomType, 'VIP');
    });

    test('Antrean offline menggabungkan mutasi dan auto-sync saat jaringan pulih', () async {
      final backend = _DomainFakeBackend();
      final watcher = _FakeConnectivityWatcher();
      addTearDown(watcher.dispose);

      final repo = await _buildRepo(backend, connectivityWatcher: watcher);

      backend.isOffline = true;
      await repo.addRoom(
        Room(
          id: 'KOS-A',
          roomNumber: 'A1',
          roomType: 'Standard',
          monthlyPrice: 1000000,
          facilities: 'WiFi',
        ),
      );
      await repo.addRoom(
        Room(
          id: 'KOS-B',
          roomNumber: 'B1',
          roomType: 'Deluxe',
          monthlyPrice: 1500000,
          facilities: 'AC',
        ),
      );
      await repo.updateRoom(
        repo.rooms.firstWhere((r) => r.id == 'KOS-A').copyWith(isOccupied: true),
      );
      await repo.deleteRoom('KOS-B');

      // create(A)+update(A) coalesces to 1; create(B)+delete(B) cancels out.
      expect(repo.pendingCount, 1);

      // Simulate real connectivity returning -> triggers auto-sync.
      backend.isOffline = false;
      watcher.emitOnline(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(repo.pendingCount, 0);
      expect(backend.rooms.any((r) => r['roomNumber'] == 'A1'), isTrue);
      expect(backend.rooms.any((r) => r['roomNumber'] == 'B1'), isFalse);
    });

    test('Konflik 409 menerapkan versi server (Last-Write-Wins)', () async {
      final backend = _DomainFakeBackend();
      final repo = await _buildRepo(backend);

      backend.forceConflictOnPatch = true;
      final room = repo.rooms.first.copyWith(isOccupied: false);
      await repo.updateRoom(room);

      expect(repo.rooms.first.isOccupied, isTrue);
      expect(repo.statusNotice, contains('Last-Write-Wins'));
    });

    test('Token 401 saat sync mempertahankan sisa antrean dan memicu sessionExpired', () async {
      final backend = _DomainFakeBackend();
      final repo = await _buildRepo(backend);

      backend.isOffline = true;
      await repo.addRoom(
        Room(
          id: 'KOS-901',
          roomNumber: '901',
          roomType: 'VIP',
          monthlyPrice: 2000000,
          facilities: 'AC',
        ),
      );
      expect(repo.pendingCount, 1);

      backend.isOffline = false;
      backend.forceUnauthorized = true;
      await repo.refreshFromServer();

      expect(repo.lastError?.type, ApiErrorType.sessionExpired);
      expect(repo.pendingCount, 1);
    });

    test('SharedPreferencesRoomStorage menyimpan dan memuat kamar serta antrean', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = SharedPreferencesRoomStorage();
      final room = Room(
        id: 'KOS-501',
        roomNumber: '501',
        roomType: 'Deluxe',
        monthlyPrice: 1800000,
        facilities: 'AC, WiFi',
        locationLabel: '-6.2, 106.8',
      );
      await storage.saveRooms([room]);
      await storage.saveQueue([
        PendingMutation(
          type: MutationType.create,
          roomId: room.id,
          room: room,
        ),
      ]);

      final loadedRooms = await storage.loadRooms();
      final loadedQueue = await storage.loadQueue();
      expect(loadedRooms.length, 1);
      expect(loadedRooms.first.locationLabel, '-6.2, 106.8');
      expect(loadedQueue.length, 1);
      expect(loadedQueue.first.type, MutationType.create);
    });

    test('Item ditolak 422 saat sync dibuang dari antrean dan daftar disegarkan', () async {
      final backend = _DomainFakeBackend();
      final repo = await _buildRepo(backend);

      await repo.setSimulatedOffline(true);
      await repo.addRoom(
        Room(
          id: 'KOS-ERR',
          roomNumber: 'error',
          roomType: 'Standard',
          monthlyPrice: 1000000,
          facilities: 'WiFi',
        ),
      );
      expect(repo.pendingCount, 1);

      await repo.setSimulatedOffline(false);
      expect(repo.pendingCount, 0);
      expect(repo.lastError?.type, ApiErrorType.validationRejected);
      expect(repo.rooms.any((r) => r.roomNumber == 'error'), isFalse);
    });
  });
}
