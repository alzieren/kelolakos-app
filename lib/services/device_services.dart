import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

enum DeviceFeatureStatus {
  success,
  cancelled,
  permissionDenied,
  permissionPermanentlyDenied,
  unsupported,
  error,
}

class DeviceMediaResult {
  final DeviceFeatureStatus status;
  final String? path;
  final String? message;

  const DeviceMediaResult({
    required this.status,
    this.path,
    this.message,
  });

  bool get isSuccess => status == DeviceFeatureStatus.success && path != null;
}

class DeviceLocationResult {
  final DeviceFeatureStatus status;
  final String? label;
  final String? message;

  const DeviceLocationResult({
    required this.status,
    this.label,
    this.message,
  });

  bool get isSuccess => status == DeviceFeatureStatus.success && label != null;
}

/// Abstracts camera/gallery access so permission denial and unsupported platforms
/// are handled cleanly and remain unit-testable.
abstract class DeviceMediaService {
  Future<DeviceMediaResult> pickRoomPhoto({required bool fromCamera});
}

class ImagePickerMediaService implements DeviceMediaService {
  final ImagePicker _picker;

  ImagePickerMediaService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  @override
  Future<DeviceMediaResult> pickRoomPhoto({required bool fromCamera}) async {
    if (fromCamera &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return const DeviceMediaResult(
        status: DeviceFeatureStatus.unsupported,
        message: 'Kamera langsung tidak didukung di perangkat desktop ini. Gunakan Galeri/Berkas.',
      );
    }

    try {
      final file = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (file == null) {
        return const DeviceMediaResult(
          status: DeviceFeatureStatus.cancelled,
          message: 'Pemilihan foto dibatalkan.',
        );
      }
      return DeviceMediaResult(
        status: DeviceFeatureStatus.success,
        path: file.path,
        message: 'Foto kamar berhasil dipilih.',
      );
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('denied') || code.contains('permission')) {
        return const DeviceMediaResult(
          status: DeviceFeatureStatus.permissionDenied,
          message: 'Izin kamera/galeri ditolak. Aktifkan izin di pengaturan perangkat.',
        );
      }
      if (code.contains('camera') || code.contains('unavailable')) {
        return const DeviceMediaResult(
          status: DeviceFeatureStatus.unsupported,
          message: 'Perangkat tidak memiliki kamera yang tersedia.',
        );
      }
      return DeviceMediaResult(
        status: DeviceFeatureStatus.error,
        message: 'Gagal mengakses media perangkat: ${e.message ?? e.code}',
      );
    } catch (e) {
      return DeviceMediaResult(
        status: DeviceFeatureStatus.unsupported,
        message: 'Fitur kamera/galeri tidak tersedia di perangkat ini ($e).',
      );
    }
  }
}

/// Abstracts GPS location access with explicit handling for disabled services,
/// denied permissions, and unsupported platforms.
abstract class DeviceLocationService {
  Future<DeviceLocationResult> captureCurrentLocation();
}

class GeolocatorLocationService implements DeviceLocationService {
  @override
  Future<DeviceLocationResult> captureCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const DeviceLocationResult(
          status: DeviceFeatureStatus.unsupported,
          message: 'Layanan lokasi (GPS) mati atau tidak didukung perangkat ini.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const DeviceLocationResult(
            status: DeviceFeatureStatus.permissionDenied,
            message: 'Izin lokasi ditolak. Koordinat kos tidak dapat diambil.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const DeviceLocationResult(
          status: DeviceFeatureStatus.permissionPermanentlyDenied,
          message:
              'Izin lokasi ditolak permanen. Buka Pengaturan sistem untuk mengizinkan.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      final label =
          '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
      return DeviceLocationResult(
        status: DeviceFeatureStatus.success,
        label: label,
        message: 'Lokasi GPS berhasil diambil ($label).',
      );
    } on MissingPluginException {
      return const DeviceLocationResult(
        status: DeviceFeatureStatus.unsupported,
        message: 'Sensor lokasi tidak didukung pada platform ini.',
      );
    } on UnsupportedError {
      return const DeviceLocationResult(
        status: DeviceFeatureStatus.unsupported,
        message: 'Sensor lokasi tidak tersedia di perangkat ini.',
      );
    } catch (e) {
      return DeviceLocationResult(
        status: DeviceFeatureStatus.error,
        message: 'Gagal mengambil lokasi: $e',
      );
    }
  }
}

/// Emits true when device connectivity transitions back online.
abstract class ConnectivityWatcher {
  Stream<bool> get onOnlineChanged;
}

class PlusConnectivityWatcher implements ConnectivityWatcher {
  final Connectivity _connectivity;

  PlusConnectivityWatcher({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  @override
  Stream<bool> get onOnlineChanged => _connectivity.onConnectivityChanged.map(
        (results) =>
            results.any((r) => r != ConnectivityResult.none),
      );
}
