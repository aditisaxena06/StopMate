import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
  });

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Centralized REST client for the StopMate FastAPI backend.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this._tokenProvider,
    http.Client? httpClient,
    this.onUnauthorized,
  }) : _client = httpClient ?? http.Client();

  final String baseUrl;
  final Future<String?> Function() _tokenProvider;
  final http.Client _client;
  final Future<void> Function()? onUnauthorized;

  static const Duration _timeout = Duration(seconds: 15);

  Future<Map<String, dynamic>> getJson(
    String path, {
    bool authenticated = true,
  }) async {
    final response = await _send(
      'GET',
      path,
      authenticated: authenticated,
    );
    return _decodeMap(response);
  }

  Future<List<dynamic>> getJsonList(
    String path, {
    bool authenticated = true,
  }) async {
    final response = await _send(
      'GET',
      path,
      authenticated: authenticated,
    );
    return _decodeList(response);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final response = await _send(
      'POST',
      path,
      body: body,
      authenticated: authenticated,
    );
    return _decodeMap(response);
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final response = await _send(
      'PATCH',
      path,
      body: body,
      authenticated: authenticated,
    );
    return _decodeMap(response);
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final response = await _send(
      'DELETE',
      path,
      body: body,
      authenticated: authenticated,
    );
    return _decodeMap(response);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };

    if (authenticated) {
      final token = await _tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }

      if (response.statusCode == 401 && authenticated && onUnauthorized != null) {
        await onUnauthorized!();
      }

      throw ApiException(
        statusCode: response.statusCode,
        message: _extractErrorMessage(response),
      );
    } on ApiException {
      rethrow;
    } on SocketException {
      throw const ApiException(
        message: 'Cannot reach the StopMate server. Check your connection.',
      );
    } on TimeoutException {
      throw const ApiException(
        message: 'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Network error while communicating with StopMate.',
      );
    }
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    if (response.body.isEmpty) {
      return <String, dynamic>{};
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const ApiException(message: 'Unexpected response format from server.');
  }

  List<dynamic> _decodeList(http.Response response) {
    if (response.body.isEmpty) {
      return <dynamic>[];
    }
    final decoded = jsonDecode(response.body);
    if (decoded is List<dynamic>) {
      return decoded;
    }
    throw const ApiException(message: 'Unexpected list format from server.');
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) {
          return detail;
        }
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map<String, dynamic> && first['msg'] is String) {
            return first['msg'] as String;
          }
        }
      }
    } catch (_) {
      // Fall through to status-based message.
    }
    if (response.statusCode == 429) {
      return 'Too many requests. Please wait a moment and try again.';
    }
    if (response.statusCode >= 500) {
      return 'Server error (${response.statusCode}). Please try again shortly.';
    }
    return 'Request failed (${response.statusCode}).';
  }

  void dispose() {
    _client.close();
  }
}
