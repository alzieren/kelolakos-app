import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/auth_user.dart';
import '../models/room.dart';
import 'api_exception.dart';

/// REST API client communicating directly over HTTP (no backend SDK).
class ApiClient {
  final http.Client _http;
  final String baseUrl;
  final Duration timeout;

  ApiClient({
    http.Client? httpClient,
    String? baseUrl,
    this.timeout = const Duration(seconds: 6),
  })  : _http = httpClient ?? http.Client(),
        baseUrl = baseUrl ?? _resolveDefaultBaseUrl();

  static String _resolveDefaultBaseUrl() {
    const defined = String.fromEnvironment('API_BASE_URL');
    if (defined.isNotEmpty) return defined;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final json = await _send(
      'POST',
      '/auth/register',
      body: {'name': name, 'email': email, 'password': password},
    );
    return AuthSession(
      token: json['token'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final json = await _send(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    return AuthSession(
      token: json['token'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<List<Room>> fetchRooms(String token) async {
    final json = await _send('GET', '/rooms', token: token);
    final rawList = json['rooms'] as List<dynamic>? ?? [];
    return rawList
        .map((item) => Room.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Room> createRoom(String token, Room room) async {
    final json = await _send(
      'POST',
      '/rooms',
      token: token,
      body: {
        'id': room.id,
        'roomNumber': room.roomNumber,
        'roomType': room.roomType,
        'monthlyPrice': room.monthlyPrice,
        'facilities': room.facilities,
        'isOccupied': room.isOccupied,
        'photoPath': room.photoPath,
        'locationLabel': room.locationLabel,
        'updatedAt': room.updatedAt.toUtc().toIso8601String(),
      },
    );
    return Room.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<Room> updateRoom(String token, Room room) async {
    final json = await _send(
      'PATCH',
      '/rooms/${Uri.encodeComponent(room.id)}',
      token: token,
      body: {
        'roomNumber': room.roomNumber,
        'roomType': room.roomType,
        'monthlyPrice': room.monthlyPrice,
        'facilities': room.facilities,
        'isOccupied': room.isOccupied,
        'photoPath': room.photoPath,
        'locationLabel': room.locationLabel,
        'updatedAt': room.updatedAt.toUtc().toIso8601String(),
      },
    );
    return Room.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<void> deleteRoom(String token, String roomId) async {
    await _send(
      'DELETE',
      '/rooms/${Uri.encodeComponent(roomId)}',
      token: token,
    );
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    try {
      late http.Response response;
      switch (method) {
        case 'GET':
          response = await _http.get(uri, headers: headers).timeout(timeout);
        case 'POST':
          response = await _http
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(timeout);
        case 'PATCH':
          response = await _http
              .patch(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(timeout);
        case 'DELETE':
          response = await _http.delete(uri, headers: headers).timeout(timeout);
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }

      final decoded = response.body.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      final message = (decoded['message'] as String?) ??
          'Permintaan gagal (${response.statusCode}).';

      if (response.statusCode == 401) {
        throw ApiException(
          type: ApiErrorType.sessionExpired,
          statusCode: response.statusCode,
          message: message,
          payload: decoded,
        );
      }

      if (response.statusCode == 409) {
        throw ApiException(
          type: ApiErrorType.conflict,
          statusCode: response.statusCode,
          message: message,
          payload: decoded,
        );
      }

      if (response.statusCode == 400 ||
          response.statusCode == 404 ||
          response.statusCode == 422) {
        throw ApiException(
          type: ApiErrorType.validationRejected,
          statusCode: response.statusCode,
          message: message,
          payload: decoded,
        );
      }

      throw ApiException(
        type: ApiErrorType.serverError,
        statusCode: response.statusCode,
        message: 'Server bermasalah (${response.statusCode}): $message',
        payload: decoded,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        type: ApiErrorType.offline,
        message: 'Waktu koneksi habis. Pastikan server berjalan dan jaringan aktif.',
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        type: ApiErrorType.offline,
        message: 'Tidak dapat terhubung ke server (${e.message}).',
      );
    } catch (e) {
      // Handles SocketException on IO platforms without importing dart:io on Web.
      final text = e.toString();
      if (text.contains('SocketException') ||
          text.contains('Connection refused') ||
          text.contains('Failed host lookup')) {
        throw const ApiException(
          type: ApiErrorType.offline,
          message: 'Tidak ada koneksi ke server. Aplikasi beralih ke mode lokal.',
        );
      }
      throw ApiException(
        type: ApiErrorType.serverError,
        message: 'Respons server tidak dapat diproses: $e',
      );
    }
  }
}
