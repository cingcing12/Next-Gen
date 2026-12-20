import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';

class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, this.statusCode);

  @override
  String toString() => message;
}

class ApiService {
  static void Function(String reason)? onForceLogout;

  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  static Future<Map<String, String>> _headers({bool auth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await _getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  static dynamic _handleResponse(http.Response res) {
    dynamic body;
    try {
      body = res.body.isNotEmpty ? jsonDecode(res.body) : null;
    } catch (_) {
      body = res.body;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }

    final msg = (body is Map && body['message'] != null)
        ? body['message'].toString()
        : 'Request failed (${res.statusCode})';

    if (res.statusCode == 401 &&
        (msg == 'User is blocked' || msg == 'Not authorized, user not found')) {
      onForceLogout?.call(
        msg == 'User is blocked'
            ? 'Your account has been blocked by an administrator.'
            : 'Your account is no longer active.',
      );
    }

    throw ApiException(msg, res.statusCode);
  }

  static Future<dynamic> get(String path, {bool auth = true}) async {
    final res = await http.get(
      Uri.parse('${Env.apiUrl}$path'),
      headers: await _headers(auth: auth),
    );
    return _handleResponse(res);
  }

  static Future<dynamic> post(String path, Map<String, dynamic> data, {bool auth = true}) async {
    final res = await http.post(
      Uri.parse('${Env.apiUrl}$path'),
      headers: await _headers(auth: auth),
      body: jsonEncode(data),
    );
    return _handleResponse(res);
  }

  static Future<dynamic> put(String path, Map<String, dynamic> data, {bool auth = true}) async {
    final res = await http.put(
      Uri.parse('${Env.apiUrl}$path'),
      headers: await _headers(auth: auth),
      body: jsonEncode(data),
    );
    return _handleResponse(res);
  }

  static Future<dynamic> delete(String path, {bool auth = true}) async {
    final res = await http.delete(
      Uri.parse('${Env.apiUrl}$path'),
      headers: await _headers(auth: auth),
    );
    return _handleResponse(res);
  }

  static Future<dynamic> uploadBytes(
    String path, {
    required String fieldName,
    required List<int> bytes,
    required String filename,
    bool auth = true,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('${Env.apiUrl}$path'));
    if (auth) {
      final token = await _getToken();
      if (token != null && token.isNotEmpty) {
        req.headers['Authorization'] = 'Bearer $token';
      }
    }
    req.files.add(
      http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
    );
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    return _handleResponse(res);
  }
}
