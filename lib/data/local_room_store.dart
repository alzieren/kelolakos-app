import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/room.dart';

enum MutationType { create, update, delete }

class PendingMutation {
  final MutationType type;
  final String roomId;
  final Room? room;
  final DateTime createdAt;

  PendingMutation({
    required this.type,
    required this.roomId,
    this.room,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().toUtc();

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'roomId': roomId,
        'room': room?.toJson(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory PendingMutation.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'update';
    final type = MutationType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => MutationType.update,
    );
    final rawRoom = json['room'] as Map<String, dynamic>?;
    return PendingMutation(
      type: type,
      roomId: json['roomId'] as String? ?? '',
      room: rawRoom != null ? Room.fromJson(rawRoom) : null,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Persists cached rooms and the offline mutation queue across app restarts.
abstract class LocalRoomStorage {
  Future<List<Room>> loadRooms();
  Future<void> saveRooms(List<Room> rooms);
  Future<List<PendingMutation>> loadQueue();
  Future<void> saveQueue(List<PendingMutation> queue);
}

class SharedPreferencesRoomStorage implements LocalRoomStorage {
  static const _roomsKey = 'kelolakos_cached_rooms_v1';
  static const _queueKey = 'kelolakos_pending_queue_v1';

  @override
  Future<List<Room>> loadRooms() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_roomsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => Room.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveRooms(List<Room> rooms) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _roomsKey,
      jsonEncode(rooms.map((r) => r.toJson()).toList()),
    );
  }

  @override
  Future<List<PendingMutation>> loadQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((item) => PendingMutation.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveQueue(List<PendingMutation> queue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _queueKey,
      jsonEncode(queue.map((m) => m.toJson()).toList()),
    );
  }
}

class InMemoryLocalRoomStorage implements LocalRoomStorage {
  List<Room> _rooms = [];
  List<PendingMutation> _queue = [];

  @override
  Future<List<Room>> loadRooms() async => List<Room>.from(_rooms);

  @override
  Future<void> saveRooms(List<Room> rooms) async {
    _rooms = List<Room>.from(rooms);
  }

  @override
  Future<List<PendingMutation>> loadQueue() async =>
      List<PendingMutation>.from(_queue);

  @override
  Future<void> saveQueue(List<PendingMutation> queue) async {
    _queue = List<PendingMutation>.from(queue);
  }
}
