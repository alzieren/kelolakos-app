import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Lightweight pure-Dart REST API server for KelolaKos (G2 — Data).
///
/// Run with:
///   dart run backend/server.dart
void main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final dataFile = File('backend/data.json');
  final store = _ServerStore(dataFile);
  await store.load();

  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln(
    'KelolaKos REST API berjalan di http://localhost:$port (Ctrl+C untuk berhenti)',
  );

  await for (final request in server) {
    await _handleRequest(request, store);
  }
}

Future<void> _handleRequest(HttpRequest request, _ServerStore store) async {
  _addCorsHeaders(request.response);

  if (request.method == 'OPTIONS') {
    request.response.statusCode = HttpStatus.noContent;
    await request.response.close();
    return;
  }

  final path = request.uri.path;
  final method = request.method;

  try {
    if (path == '/health' && method == 'GET') {
      await _sendJson(request.response, HttpStatus.ok, {'status': 'ok'});
      return;
    }

    if (path == '/auth/register' && method == 'POST') {
      final body = await _readJsonBody(request);
      final name = (body['name'] as String?)?.trim() ?? '';
      final email = (body['email'] as String?)?.trim().toLowerCase() ?? '';
      final password = (body['password'] as String?) ?? '';

      if (name.isEmpty || email.isEmpty || !email.contains('@') || password.length < 6) {
        await _sendJson(request.response, HttpStatus.unprocessableEntity, {
          'code': 'VALIDATION_ERROR',
          'message': 'Nama, email valid, dan kata sandi minimal 6 karakter wajib diisi.',
        });
        return;
      }

      if (store.users.any((u) => u['email'] == email)) {
        await _sendJson(request.response, HttpStatus.conflict, {
          'code': 'EMAIL_EXISTS',
          'message': 'Email sudah terdaftar. Silakan masuk dengan akun Anda.',
        });
        return;
      }

      final user = {
        'id': 'USR-${store.users.length + 1}',
        'name': name,
        'email': email,
        'password': password,
      };
      store.users.add(user);
      final token = store.issueToken(email);
      await store.save();

      await _sendJson(request.response, HttpStatus.created, {
        'token': token,
        'user': {'id': user['id'], 'name': name, 'email': email},
      });
      return;
    }

    if (path == '/auth/login' && method == 'POST') {
      final body = await _readJsonBody(request);
      final email = (body['email'] as String?)?.trim().toLowerCase() ?? '';
      final password = (body['password'] as String?) ?? '';

      final user = store.users.cast<Map<String, dynamic>?>().firstWhere(
            (u) => u?['email'] == email && u?['password'] == password,
            orElse: () => null,
          );

      if (user == null) {
        await _sendJson(request.response, HttpStatus.unauthorized, {
          'code': 'INVALID_CREDENTIALS',
          'message': 'Email atau kata sandi salah.',
        });
        return;
      }

      final token = store.issueToken(email);
      await store.save();

      await _sendJson(request.response, HttpStatus.ok, {
        'token': token,
        'user': {
          'id': user['id'],
          'name': user['name'],
          'email': user['email'],
        },
      });
      return;
    }

    // All /rooms endpoints require a valid Bearer token.
    if (path == '/rooms' || path.startsWith('/rooms/')) {
      final authHeader = request.headers.value(HttpHeaders.authorizationHeader) ?? '';
      if (!authHeader.startsWith('Bearer ')) {
        await _sendJson(request.response, HttpStatus.unauthorized, {
          'code': 'TOKEN_MISSING',
          'message': 'Sesi tidak ditemukan. Silakan masuk terlebih dahulu.',
        });
        return;
      }
      final token = authHeader.substring(7).trim();
      final email = store.validateToken(token);
      if (email == null) {
        await _sendJson(request.response, HttpStatus.unauthorized, {
          'code': 'TOKEN_EXPIRED',
          'message': 'Sesi Anda telah berakhir atau token tidak valid. Silakan masuk kembali.',
        });
        return;
      }

      if (path == '/rooms' && method == 'GET') {
        await _sendJson(request.response, HttpStatus.ok, {
          'rooms': store.rooms,
        });
        return;
      }

      if (path == '/rooms' && method == 'POST') {
        final body = await _readJsonBody(request);
        final roomNumber = (body['roomNumber'] as String?)?.trim() ?? '';
        final roomType = (body['roomType'] as String?)?.trim() ?? 'Standard';
        final monthlyPrice = body['monthlyPrice'];
        final facilities = (body['facilities'] as String?)?.trim() ?? '';
        final isOccupied = body['isOccupied'] == true;
        final requestedId = (body['id'] as String?)?.trim();
        final updatedAt =
            (body['updatedAt'] as String?) ?? DateTime.now().toUtc().toIso8601String();

        if (roomNumber.isEmpty ||
            monthlyPrice is! int ||
            monthlyPrice <= 0 ||
            facilities.isEmpty) {
          await _sendJson(request.response, HttpStatus.unprocessableEntity, {
            'code': 'VALIDATION_ERROR',
            'message': 'Data kamar ditolak server: nomor kamar, harga > 0, dan fasilitas wajib valid.',
          });
          return;
        }

        if (roomNumber.toLowerCase() == 'error') {
          await _sendJson(request.response, HttpStatus.unprocessableEntity, {
            'code': 'REJECTED_BY_SERVER',
            'message': 'Nomor kamar "error" ditolak oleh aturan validasi server.',
          });
          return;
        }

        final idCandidate = (requestedId != null && requestedId.isNotEmpty)
            ? requestedId
            : store.nextRoomId();

        // Prevent overwriting another device's room if the requested ID already exists.
        final idAlreadyExists = store.rooms.any((r) => r['id'] == idCandidate);
        final id = idAlreadyExists ? store.nextRoomId() : idCandidate;

        final newRoom = {
          'id': id,
          'roomNumber': roomNumber,
          'roomType': roomType,
          'monthlyPrice': monthlyPrice,
          'facilities': facilities,
          'isOccupied': isOccupied,
          'photoPath': body['photoPath'],
          'locationLabel': body['locationLabel'],
          'updatedAt': updatedAt,
        };

        store.rooms.add(newRoom);
        await store.save();

        await _sendJson(request.response, HttpStatus.created, {'room': newRoom});
        return;
      }

      if (path.startsWith('/rooms/')) {
        final roomId = Uri.decodeComponent(path.substring('/rooms/'.length));
        final index = store.rooms.indexWhere((r) => r['id'] == roomId);

        if (index == -1) {
          await _sendJson(request.response, HttpStatus.notFound, {
            'code': 'NOT_FOUND',
            'message': 'Kamar $roomId tidak ditemukan di server.',
          });
          return;
        }

        if (method == 'PATCH' || method == 'PUT') {
          final body = await _readJsonBody(request);
          final existing = Map<String, dynamic>.from(store.rooms[index]);

          final clientUpdatedAt = DateTime.tryParse(
            (body['updatedAt'] as String?) ?? '',
          );
          final serverUpdatedAt = DateTime.tryParse(
            (existing['updatedAt'] as String?) ?? '',
          );

          // Last-Write-Wins: reject stale updates if server has newer timestamp.
          if (clientUpdatedAt != null &&
              serverUpdatedAt != null &&
              clientUpdatedAt.isBefore(serverUpdatedAt)) {
            await _sendJson(request.response, HttpStatus.conflict, {
              'code': 'CONFLICT_STALE_DATA',
              'message': 'Konflik data: versi di server lebih baru daripada perubahan Anda.',
              'serverRoom': existing,
            });
            return;
          }

          if (body.containsKey('roomNumber')) {
            final numVal = (body['roomNumber'] as String?)?.trim() ?? '';
            if (numVal.isEmpty) {
              await _sendJson(request.response, HttpStatus.unprocessableEntity, {
                'code': 'VALIDATION_ERROR',
                'message': 'Nomor kamar tidak boleh kosong.',
              });
              return;
            }
            existing['roomNumber'] = numVal;
          }
          if (body.containsKey('roomType')) {
            existing['roomType'] = body['roomType'];
          }
          if (body.containsKey('monthlyPrice')) {
            final priceVal = body['monthlyPrice'];
            if (priceVal is! int || priceVal <= 0) {
              await _sendJson(request.response, HttpStatus.unprocessableEntity, {
                'code': 'VALIDATION_ERROR',
                'message': 'Harga sewa harus berupa angka lebih dari 0.',
              });
              return;
            }
            existing['monthlyPrice'] = priceVal;
          }
          if (body.containsKey('facilities')) {
            existing['facilities'] = body['facilities'];
          }
          if (body.containsKey('isOccupied')) {
            existing['isOccupied'] = body['isOccupied'] == true;
          }
          if (body.containsKey('photoPath')) {
            existing['photoPath'] = body['photoPath'];
          }
          if (body.containsKey('locationLabel')) {
            existing['locationLabel'] = body['locationLabel'];
          }
          existing['updatedAt'] =
              (body['updatedAt'] as String?) ?? DateTime.now().toUtc().toIso8601String();

          store.rooms[index] = existing;
          await store.save();

          await _sendJson(request.response, HttpStatus.ok, {'room': existing});
          return;
        }

        if (method == 'DELETE') {
          store.rooms.removeAt(index);
          await store.save();
          await _sendJson(request.response, HttpStatus.ok, {
            'deletedId': roomId,
          });
          return;
        }
      }
    }

    await _sendJson(request.response, HttpStatus.notFound, {
      'code': 'ROUTE_NOT_FOUND',
      'message': 'Endpoint $method $path tidak tersedia.',
    });
  } on FormatException {
    await _sendJson(request.response, HttpStatus.badRequest, {
      'code': 'INVALID_JSON',
      'message': 'Format JSON tidak valid.',
    });
  } catch (e) {
    await _sendJson(request.response, HttpStatus.internalServerError, {
      'code': 'SERVER_ERROR',
      'message': 'Kesalahan internal server: $e',
    });
  }
}

void _addCorsHeaders(HttpResponse response) {
  response.headers
    ..set('Access-Control-Allow-Origin', '*')
    ..set('Access-Control-Allow-Methods', 'GET, POST, PATCH, PUT, DELETE, OPTIONS')
    ..set('Access-Control-Allow-Headers', 'Origin, Content-Type, Authorization');
}

Future<Map<String, dynamic>> _readJsonBody(HttpRequest request) async {
  final raw = await utf8.decoder.bind(request).join();
  if (raw.trim().isEmpty) return {};
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) return decoded;
  throw const FormatException('Expected JSON object');
}

Future<void> _sendJson(
  HttpResponse response,
  int statusCode,
  Map<String, dynamic> payload,
) async {
  response.statusCode = statusCode;
  response.headers.contentType = ContentType.json;
  response.write(jsonEncode(payload));
  await response.close();
}

class _ServerStore {
  final File file;
  List<Map<String, dynamic>> rooms = [];
  List<Map<String, dynamic>> users = [];
  Map<String, Map<String, dynamic>> tokens = {};
  int _seq = 202;

  _ServerStore(this.file);

  Future<void> load() async {
    if (await file.exists()) {
      final raw = await file.readAsString();
      if (raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        rooms = (decoded['rooms'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
        users = (decoded['users'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
        tokens = (decoded['tokens'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)));
        _seq = (decoded['seq'] as int?) ?? 202;
        return;
      }
    }

    // Seed initial data
    final now = DateTime.now().toUtc().toIso8601String();
    rooms = [
      {
        'id': 'KOS-101',
        'roomNumber': '101',
        'roomType': 'Standard',
        'monthlyPrice': 1200000,
        'facilities': 'Kasur Single, Lemari, Meja Belajar, WiFi',
        'isOccupied': true,
        'updatedAt': now,
      },
      {
        'id': 'KOS-102',
        'roomNumber': '102',
        'roomType': 'Deluxe',
        'monthlyPrice': 1600000,
        'facilities': 'AC, Kasur Queen, Kamar Mandi Dalam, Water Heater, WiFi',
        'isOccupied': false,
        'updatedAt': now,
      },
      {
        'id': 'KOS-201',
        'roomNumber': '201',
        'roomType': 'VIP',
        'monthlyPrice': 2200000,
        'facilities': 'AC, Smart TV, Balkon Pribadi, Kulkas Mini, WiFi Cepat',
        'isOccupied': false,
        'updatedAt': now,
      },
    ];
    users = [
      {
        'id': 'USR-1',
        'name': 'Pengelola Kos',
        'email': 'admin@kelolakos.id',
        'password': 'password123',
      },
    ];
    await save();
  }

  Future<void> save() async {
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'seq': _seq,
        'rooms': rooms,
        'users': users,
        'tokens': tokens,
      }),
    );
  }

  String nextRoomId() {
    final id = 'KOS-$_seq';
    _seq++;
    return id;
  }

  String issueToken(String email) {
    final rand = Random.secure();
    final bytes = List<int>.generate(24, (_) => rand.nextInt(256));
    final token = base64UrlEncode(bytes);
    tokens[token] = {
      'email': email,
      'expiresAt': DateTime.now()
          .toUtc()
          .add(const Duration(days: 7))
          .toIso8601String(),
    };
    return token;
  }

  String? validateToken(String token) {
    final entry = tokens[token];
    if (entry == null) return null;
    final expiresAt = DateTime.tryParse(entry['expiresAt'] as String? ?? '');
    if (expiresAt == null || DateTime.now().toUtc().isAfter(expiresAt)) {
      tokens.remove(token);
      return null;
    }
    return entry['email'] as String?;
  }
}
