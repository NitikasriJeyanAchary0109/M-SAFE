import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.isNetwork = false});
  final String message;
  final int? statusCode;
  final bool isNetwork;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ?? _resolveDefaultBaseUrl(),
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? _token;

  static String _resolveDefaultBaseUrl() {
    const defined = String.fromEnvironment('MSAFE_API_URL', defaultValue: '');
    if (defined.isNotEmpty) return defined;
    if (kIsWeb) return 'http://localhost:3001';
    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:3001';
    return 'http://localhost:3001';
  }

  String get wsUrl {
    final uri = Uri.parse(baseUrl);
    final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
    return uri.replace(scheme: scheme, path: '/ws').toString();
  }

  void setToken(String? token) {
    _token = token;
  }

  String? get token => _token;

  Map<String, String> _headers({bool jsonBody = false}) {
    final h = <String, String>{};
    if (jsonBody) h['Content-Type'] = 'application/json';
    if (_token != null && _token!.isNotEmpty) {
      h['Authorization'] = 'Bearer $_token';
    }
    return h;
  }

  Future<Map<String, dynamic>> getJson(String path, {Duration timeout = const Duration(seconds: 6)}) async {
    try {
      final res = await _client.get(Uri.parse('$baseUrl$path'), headers: _headers()).timeout(timeout);
      return _decodeObject(res);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach M-SAFE server: $e', isNetwork: true);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    try {
      final res = await _client
          .post(Uri.parse('$baseUrl$path'), headers: _headers(jsonBody: true), body: jsonEncode(body))
          .timeout(timeout);
      return _decodeObject(res);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach M-SAFE server: $e', isNetwork: true);
    }
  }

  Future<Map<String, dynamic>> patchJson(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    try {
      final res = await _client
          .patch(Uri.parse('$baseUrl$path'), headers: _headers(jsonBody: true), body: jsonEncode(body))
          .timeout(timeout);
      return _decodeObject(res);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach M-SAFE server: $e', isNetwork: true);
    }
  }

  Future<Uint8List> getBytes(String path, {Duration timeout = const Duration(seconds: 20)}) async {
    try {
      final res = await _client.get(Uri.parse('$baseUrl$path'), headers: _headers()).timeout(timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        String msg = 'Download failed (${res.statusCode})';
        try {
          final parsed = jsonDecode(res.body);
          if (parsed is Map && parsed['error'] != null) msg = parsed['error'].toString();
        } catch (_) {}
        throw ApiException(msg, statusCode: res.statusCode);
      }
      return res.bodyBytes;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach M-SAFE server: $e', isNetwork: true);
    }
  }

  Map<String, dynamic> _decodeObject(http.Response res) {
    Map<String, dynamic> data = {};
    if (res.body.isNotEmpty) {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = data['error']?.toString() ?? 'Request failed (${res.statusCode})';
      throw ApiException(msg, statusCode: res.statusCode);
    }
    return data;
  }
}
