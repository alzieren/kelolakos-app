import 'dart:collection';
import 'package:flutter/foundation.dart';
import '../models/room.dart';

/// Holds and manages the in-memory list of boarding house rooms,
/// keeping data storage separated from UI widgets.
class RoomRepository extends ChangeNotifier {
  final List<Room> _rooms = [
    const Room(
      id: 'KOS-101',
      roomNumber: '101',
      roomType: 'Standard',
      monthlyPrice: 1200000,
      facilities: 'Kasur Single, Lemari, Meja Belajar, WiFi',
      isOccupied: true,
    ),
    const Room(
      id: 'KOS-102',
      roomNumber: '102',
      roomType: 'Deluxe',
      monthlyPrice: 1600000,
      facilities: 'AC, Kasur Queen, Kamar Mandi Dalam, Water Heater, WiFi',
      isOccupied: false,
    ),
    const Room(
      id: 'KOS-201',
      roomNumber: '201',
      roomType: 'VIP',
      monthlyPrice: 2200000,
      facilities: 'AC, Smart TV, Balkon Pribadi, Kulkas Mini, WiFi Cepat',
      isOccupied: false,
    ),
  ];

  int _nextSequence = 202;

  UnmodifiableListView<Room> get rooms => UnmodifiableListView(_rooms);

  int get totalCount => _rooms.length;

  int get availableCount => _rooms.where((r) => !r.isOccupied).length;

  int get occupiedCount => _rooms.where((r) => r.isOccupied).length;

  String generateRoomId() {
    final id = 'KOS-$_nextSequence';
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
        final matchNumber = room.roomNumber.toLowerCase().contains(normalizedQuery);
        final matchType = room.roomType.toLowerCase().contains(normalizedQuery);
        final matchFac = room.facilities.toLowerCase().contains(normalizedQuery);
        return matchNumber || matchType || matchFac;
      }
      return true;
    }).toList();
  }

  void addRoom(Room room) {
    _rooms.add(room);
    notifyListeners();
  }

  void updateRoom(Room updatedRoom) {
    final index = _rooms.indexWhere((r) => r.id == updatedRoom.id);
    if (index != -1) {
      _rooms[index] = updatedRoom;
      notifyListeners();
    }
  }
}
