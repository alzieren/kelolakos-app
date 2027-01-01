import 'package:flutter/material.dart';
import '../models/room.dart';
import '../services/device_services.dart';

class AddRoomScreen extends StatefulWidget {
  final String? roomId;
  final DeviceMediaService mediaService;
  final DeviceLocationService locationService;

  AddRoomScreen({
    super.key,
    this.roomId,
    DeviceMediaService? mediaService,
    DeviceLocationService? locationService,
  })  : mediaService = mediaService ?? ImagePickerMediaService(),
        locationService = locationService ?? GeolocatorLocationService();

  @override
  State<AddRoomScreen> createState() => _AddRoomScreenState();
}

class _AddRoomScreenState extends State<AddRoomScreen> {
  final _formKey = GlobalKey<FormState>();

  final _roomNumberController = TextEditingController();
  final _priceController = TextEditingController();
  final _facilitiesController = TextEditingController();

  String _selectedRoomType = 'Standard';
  bool _isOccupied = false;
  String? _photoPath;
  String? _mediaFeedback;
  bool _mediaIsError = false;

  String? _locationLabel;
  String? _locationFeedback;
  bool _locationIsError = false;
  bool _loadingLocation = false;

  final List<String> _roomTypes = ['Standard', 'Deluxe', 'VIP'];

  final List<String> _commonFacilities = [
    'AC',
    'WiFi',
    'Kamar Mandi Dalam',
    'Kasur Queen',
    'Water Heater',
    'Smart TV',
    'Lemari',
    'Meja Belajar',
    'Balkon',
    'Kulkas Mini',
  ];

  @override
  void dispose() {
    _roomNumberController.dispose();
    _priceController.dispose();
    _facilitiesController.dispose();
    super.dispose();
  }

  void _addFacilityTag(String facility) {
    final current = _facilitiesController.text.trim();
    if (current.isEmpty) {
      _facilitiesController.text = facility;
    } else {
      final items = current.split(',').map((e) => e.trim().toLowerCase()).toList();
      if (!items.contains(facility.toLowerCase())) {
        _facilitiesController.text = '$current, $facility';
      }
    }
  }

  Future<void> _pickPhoto({required bool fromCamera}) async {
    final result = await widget.mediaService.pickRoomPhoto(
      fromCamera: fromCamera,
    );
    if (!mounted) return;
    setState(() {
      if (result.isSuccess) {
        _photoPath = result.path;
        _mediaFeedback = result.message;
        _mediaIsError = false;
      } else if (result.status != DeviceFeatureStatus.cancelled) {
        _mediaFeedback = result.message;
        _mediaIsError = true;
      }
    });
  }

  Future<void> _captureLocation() async {
    setState(() {
      _loadingLocation = true;
      _locationFeedback = null;
    });
    final result = await widget.locationService.captureCurrentLocation();
    if (!mounted) return;
    setState(() {
      _loadingLocation = false;
      if (result.isSuccess) {
        _locationLabel = result.label;
        _locationFeedback = result.message;
        _locationIsError = false;
      } else {
        _locationFeedback = result.message;
        _locationIsError = true;
      }
    });
  }

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      final cleanedFacilities = _facilitiesController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .join(', ');

      final parsedPrice = Room.parsePrice(_priceController.text) ?? 0;

      final newRoom = Room(
        id: widget.roomId ?? '',
        roomNumber: _roomNumberController.text.trim(),
        roomType: _selectedRoomType,
        monthlyPrice: parsedPrice,
        facilities: cleanedFacilities,
        isOccupied: _isOccupied,
        photoPath: _photoPath,
        locationLabel: _locationLabel,
      );

      Navigator.pop(context, newRoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Tambah Kamar Kos Baru',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Form Container Card
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Informasi Pokok Kamar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Input 1: Nomor Kamar
                        TextFormField(
                          controller: _roomNumberController,
                          decoration: InputDecoration(
                            labelText: 'Nomor / Nama Kamar *',
                            hintText: 'Contoh: 101, A-02, Melati 3',
                            prefixIcon: const Icon(Icons.meeting_room_outlined, color: Color(0xFF4F46E5)),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.8),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Nomor kamar wajib diisi';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 20),

                        // Input 2: Tipe Kamar (Modern Choice Chips)
                        const Text(
                          'Tipe Kamar *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: _roomTypes.map((type) {
                            final isSelected = _selectedRoomType == type;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    setState(() {
                                      _selectedRoomType = type;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFFE2E8F0),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          type,
                                          style: TextStyle(
                                            color: isSelected ? Colors.white : const Color(0xFF334155),
                                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 20),

                        // Input 3: Harga Sewa
                        TextFormField(
                          controller: _priceController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Harga Sewa per Bulan (Rp) *',
                            hintText: 'Contoh: 1500000',
                            prefixIcon: const Icon(Icons.payments_outlined, color: Color(0xFF4F46E5)),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.8),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Harga sewa tidak boleh kosong';
                            }
                            final parsed = Room.parsePrice(value);
                            if (parsed == null) {
                              return 'Masukkan nominal angka valid lebih dari 0';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 20),

                        // Input 4: Fasilitas + Quick Tags
                        TextFormField(
                          controller: _facilitiesController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'Fasilitas Kamar *',
                            hintText: 'Pisahkan dengan tanda koma (cth: AC, WiFi, Lemari)',
                            prefixIcon: const Icon(Icons.star_outline_rounded, color: Color(0xFF4F46E5)),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.8),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Fasilitas kamar tidak boleh kosong';
                            }
                            final hasItem = value
                                .split(',')
                                .any((item) => item.trim().isNotEmpty);
                            if (!hasItem) {
                              return 'Masukkan minimal satu nama fasilitas yang valid';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Pilih cepat fasilitas untuk ditambahkan:',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _commonFacilities.map((facility) {
                            return ActionChip(
                              label: Text(
                                '+ $facility',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                              backgroundColor: const Color(0xFFF1F5F9),
                              side: const BorderSide(color: Color(0xFFE2E8F0)),
                              onPressed: () => _addFacilityTag(facility),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 20),

                        // Input 5: Fitur Perangkat - Foto Kamar (Kamera / Galeri)
                        const Text(
                          'Foto Kamar (Opsional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _pickPhoto(fromCamera: true),
                              icon: const Icon(Icons.photo_camera_outlined, size: 18),
                              label: const Text('Ambil Foto (Kamera)'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _pickPhoto(fromCamera: false),
                              icon: const Icon(Icons.photo_library_outlined, size: 18),
                              label: const Text('Pilih dari Galeri'),
                            ),
                          ],
                        ),
                        if (_mediaFeedback != null) ...[
                          const SizedBox(height: 8),
                          _DeviceFeedbackBanner(
                            message: _mediaFeedback!,
                            isError: _mediaIsError,
                          ),
                        ],

                        const SizedBox(height: 20),

                        // Input 6: Fitur Perangkat - Lokasi GPS Kos
                        const Text(
                          'Lokasi GPS Kos (Opsional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _loadingLocation ? null : _captureLocation,
                          icon: _loadingLocation
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.my_location_rounded, size: 18),
                          label: Text(
                            _loadingLocation
                                ? 'Mengambil Lokasi...'
                                : 'Ambil Lokasi GPS Saat Ini',
                          ),
                        ),
                        if (_locationFeedback != null) ...[
                          const SizedBox(height: 8),
                          _DeviceFeedbackBanner(
                            message: _locationFeedback!,
                            isError: _locationIsError,
                          ),
                        ],

                        const SizedBox(height: 20),

                        // Input 7: Status Awal Switch
                        Material(
                          color: _isOccupied ? const Color(0xFFFFF1F2) : const Color(0xFFECFDF5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: _isOccupied ? const Color(0xFFFECDD3) : const Color(0xFFA7F3D0),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                _isOccupied ? 'Kamar Langsung Terisi' : 'Kamar Kosong (Tersedia)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: _isOccupied ? const Color(0xFFBE123C) : const Color(0xFF047857),
                                ),
                              ),
                              subtitle: Text(
                                _isOccupied
                                    ? 'Penghuni sudah ada di kamar ini'
                                    : 'Kamar siap dipromosikan & disewakan',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _isOccupied ? const Color(0xFFE11D48) : const Color(0xFF059669),
                                ),
                              ),
                              value: _isOccupied,
                              activeThumbColor: const Color(0xFFE11D48),
                              onChanged: (bool val) {
                                setState(() {
                                  _isOccupied = val;
                                });
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Submit Button
                  ElevatedButton.icon(
                    onPressed: _submitForm,
                    icon: const Icon(Icons.check_circle_rounded, size: 20),
                    label: const Text(
                      'Simpan Kamar',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      elevation: 3,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
}

class _DeviceFeedbackBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const _DeviceFeedbackBanner({
    required this.message,
    required this.isError,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isError ? const Color(0xFFFFF1F2) : const Color(0xFFECFDF5);
    final border = isError ? const Color(0xFFFECDD3) : const Color(0xFFA7F3D0);
    final fg = isError ? const Color(0xFFBE123C) : const Color(0xFF047857);
    final icon = isError ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

