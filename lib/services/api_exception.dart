enum ApiErrorType {
  offline,
  sessionExpired,
  validationRejected,
  conflict,
  serverError,
}

class ApiException implements Exception {
  final ApiErrorType type;
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? payload;

  const ApiException({
    required this.type,
    required this.message,
    this.statusCode,
    this.payload,
  });

  bool get isOffline => type == ApiErrorType.offline;
  bool get isSessionExpired => type == ApiErrorType.sessionExpired;
  bool get isRejected => type == ApiErrorType.validationRejected;
  bool get isConflict => type == ApiErrorType.conflict;

  @override
  String toString() => 'ApiException($type, $statusCode): $message';
}
