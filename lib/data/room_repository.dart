import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import '../models/auth_user.dart';
import '../models/room.dart';
import '../services/api_client.dart';
import '../services/api_exception.dart';
import '../services/auth_storage.dart';
import '../services/device_services.dart';
import 'local_room_store.dart';

/// Centralized application state & data coordinator:
/// manages REST API calls, secure auth session persistence,
/// local room caching, offline mutation queue, search/filter state,
/// and device services (media & GPS location).
class RoomRepository extends ChangeNotifier {
  final ApiClient _api;
  final LocalRoomStorage _localStore;
  final AuthStorage _authStorage;
  final DeviceMediaService mediaService;
  final DeviceLocationService locationService;
  final ConnectivityWatcher? connectivityWatcher;

  StreamSubscription<bool>? _connectivitySub;

  List<Room> _rooms = [];
  List<PendingMutation> _queue = [];
  AuthSession? _session;
  int _nextSequence = 202;

  String _searchQuery = '';
  String _selectedFilter = 'Semua'; // 'Semua', 'Tersedia', 'Terisi'

  bool _isInitializing = true;
  bool _isBusy = false;
  bool _isOffline = false;
  bool _simulatedOffline = false;
  ApiException? _lastError;
  String? _statusNotice;

  RoomRepository({
    ApiClient? apiClient,
    LocalRoomStorage? localStorage,
    AuthStorage? authStorage,
    DeviceMediaService? mediaService,
    DeviceLocationService? locationService,
    this.connectivityWatcher,
  })  : _api = apiClient ?? ApiClient(),
        _localStore = localStorage ?? SharedPreferencesRoomStorage(),
        _authStorage = authStorage ?? SecureAuthStorage(),
        mediaService = mediaService ?? ImagePickerMediaService(),
        locationService = locationService ?? GeolocatorLocationService();

  UnmodifiableListView<Room> get rooms => UnmodifiableListView(_rooms);
  UnmodifiableListView<PendingMutation> get pendingMutations =>
      UnmodifiableListView(_queue);

  AuthUser? get currentUser => _session?.user;
  String? get authToken => _session?.token;
  bool get isAuthenticated =>
      _session != null && _session!.token.isNotEmpty;

  String get searchQuery => _searchQuery;
  String get selectedFilter => _selectedFilter;

  bool get isInitializing => _isInitializing;
  bool get isBusy => _isBusy;
  bool get isOffline => _isOffline || _simulatedOffline;
  bool get simulatedOffline => _simulatedOffline;
  int get pendingCount => _queue.length;
  ApiException? get lastError => _lastError;
  String? get statusNotice => _statusNotice;

  int get totalCount => _rooms.length;
  int get availableCount => _rooms.where((r) => !r.isOccupied).length;
  int get occupiedCount => _rooms.where((r) => r.isOccupied).length;

  List<Room> get filteredRooms => filterRooms(
        statusFilter: _selectedFilter,
        searchQuery: _searchQuery,
      );

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedFilter(String filter) {
    if (_selectedFilter == filter) return;
    _selectedFilter = filter;
    notifyListeners();
  }

  String generateRoomId() {
    final suffix = DateTime.now().microsecondsSinceEpoch % 10000;
    final id = 'KOS-$_nextSequence-$suffix';
    _nextSequence++;
    return id;
  }

  List<Room> filterRooms({
    String statusFilter = 'Semua',
    String searchQuery = '',
  }) {
    final normalizedQuery = searchQuery.trim().toLowerCase();
    return _rooms.where((room) {
      if (statusFilter == 'Tersedia' && room.isOccupied) return false;
      if (statusFilter == 'Terisi' && !room.isOccupied) return false;

      if (normalizedQuery.isNotEmpty) {
        final matchNumber =
            room.roomNumber.toLowerCase().contains(normalizedQuery);
        final matchType = room.roomType.toLowerCase().contains(normalizedQuery);
        final matchFac =
            room.facilities.toLowerCase().contains(normalizedQuery);
        return matchNumber || matchType || matchFac;
      }
      return true;
    }).toList();
  }

  void clearNotifications() {
    _lastError = null;
    _statusNotice = null;
    notifyListeners();
  }

  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      _session = await _authStorage.loadSession();
      _rooms = await _localStore.loadRooms();
      _queue = await _localStore.loadQueue();
      _recomputeSequence();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }

    if (isAuthenticated && !_simulatedOffline) {
      await refreshFromServer();
    }

    _connectivitySub ??= connectivityWatcher?.onOnlineChanged.listen((online) {
      if (online &&
          !_simulatedOffline &&
          isAuthenticated &&
          (_queue.isNotEmpty || _isOffline)) {
        refreshFromServer();
      }
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  void _recomputeSequence() {
    var maxNum = 201;
    for (final room in _rooms) {
      final match = RegExp(r'KOS-(\d+)').firstMatch(room.id);
      if (match != null) {
        final n = int.tryParse(match.group(1) ?? '');
        if (n != null && n > maxNum) maxNum = n;
      }
    }
    _nextSequence = maxNum + 1;
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _lastError = null;
    _statusNotice = null;
    notifyListeners();

    try {
      final session = await _api.login(email: email, password: password);
      _session = session;
      _isOffline = false;
      await _authStorage.saveSession(session);
      await refreshFromServer();
    } on ApiException catch (e) {
      _lastError = e;
      if (e.isOffline) _isOffline = true;
      rethrow;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _lastError = null;
    _statusNotice = null;
    notifyListeners();

    try {
      final session = await _api.register(
        name: name,
        email: email,
        password: password,
      );
      _session = session;
      _isOffline = false;
      await _authStorage.saveSession(session);
      await refreshFromServer();
    } on ApiException catch (e) {
      _lastError = e;
      if (e.isOffline) _isOffline = true;
      rethrow;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _session = null;
    _lastError = null;
    _statusNotice = null;
    await _authStorage.clear();
    notifyListeners();
  }

  /// Intentionally corrupts the stored token for G2 session-expiry verification.
  Future<void> corruptTokenForTesting() async {
    if (_session == null) return;
    const corrupted = 'token-rusak-untuk-uji-g2';
    _session = AuthSession(token: corrupted, user: _session!.user);
    await _authStorage.overwriteToken(corrupted);
    _statusNotice = 'Token sengaja dirusak. Coba muat ulang atau ubah data.';
    notifyListeners();
  }

  Future<void> setSimulatedOffline(bool offline) async {
    _simulatedOffline = offline;
    if (offline) {
      _isOffline = true;
      _statusNotice = 'Mode offline aktif. Perubahan akan disimpan ke antrean lokal.';
    } else {
      _isOffline = false;
      _statusNotice = 'Koneksi dipulihkan. Menyinkronkan perubahan...';
      notifyListeners();
      await refreshFromServer();
      return;
    }
    notifyListeners();
  }

  Future<void> refreshFromServer() async {
    if (!isAuthenticated) return;
    if (_simulatedOffline) {
      _isOffline = true;
      notifyListeners();
      return;
    }

    _isBusy = true;
    _lastError = null;
    notifyListeners();

    try {
      if (_queue.isNotEmpty) {
        await _flushQueueInternal();
      }

      // Only overwrite local list from server if queue is empty (no unsynced edits).
      if (_queue.isEmpty) {
        final serverRooms = await _api.fetchRooms(_session!.token);
        _rooms = serverRooms;
        _recomputeSequence();
        await _localStore.saveRooms(_rooms);
      }
      _isOffline = false;
    } on ApiException catch (e) {
      _lastError = e;
      if (e.isOffline) {
        _isOffline = true;
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> addRoom(Room room) async {
    final assignedId = room.id.trim().isEmpty ? generateRoomId() : room.id;
    final pendingRoom = room.copyWith(
      id: assignedId,
      updatedAt: DateTime.now().toUtc(),
      isPendingSync: true,
    );
    _rooms.add(pendingRoom);
    await _localStore.saveRooms(_rooms);
    _lastError = null;
    _statusNotice = null;

    if (_simulatedOffline || !isAuthenticated) {
      _enqueue(PendingMutation(
        type: MutationType.create,
        roomId: pendingRoom.id,
        room: pendingRoom,
      ));
      await _localStore.saveQueue(_queue);
      _isOffline = true;
      _statusNotice =
          'Kamar ${pendingRoom.roomNumber} disimpan lokal (menunggu sync).';
      notifyListeners();
      return;
    }

    try {
      final created = await _api.createRoom(_session!.token, pendingRoom);
      final idx = _rooms.indexWhere((r) => r.id == pendingRoom.id);
      if (idx != -1) {
        _rooms[idx] = created.copyWith(isPendingSync: false);
      }
      _isOffline = false;
      await _localStore.saveRooms(_rooms);
      _statusNotice = 'Kamar ${created.roomNumber} tersimpan ke server.';
      notifyListeners();
    } on ApiException catch (e) {
      _lastError = e;
      if (e.isOffline) {
        _isOffline = true;
        _enqueue(PendingMutation(
          type: MutationType.create,
          roomId: pendingRoom.id,
          room: pendingRoom,
        ));
        await _localStore.saveQueue(_queue);
        _statusNotice =
            'Offline: Kamar ${pendingRoom.roomNumber} masuk antrean sync.';
        notifyListeners();
        return;
      }
      if (e.isSessionExpired) {
        _enqueue(PendingMutation(
          type: MutationType.create,
          roomId: pendingRoom.id,
          room: pendingRoom,
        ));
        await _localStore.saveQueue(_queue);
        notifyListeners();
        rethrow;
      }
      // Server rejected data (e.g. 422): roll back invalid local addition.
      _rooms.removeWhere((r) => r.id == pendingRoom.id);
      await _localStore.saveRooms(_rooms);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateRoom(Room updatedRoom) async {
    final pendingRoom = updatedRoom.copyWith(
      updatedAt: DateTime.now().toUtc(),
      isPendingSync: true,
    );
    final idx = _rooms.indexWhere((r) => r.id == pendingRoom.id);
    if (idx != -1) {
      _rooms[idx] = pendingRoom;
      await _localStore.saveRooms(_rooms);
    }
    _lastError = null;
    _statusNotice = null;

    if (_simulatedOffline || !isAuthenticated) {
      _enqueue(PendingMutation(
        type: MutationType.update,
        roomId: pendingRoom.id,
        room: pendingRoom,
      ));
      await _localStore.saveQueue(_queue);
      _isOffline = true;
      _statusNotice =
          'Perubahan Kamar ${pendingRoom.roomNumber} disimpan lokal (menunggu sync).';
      notifyListeners();
      return;
    }

    try {
      final saved = await _api.updateRoom(_session!.token, pendingRoom);
      final targetIdx = _rooms.indexWhere((r) => r.id == saved.id);
      if (targetIdx != -1) {
        _rooms[targetIdx] = saved.copyWith(isPendingSync: false);
      }
      _isOffline = false;
      await _localStore.saveRooms(_rooms);
      notifyListeners();
    } on ApiException catch (e) {
      _lastError = e;
      if (e.isOffline || e.isSessionExpired) {
        if (e.isOffline) _isOffline = true;
        _enqueue(PendingMutation(
          type: MutationType.update,
          roomId: pendingRoom.id,
          room: pendingRoom,
        ));
        await _localStore.saveQueue(_queue);
        notifyListeners();
        if (e.isSessionExpired) rethrow;
        return;
      }
      if (e.isConflict) {
        _applyConflictResolution(e);
        await _localStore.saveRooms(_rooms);
        notifyListeners();
        return;
      }
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteRoom(String roomId) async {
    _rooms.removeWhere((r) => r.id == roomId);
    await _localStore.saveRooms(_rooms);
    _lastError = null;
    _statusNotice = null;

    if (_simulatedOffline || !isAuthenticated) {
      _enqueue(PendingMutation(
        type: MutationType.delete,
        roomId: roomId,
      ));
      await _localStore.saveQueue(_queue);
      _isOffline = true;
      _statusNotice = 'Penghapusan kamar disimpan di antrean lokal.';
      notifyListeners();
      return;
    }

    try {
      await _api.deleteRoom(_session!.token, roomId);
      _isOffline = false;
      _statusNotice = 'Kamar berhasil dihapus dari server.';
      notifyListeners();
    } on ApiException catch (e) {
      _lastError = e;
      if (e.isOffline || e.isSessionExpired) {
        if (e.isOffline) _isOffline = true;
        _enqueue(PendingMutation(
          type: MutationType.delete,
          roomId: roomId,
        ));
        await _localStore.saveQueue(_queue);
        notifyListeners();
        if (e.isSessionExpired) rethrow;
        return;
      }
      notifyListeners();
      rethrow;
    }
  }

  void _enqueue(PendingMutation mutation) {
    final existingIdx =
        _queue.indexWhere((m) => m.roomId == mutation.roomId);

    if (existingIdx == -1) {
      _queue.add(mutation);
      return;
    }

    final existing = _queue[existingIdx];
    if (existing.type == MutationType.create &&
        mutation.type == MutationType.update) {
      // Coalesce create + update into a single create with latest room data.
      _queue[existingIdx] = PendingMutation(
        type: MutationType.create,
        roomId: mutation.roomId,
        room: mutation.room,
      );
    } else if (existing.type == MutationType.create &&
        mutation.type == MutationType.delete) {
      // Never reached server; drop both create and delete.
      _queue.removeAt(existingIdx);
    } else {
      _queue[existingIdx] = mutation;
    }
  }

  Future<void> _flushQueueInternal() async {
    final remaining = List<PendingMutation>.from(_queue);
    var syncedCount = 0;

    for (final item in List<PendingMutation>.from(remaining)) {
      try {
        switch (item.type) {
          case MutationType.create:
            if (item.room != null) {
              final created =
                  await _api.createRoom(_session!.token, item.room!);
              final idx = _rooms.indexWhere((r) => r.id == item.roomId);
              if (idx != -1) {
                _rooms[idx] = created.copyWith(isPendingSync: false);
              }
            }
          case MutationType.update:
            if (item.room != null) {
              final updated =
                  await _api.updateRoom(_session!.token, item.room!);
              final idx = _rooms.indexWhere((r) => r.id == item.roomId);
              if (idx != -1) {
                _rooms[idx] = updated.copyWith(isPendingSync: false);
              }
            }
          case MutationType.delete:
            await _api.deleteRoom(_session!.token, item.roomId);
        }
        remaining.remove(item);
        syncedCount++;
      } on ApiException catch (e) {
        if (e.isConflict) {
          _applyConflictResolution(e);
          remaining.remove(item);
          syncedCount++;
          continue;
        }
        if (e.isRejected) {
          // Drop permanently invalid item so it does not block the queue.
          remaining.remove(item);
          _lastError = e;
          continue;
        }
        // Offline or sessionExpired: preserve remaining queue!
        _queue = remaining;
        await _localStore.saveQueue(_queue);
        await _localStore.saveRooms(_rooms);
        rethrow;
      }
    }

    _queue = remaining;
    await _localStore.saveQueue(_queue);
    await _localStore.saveRooms(_rooms);
    if (syncedCount > 0) {
      _statusNotice = '$syncedCount perubahan offline berhasil disinkronkan.';
    }
  }

  void _applyConflictResolution(ApiException e) {
    final rawServerRoom = e.payload?['serverRoom'] as Map<String, dynamic>?;
    if (rawServerRoom != null) {
      final serverRoom = Room.fromJson(rawServerRoom).copyWith(
        isPendingSync: false,
      );
      final idx = _rooms.indexWhere((r) => r.id == serverRoom.id);
      if (idx != -1) {
        _rooms[idx] = serverRoom;
      }
      _statusNotice =
          'Konflik pada Kamar ${serverRoom.roomNumber} diselesaikan (Last-Write-Wins: versi server terbaru diterapkan).';
    }
  }
}
