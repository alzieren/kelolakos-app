class Room {
  final String id;
  final String roomNumber;
  final String roomType; // e.g. 'Standard', 'Deluxe', 'VIP'
  final int monthlyPrice;
  final String facilities;
  final bool isOccupied;
  final DateTime updatedAt;
  final bool isPendingSync;

  Room({
    required this.id,
    required this.roomNumber,
    required this.roomType,
    required this.monthlyPrice,
    required this.facilities,
    this.isOccupied = false,
    DateTime? updatedAt,
    this.isPendingSync = false,
  }) : updatedAt = updatedAt ?? DateTime.now().toUtc();

  Room copyWith({
    String? id,
    String? roomNumber,
    String? roomType,
    int? monthlyPrice,
    String? facilities,
    bool? isOccupied,
    DateTime? updatedAt,
    bool? isPendingSync,
  }) {
    return Room(
      id: id ?? this.id,
      roomNumber: roomNumber ?? this.roomNumber,
      roomType: roomType ?? this.roomType,
      monthlyPrice: monthlyPrice ?? this.monthlyPrice,
      facilities: facilities ?? this.facilities,
      isOccupied: isOccupied ?? this.isOccupied,
      updatedAt: updatedAt ?? this.updatedAt,
      isPendingSync: isPendingSync ?? this.isPendingSync,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'roomNumber': roomNumber,
      'roomType': roomType,
      'monthlyPrice': monthlyPrice,
      'facilities': facilities,
      'isOccupied': isOccupied,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'isPendingSync': isPendingSync,
    };
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String? ?? '',
      roomNumber: json['roomNumber'] as String? ?? '',
      roomType: json['roomType'] as String? ?? 'Standard',
      monthlyPrice: (json['monthlyPrice'] as num?)?.toInt() ?? 0,
      facilities: json['facilities'] as String? ?? '',
      isOccupied: json['isOccupied'] == true,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      isPendingSync: json['isPendingSync'] == true,
    );
  }

  String get formattedPrice {
    return monthlyPrice.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  List<String> get facilityList {
    return facilities
        .split(',')
        .map((f) => f.trim())
        .where((f) => f.isNotEmpty)
        .toList();
  }
}
