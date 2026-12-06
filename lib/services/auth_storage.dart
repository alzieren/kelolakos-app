import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/auth_user.dart';

/// Persists authentication tokens and user profile securely across restarts.
abstract class AuthStorage {
  Future<void> saveSession(AuthSession session);
  Future<AuthSession?> loadSession();
  Future<void> overwriteToken(String token);
  Future<void> clear();
}

class SecureAuthStorage implements AuthStorage {
  static const _tokenKey = 'kelolakos_auth_token';
  static const _userKey = 'kelolakos_auth_user';

  final FlutterSecureStorage _storage;

  SecureAuthStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<void> saveSession(AuthSession session) async {
    await _storage.write(key: _tokenKey, value: session.token);
    await _storage.write(key: _userKey, value: jsonEncode(session.user.toJson()));
  }

  @override
  Future<AuthSession?> loadSession() async {
    final token = await _storage.read(key: _tokenKey);
    final rawUser = await _storage.read(key: _userKey);
    if (token == null || token.isEmpty || rawUser == null || rawUser.isEmpty) {
      return null;
    }
    try {
      final user = AuthUser.fromJson(jsonDecode(rawUser) as Map<String, dynamic>);
      return AuthSession(token: token, user: user);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> overwriteToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}

class InMemoryAuthStorage implements AuthStorage {
  AuthSession? _session;

  @override
  Future<void> saveSession(AuthSession session) async {
    _session = session;
  }

  @override
  Future<AuthSession?> loadSession() async => _session;

  @override
  Future<void> overwriteToken(String token) async {
    if (_session != null) {
      _session = AuthSession(token: token, user: _session!.user);
    }
  }

  @override
  Future<void> clear() async {
    _session = null;
  }
}
