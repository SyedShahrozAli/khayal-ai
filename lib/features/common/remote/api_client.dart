import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../constants/constants.dart';
import '../../../environment/env.dart';

part 'api_client.g.dart';

@riverpod
ApiClient apiClient(Ref ref) {
  return ApiClient();
}

class ApiClient {
  static final String _baseUrl = _resolveBaseUrl();

  static String _resolveBaseUrl() {
    const buildTimeUrl = String.fromEnvironment('API_BASE_URL');
    final configuredUrl =
        (buildTimeUrl.isNotEmpty ? buildTimeUrl : Env.apiBaseUrl)
            .trim()
            .replaceFirst(RegExp(r'/+$'), '');
    final fallbackUrl = kDebugMode
        ? (Platform.isAndroid
              ? 'http://10.0.2.2:8000'
              : 'http://localhost:8000')
        : '';
    final host = configuredUrl.isNotEmpty ? configuredUrl : fallbackUrl;
    if (host.isEmpty) {
      throw StateError(
        'API_BASE_URL is missing. Configure it in .env and regenerate Envied, or pass --dart-define=API_BASE_URL=<gateway URL>.',
      );
    }
    return '$host/api';
  }

  static Uri resolveUri(String value) {
    final uri = Uri.parse(value);
    if (uri.hasScheme) return uri;
    return Uri.parse(_baseUrl).resolveUri(uri);
  }

  static const int _timeout = 30000; // 30 seconds

  late final Dio _dio;

  ApiClient() {
    _dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(milliseconds: _timeout),
        receiveTimeout: const Duration(milliseconds: _timeout),
        sendTimeout: const Duration(milliseconds: _timeout),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _setupInterceptors();
  }

  void _setupInterceptors() {
    _dio.interceptors.addAll([_LoggingInterceptor(), _ErrorInterceptor()]);
  }

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
      return response.data as T;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      final response = await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
      return response.data as T;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Exception _handleError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return TimeoutException();
      case DioExceptionType.badResponse:
        return _handleResponseError(error.response);
      case DioExceptionType.cancel:
        return RequestCancelledException();
      case DioExceptionType.connectionError:
        return NoInternetException();
      default:
        return UnknownException(error.message ?? 'An unknown error occurred');
    }
  }

  Exception _handleResponseError(Response? response) {
    if (response == null) return UnknownException();
    if (response.statusCode != null && response.statusCode! >= 500) {
      return ServerException(
        _responseMessage(
          response,
          'The session server could not complete the request.',
        ),
      );
    }

    switch (response.statusCode) {
      case 400:
      case 422:
        return BadRequestException(
          _responseMessage(response, 'The request was not accepted.'),
        );
      case 409:
        return ConflictException(
          _responseMessage(
            response,
            'The requested slot is no longer available.',
          ),
        );
      case 401:
        return UnauthorizedException();
      case 403:
        return ForbiddenException();
      case 404:
        return NotFoundException();
      case 500:
        return ServerException();
      default:
        return UnknownException();
    }
  }

  String _responseMessage(Response response, String fallback) {
    final data = response.data;
    if (data is Map) {
      final nestedError = data['error'];
      if (nestedError is Map) {
        final message = nestedError['message'] ?? nestedError['code'];
        if (message != null) return message.toString();
      }
      final message = data['detail'] ?? data['message'];
      if (message != null) return message.toString();
    }
    return fallback;
  }
}

class _LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint(
      '${Constants.tag} REQUEST[${options.method}] => PATH: ${options.path}',
    );
    final headers = Map<String, dynamic>.from(options.headers)
      ..removeWhere((key, _) => key.toLowerCase() == 'authorization');
    debugPrint('${Constants.tag} Headers: $headers');
    debugPrint('${Constants.tag} Data: ${options.data}');
    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint(
      '${Constants.tag} RESPONSE[${response.statusCode}] => PATH: ${response.requestOptions.path}',
    );
    debugPrint('${Constants.tag} Data: ${response.data}');
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      '${Constants.tag} ERROR[${err.response?.statusCode}] => PATH: ${err.requestOptions.path}',
    );
    debugPrint('${Constants.tag} Message: ${err.message}');
    super.onError(err, handler);
  }
}

class _ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Add any global error handling logic here
    super.onError(err, handler);
  }
}

// Custom Exceptions
class TimeoutException implements Exception {
  final String message = 'Connection timeout';

  @override
  String toString() => message;
}

class NoInternetException implements Exception {
  final String message = 'No internet connection';

  @override
  String toString() => message;
}

class RequestCancelledException implements Exception {
  final String message = 'Request cancelled';

  @override
  String toString() => message;
}

class BadRequestException implements Exception {
  final String message;
  BadRequestException(this.message);

  @override
  String toString() => message;
}

class ConflictException implements Exception {
  final String message;
  ConflictException(this.message);

  @override
  String toString() => message;
}

class UnauthorizedException implements Exception {
  final String message = 'Unauthorized access';

  @override
  String toString() => message;
}

class ForbiddenException implements Exception {
  final String message = 'Access forbidden';

  @override
  String toString() => message;
}

class NotFoundException implements Exception {
  final String message = 'Resource not found';

  @override
  String toString() => message;
}

class ServerException implements Exception {
  ServerException([this.message = 'Internal server error']);

  final String message;

  @override
  String toString() => message;
}

class UnknownException implements Exception {
  UnknownException([this.message = 'An unknown error occurred']);

  final String message;

  @override
  String toString() => message;
}
