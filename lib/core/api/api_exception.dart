/// Custom exception class for API errors
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;

  ApiException(this.message, [this.statusCode, this.data]);

  @override
  String toString() {
    if (statusCode != null) {
      return 'ApiException: $message (Status: $statusCode)';
    }
    return 'ApiException: $message';
  }

  /// Check if this is a network error
  bool get isNetworkError => statusCode == null;

  /// Check if this is an authentication error
  bool get isAuthError => statusCode == 401 || statusCode == 403;

  /// Check if this is a server error
  bool get isServerError => statusCode != null && statusCode! >= 500;

  /// Check if this is a client error
  bool get isClientError =>
      statusCode != null && statusCode! >= 400 && statusCode! < 500;
}

/// Exception for session-related errors
class SessionException extends ApiException {
  SessionException(String message, [int? statusCode, dynamic data])
      : super(message, statusCode, data);
}

/// Exception for server-related errors
class ServerException extends ApiException {
  ServerException(String message, [int? statusCode, dynamic data])
      : super(message, statusCode, data);
}

/// Exception for network connectivity errors
class NetworkException extends ApiException {
  NetworkException(String message) : super(message, null, null);
}

/// Exception for timeout errors
class TimeoutException extends ApiException {
  TimeoutException(String message) : super(message, 408, null);
}
