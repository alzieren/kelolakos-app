import 'package:flutter/material.dart';
import '../data/room_repository.dart';
import '../models/room.dart';
import '../services/api_exception.dart';
import '../utils/facility_icons.dart';

class RoomDetailResult {
  final Room room;
  final bool deleted;

  const RoomDetailResult({
    required this.room,
    this.deleted = false,
  });
}

class RoomDetailScreen extends StatefulWidget {
  final Room room;
  final RoomRepository? repository;

  const RoomDetailScreen({
    super.key,
    required this.room,
    this.repository,
  });

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  late Room _currentRoom;
  bool _hasChanged = false;

  @override
  void initState() {
    super.initState();
    _currentRoom = widget.room;
  }

  Future<void> _toggleStatus() async {
    final nextRoom = _currentRoom.copyWith(
      isOccupied: !_currentRoom.isOccupied,
    );
    setState(() {
      _currentRoom = nextRoom;
      _hasChanged = true;
    });

    // Persist immediately so force-closing does not lose the status change.
    if (widget.repository != null) {
      try {
        await widget.repository!.updateRoom(nextRoom);
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.message),
              backgroundColor: const Color(0xFFE11D48),
            ),
          );
        }
        return;
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              _currentRoom.isOccupied ? Icons.person_rounded : Icons.check_circle_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _currentRoom.isOccupied
                    ? 'Status diubah: Kamar ditandai Terisi'
                    : 'Status diubah: Kamar ditandai Tersedia',
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _currentRoom.isOccupied ? const Color(0xFFE11D48) : const Color(0xFF059669),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus Kamar ${_currentRoom.roomNumber}?'),
        content: const Text(
          'Data kamar akan dihapus dari penyimpanan lokal dan server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.pop(
        context,
        RoomDetailResult(room: _currentRoom, deleted: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOccupied = _currentRoom.isOccupied;
    final facilities = _currentRoom.facilityList;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        Navigator.pop(
          context,
          _hasChanged ? RoomDetailResult(room: _currentRoom) : null,
        );
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
            onPressed: () => Navigator.pop(
              context,
              _hasChanged ? RoomDetailResult(room: _currentRoom) : null,
            ),
          ),
          title: Text(
            'Detail Kamar ${_currentRoom.roomNumber}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Hapus Kamar',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE11D48)),
              onPressed: _confirmDelete,
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Hero Header Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF312E81), Color(0xFF4F46E5)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Tipe: ${_currentRoom.roomType}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isOccupied
                                      ? const Color(0xFFE11D48)
                                      : const Color(0xFF10B981),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isOccupied ? Icons.person_rounded : Icons.check_circle_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isOccupied ? 'Sedang Terisi' : 'Tersedia',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Kamar ${_currentRoom.roomNumber}',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'ID Sistem: ${_currentRoom.id}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              const Text(
                                'Tarif Sewa Bulanan',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                'Rp ${_currentRoom.formattedPrice} / bln',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Fasilitas Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.stars_rounded, color: Color(0xFF4F46E5), size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Fasilitas Ruangan',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: facilities.map((f) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(facilityIconFor(f), size: 16, color: const Color(0xFF4F46E5)),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      f,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Detail Row Specs
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ringkasan Informasi',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildInfoItem(
                          icon: Icons.meeting_room_outlined,
                          title: 'Nomor Kamar',
                          value: _currentRoom.roomNumber,
                          iconColor: const Color(0xFF2563EB),
                          iconBg: const Color(0xFFEFF6FF),
                        ),
                        const Divider(height: 20, color: Color(0xFFF1F5F9)),
                        _buildInfoItem(
                          icon: Icons.category_outlined,
                          title: 'Tipe Kamar',
                          value: _currentRoom.roomType,
                          iconColor: const Color(0xFF7C3AED),
                          iconBg: const Color(0xFFF5F3FF),
                        ),
                        const Divider(height: 20, color: Color(0xFFF1F5F9)),
                        _buildInfoItem(
                          icon: Icons.verified_outlined,
                          title: 'Status Hunian',
                          value: isOccupied ? 'Sedang Ditempati' : 'Kosong (Tersedia untuk disewa)',
                          iconColor: isOccupied ? const Color(0xFFE11D48) : const Color(0xFF059669),
                          iconBg: isOccupied ? const Color(0xFFFFF1F2) : const Color(0xFFECFDF5),
                        ),
                        const Divider(height: 20, color: Color(0xFFF1F5F9)),
                        _buildInfoItem(
                          icon: Icons.tag_rounded,
                          title: 'ID Sistem',
                          value: _currentRoom.id,
                          iconColor: const Color(0xFF64748B),
                          iconBg: const Color(0xFFF1F5F9),
                        ),
                        if (_currentRoom.locationLabel != null) ...[
                          const Divider(height: 20, color: Color(0xFFF1F5F9)),
                          _buildInfoItem(
                            icon: Icons.location_on_outlined,
                            title: 'Koordinat Lokasi',
                            value: _currentRoom.locationLabel!,
                            iconColor: const Color(0xFF0284C7),
                            iconBg: const Color(0xFFE0F2FE),
                          ),
                        ],
                        if (_currentRoom.photoPath != null) ...[
                          const Divider(height: 20, color: Color(0xFFF1F5F9)),
                          _buildInfoItem(
                            icon: Icons.photo_camera_outlined,
                            title: 'Berkas Foto Kamar',
                            value: _currentRoom.photoPath!,
                            iconColor: const Color(0xFF9333EA),
                            iconBg: const Color(0xFFFAF5FF),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Interactive Status Switch Button
                  ElevatedButton.icon(
                    onPressed: _toggleStatus,
                    icon: Icon(
                      isOccupied ? Icons.how_to_reg_rounded : Icons.person_add_alt_1_rounded,
                      size: 20,
                    ),
                    label: Text(
                      isOccupied
                          ? 'Tandai Sebagai Kosong (Tersedia)'
                          : 'Tandai Sebagai Terisi (Ditempati)',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: isOccupied ? const Color(0xFF059669) : const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Return CTA
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(
                      context,
                      _hasChanged ? RoomDetailResult(room: _currentRoom) : null,
                    ),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text(
                      'Kembali ke Daftar Kamar',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      foregroundColor: const Color(0xFF475569),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    onPressed: _confirmDelete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text(
                      'Hapus Kamar',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      foregroundColor: const Color(0xFFE11D48),
                      side: const BorderSide(color: Color(0xFFFECDD3)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

  Widget _buildInfoItem({
    required IconData icon,
    required String title,
    required String value,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

