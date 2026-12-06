import 'package:flutter/material.dart';
import '../data/room_repository.dart';
import '../models/room.dart';
import '../services/api_exception.dart';
import '../widgets/room_card.dart';
import 'add_room_screen.dart';
import 'room_detail_screen.dart';

class RoomListScreen extends StatefulWidget {
  final RoomRepository repository;

  const RoomListScreen({
    super.key,
    required this.repository,
  });

  @override
  State<RoomListScreen> createState() => _RoomListScreenState();
}

class _RoomListScreenState extends State<RoomListScreen> {
  String _searchQuery = '';
  String _selectedFilter = 'Semua'; // 'Semua', 'Tersedia', 'Terisi'
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSnack(String message, {Color color = const Color(0xFF059669)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _navigateToAddRoom() async {
    final newRoom = await Navigator.push<Room>(
      context,
      MaterialPageRoute(
        builder: (context) => AddRoomScreen(
          roomId: widget.repository.generateRoomId(),
        ),
      ),
    );

    if (newRoom != null) {
      try {
        await widget.repository.addRoom(newRoom);
        if (widget.repository.isOffline) {
          _showSnack(
            'Offline: Kamar ${newRoom.roomNumber} disimpan lokal & masuk antrean sync.',
            color: const Color(0xFFD97706),
          );
        } else {
          _showSnack('Kamar ${newRoom.roomNumber} berhasil ditambahkan!');
        }
      } on ApiException catch (e) {
        final color = e.isSessionExpired || e.isRejected
            ? const Color(0xFFE11D48)
            : const Color(0xFFD97706);
        _showSnack(e.message, color: color);
      }
    }
  }

  Future<void> _navigateToDetail(Room room) async {
    final result = await Navigator.push<RoomDetailResult>(
      context,
      MaterialPageRoute(
        builder: (context) => RoomDetailScreen(room: room),
      ),
    );

    if (result == null) return;

    try {
      if (result.deleted) {
        await widget.repository.deleteRoom(result.room.id);
        _showSnack(
          widget.repository.isOffline
              ? 'Offline: Kamar ${result.room.roomNumber} dihapus dari lokal & masuk antrean sync.'
              : 'Kamar ${result.room.roomNumber} berhasil dihapus.',
          color: widget.repository.isOffline
              ? const Color(0xFFD97706)
              : const Color(0xFF059669),
        );
      } else {
        await widget.repository.updateRoom(result.room);
      }
    } on ApiException catch (e) {
      _showSnack(e.message, color: const Color(0xFFE11D48));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final totalCount = widget.repository.totalCount;
        final availableCount = widget.repository.availableCount;
        final occupiedCount = widget.repository.occupiedCount;
        final displayRooms = widget.repository.filterRooms(
          statusFilter: _selectedFilter,
          searchQuery: _searchQuery,
        );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Top App Bar & Hero Header
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // App Brand Banner
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.apartment_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'KelolaKos',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  Text(
                                    widget.repository.currentUser != null
                                        ? 'Halo, ${widget.repository.currentUser!.name}'
                                        : 'Sistem Manajemen Kamar & Hunian',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Sinkronkan dengan Server',
                              onPressed: widget.repository.isBusy
                                  ? null
                                  : () => widget.repository.refreshFromServer(),
                              icon: widget.repository.isBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.sync_rounded, color: Color(0xFF4F46E5)),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Opsi Koneksi & Akun',
                              icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF475569)),
                              onSelected: (value) async {
                                if (value == 'toggle_offline') {
                                  await widget.repository.setSimulatedOffline(
                                    !widget.repository.simulatedOffline,
                                  );
                                } else if (value == 'corrupt_token') {
                                  await widget.repository.corruptTokenForTesting();
                                } else if (value == 'logout') {
                                  await widget.repository.logout();
                                }
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'toggle_offline',
                                  child: Row(
                                    children: [
                                      Icon(
                                        widget.repository.simulatedOffline
                                            ? Icons.wifi_rounded
                                            : Icons.airplanemode_active_rounded,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        widget.repository.simulatedOffline
                                            ? 'Matikan Mode Offline'
                                            : 'Simulasi Mode Offline',
                                      ),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'corrupt_token',
                                  child: Row(
                                    children: [
                                      Icon(Icons.key_off_rounded, size: 18),
                                      SizedBox(width: 8),
                                      Text('Uji Token Rusak (401)'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'logout',
                                  child: Row(
                                    children: [
                                      Icon(Icons.logout_rounded, size: 18, color: Color(0xFFE11D48)),
                                      SizedBox(width: 8),
                                      Text('Keluar', style: TextStyle(color: Color(0xFFE11D48))),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),

                        _buildStatusBanner(),

                        const SizedBox(height: 20),

                        // Metric Stat Cards Row
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Total Kamar',
                                count: '$totalCount',
                                icon: Icons.roofing_rounded,
                                accentColor: const Color(0xFF4F46E5),
                                bgColor: const Color(0xFFEEF2FF),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Tersedia',
                                count: '$availableCount',
                                icon: Icons.check_circle_rounded,
                                accentColor: const Color(0xFF059669),
                                bgColor: const Color(0xFFECFDF5),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Terisi',
                                count: '$occupiedCount',
                                icon: Icons.person_rounded,
                                accentColor: const Color(0xFFE11D48),
                                bgColor: const Color(0xFFFFF1F2),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // Search Input Field
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val;
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Cari nomor kamar, tipe, atau fasilitas...',
                              hintStyle: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 14,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: Color(0xFF64748B),
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded, size: 20),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _searchQuery = '';
                                        });
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Filter Chips Row
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilterChip('Semua', totalCount),
                              const SizedBox(width: 8),
                              _buildFilterChip('Tersedia', availableCount),
                              const SizedBox(width: 8),
                              _buildFilterChip('Terisi', occupiedCount),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Rooms List or Empty State
            if (displayRooms.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(
                            color: Color(0xFFEEF2FF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.meeting_room_outlined,
                            size: 48,
                            color: Color(0xFF4F46E5),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Tidak Ada Kamar Ditemukan',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _searchQuery.isNotEmpty
                              ? 'Coba gunakan kata kunci pencarian yang lain.'
                              : 'Belum ada data kamar dengan status terpilih.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                        ),
                        if (_searchQuery.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          TextButton.icon(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Reset Pencarian'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 90),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final room = displayRooms[index];
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: RoomCard(
                            room: room,
                            onTap: () => _navigateToDetail(room),
                          ),
                        ),
                      );
                    },
                    childCount: displayRooms.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToAddRoom,
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        icon: const Icon(Icons.add_rounded, size: 22),
        label: const Text(
          'Tambah Kamar',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildStatusBanner() {
    final err = widget.repository.lastError;
    final notice = widget.repository.statusNotice;
    final pending = widget.repository.pendingCount;
    final offline = widget.repository.isOffline;

    if (err != null) {
      final isSession = err.isSessionExpired;
      final isOfflineErr = err.isOffline;
      final bgColor = isOfflineErr
          ? const Color(0xFFFFFBEB)
          : const Color(0xFFFFF1F2);
      final borderColor = isOfflineErr
          ? const Color(0xFFFDE68A)
          : const Color(0xFFFECDD3);
      final fgColor = isOfflineErr
          ? const Color(0xFFB45309)
          : const Color(0xFFBE123C);
      final icon = isSession
          ? Icons.lock_clock_rounded
          : isOfflineErr
              ? Icons.wifi_off_rounded
              : Icons.report_problem_rounded;

      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: fgColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isOfflineErr && pending > 0
                      ? '${err.message} ($pending perubahan menunggu sync)'
                      : err.message,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ),
              if (isSession)
                TextButton(
                  onPressed: () => widget.repository.logout(),
                  child: const Text('Masuk Ulang'),
                )
              else
                TextButton(
                  onPressed: () => widget.repository.refreshFromServer(),
                  child: const Text('Coba Lagi'),
                ),
            ],
          ),
        ),
      );
    }

    if (offline || pending > 0) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              Icon(
                offline ? Icons.airplanemode_active_rounded : Icons.cloud_upload_outlined,
                size: 18,
                color: const Color(0xFFB45309),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  offline
                      ? 'Mode Offline aktif — $pending perubahan tersimpan di antrean lokal.'
                      : '$pending perubahan lokal siap disinkronkan ke server.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.repository.simulatedOffline
                    ? () => widget.repository.setSimulatedOffline(false)
                    : () => widget.repository.refreshFromServer(),
                child: Text(widget.repository.simulatedOffline ? 'Online-kan' : 'Sync'),
              ),
            ],
          ),
        ),
      );
    }

    if (notice != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFC7D2FE)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF4338CA)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  notice,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF3730A3),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF4338CA)),
                onPressed: () => widget.repository.clearNotifications(),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildMetricCard({
    required String title,
    required String count,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  count,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, int count) {
    final isSelected = _selectedFilter == label;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        setState(() {
          _selectedFilter = label;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF4F46E5) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFCBD5E1),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF475569),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.25)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF64748B),
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

