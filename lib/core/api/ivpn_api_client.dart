import 'dart:io';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_interceptor.dart';
import 'api_exception.dart';

/// Main HTTP client for IVPN API
class IvpnApiClient {
  final Dio _dio;
  final String baseUrl;

  IvpnApiClient({
    required this.baseUrl,
    int connectTimeout = 30,
    int receiveTimeout = 30,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: Duration(seconds: connectTimeout),
            receiveTimeout: Duration(seconds: receiveTimeout),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        ) {
    // Configure HttpClient to ignore bad certificates (match Java implementation)
    _dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) => true;
        return client;
      },
    );

    // Add interceptors
    _dio.interceptors.add(ApiInterceptor(const FlutterSecureStorage()));
    _dio.interceptors.add(LogInterceptor(
      requestBody: true,
      responseBody: true,
      error: true,
    ));
  }

  /// GET request
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.get(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// POST request
  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// PUT request
  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.put(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// DELETE request
  Future<Response> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Handle Dio errors and convert to custom exceptions
  ApiException _handleError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return TimeoutException('Request timeout: ${error.message}');

      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;

        final dynamic raw = error.response?.data;
        Map<String, dynamic>? parsed;
        if (raw is Map) {
          parsed = Map<String, dynamic>.from(raw);
        } else if (raw is String) {
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map) {
              parsed = Map<String, dynamic>.from(decoded);
            }
          } catch (_) {}
        }

        final message = parsed?['description']?.toString() ??
            parsed?['message']?.toString() ??
            error.message ??
            'Unknown error';

        if (statusCode == 401 || statusCode == 403) {
          return SessionException(message, statusCode, raw);
        }

        return ApiException(message, statusCode, raw);

      case DioExceptionType.cancel:
        return ApiException('Request cancelled');

      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return NetworkException(
          'Network error: ${error.message ?? "Unknown error"}',
        );

      default:
        return ApiException('Unknown error: ${error.message}');
    }
  }

  /// Close the client
  void close() {
    _dio.close();
  }
}
