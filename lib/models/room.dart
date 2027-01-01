class Room {
  final String id;
  final String roomNumber;
  final String roomType; // e.g. 'Standard', 'Deluxe', 'VIP'
  final int monthlyPrice;
  final String facilities;
  final bool isOccupied;
  final String? photoPath;
  final String? locationLabel;
  final DateTime updatedAt;
  final bool isPendingSync;

  Room({
    required this.id,
    required this.roomNumber,
    required this.roomType,
    required this.monthlyPrice,
    required this.facilities,
    this.isOccupied = false,
    this.photoPath,
    this.locationLabel,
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
    String? photoPath,
    bool clearPhoto = false,
    String? locationLabel,
    bool clearLocation = false,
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
      photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
      locationLabel:
          clearLocation ? null : (locationLabel ?? this.locationLabel),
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
      'photoPath': photoPath,
      'locationLabel': locationLabel,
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
      photoPath: json['photoPath'] as String?,
      locationLabel: json['locationLabel'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      isPendingSync: json['isPendingSync'] == true,
    );
  }

  /// Parses a price string that may contain thousand separators like `1.500.000`.
  static int? parsePrice(String raw) {
    final cleaned = raw.trim().replaceAll('.', '').replaceAll(',', '');
    if (cleaned.isEmpty) return null;
    final parsed = int.tryParse(cleaned);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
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
