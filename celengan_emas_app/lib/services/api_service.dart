import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Hasil pengiriman kode OTP dari server.
class OtpSendResult {
  const OtpSendResult({
    required this.message,
    required this.expiresInSeconds,
    required this.resendCooldownSeconds,
  });

  final String message;
  final int expiresInSeconds;
  final int resendCooldownSeconds;
}

class AuthResult {
  const AuthResult({required this.token, required this.message});

  final String token;
  final String message;
}


class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();


  static const String baseUrl = 'http://localhost:8000/api';
  static const String tokenKey = 'sanctum_token';
  static const Duration _timeout = Duration(seconds: 15);
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  
  /// deterministik yang memenuhi syarat minimal 8 karakter dan `confirmed`.
  static String passwordFromPin(String pin, String email) {
    return 'CE-$pin-${email.trim().toLowerCase()}';
  }

  static String emailFromPhone(String phone) {
    return 'wa${normalizePhone(phone)}@celengan.local';
  }

  static String normalizePhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('62')) {
      return digits;
    }
    if (digits.startsWith('0')) {
      return '62${digits.substring(1)}';
    }
    if (digits.startsWith('8')) {
      return '62$digits';
    }
    return digits;
  }

  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final payload = await _post('/login', <String, String>{
      'email': email,
      'password': password,
    });

    final data = payload['data'];
    final token = data is Map ? data['token'] : payload['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Server tidak mengembalikan token autentikasi.');
    }
    await saveToken(token);

    return AuthResult(
      token: token,
      message: payload['message'] is String
          ? payload['message'] as String
          : 'Login berhasil.',
    );
  }

  static Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _post('/register', <String, String>{
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': password,
    });
  }

  static Future<OtpSendResult> sendOtp({
    required String target,
    required String type,
  }) async {
    final payload = await _post('/send-otp', <String, String>{
      'target': target,
      'type': type,
    });
    final data = payload['data'];
    final expiresIn = data is Map && data['expires_in_seconds'] is int
        ? data['expires_in_seconds'] as int
        : 300;
    final cooldown = data is Map && data['resend_cooldown_seconds'] is int
        ? data['resend_cooldown_seconds'] as int
        : 60;
    final message = payload['message'] is String
        ? payload['message'] as String
        : 'Kode OTP dikirim ke $target.';

    return OtpSendResult(
      message: message,
      expiresInSeconds: expiresIn,
      resendCooldownSeconds: cooldown,
    );
  }

  static Future<String> verifyOtp({
    required String target,
    required String type,
    required String code,
  }) async {
    final payload = await _post('/verify-otp', <String, String>{
      'target': target,
      'type': type,
      'code': code,
    });
    return payload['message'] is String
        ? payload['message'] as String
        : 'Kode OTP berhasil diverifikasi.';
  }

  static Future<void> saveToken(String token) async {
    await _storage.write(key: tokenKey, value: token);
  }

  static Future<String?> readToken() async {
    return _storage.read(key: tokenKey);
  }

  static Future<void> clearToken() async {
    await _storage.delete(key: tokenKey);
  }

  static Future<Map<String, dynamic>> getUser() async {
    final token = await readToken();
    if (token == null) {
      throw const ApiException('Kamu belum login.');
    }
    final http.Response response;
    try {
      response = await http.get(
        Uri.parse('$baseUrl/user'),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
      ).timeout(_timeout);
    } catch (_) {
      throw const ApiException('Tidak dapat terhubung ke server.');
    }
    if (response.statusCode != 200) {
      throw const ApiException('Sesi login berakhir. Silakan masuk lagi.');
    }
    final decoded = json.decode(response.body);
    final data = decoded is Map && decoded['data'] is Map ? decoded['data'] : decoded;
    final user = data is Map && data['user'] is Map ? data['user'] : data;
    return Map<String, dynamic>.from(user as Map);
  }

  /// Keluar dari akun (POST /api/logout) lalu hapus token yang tersimpan.
  /// Token tetap dihapus walaupun server tidak bisa dihubungi.
  static Future<void> logout() async {
    final token = await readToken();
    if (token != null) {
      try {
        await http.post(
          Uri.parse('$baseUrl/logout'),
          headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
        ).timeout(_timeout);
      } catch (_) {
        // Abaikan: yang penting token di perangkat terhapus.
      }
    }
    await clearToken();
  }

  /// Melakukan GET request ke endpoint JSON (dengan Bearer token opsional).
  static Future<Map<String, dynamic>> getJson(
    String path, {
    bool requiresAuth = true,
    Map<String, String>? queryParameters,
  }) async {
    return _sendRequest(
      method: 'GET',
      path: path,
      requiresAuth: requiresAuth,
      queryParameters: queryParameters,
    );
  }

  /// Melakukan POST JSON request ke endpoint terautentikasi.
  static Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    bool requiresAuth = true,
  }) async {
    return _sendRequest(
      method: 'POST',
      path: path,
      requiresAuth: requiresAuth,
      jsonBody: body,
    );
  }

  /// Melakukan PUT JSON request ke endpoint terautentikasi.
  static Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, dynamic> body, {
    bool requiresAuth = true,
  }) async {
    return _sendRequest(
      method: 'PUT',
      path: path,
      requiresAuth: requiresAuth,
      jsonBody: body,
    );
  }

  /// Melakukan DELETE request ke endpoint terautentikasi.
  static Future<Map<String, dynamic>> deleteJson(
    String path, {
    bool requiresAuth = true,
  }) async {
    return _sendRequest(
      method: 'DELETE',
      path: path,
      requiresAuth: requiresAuth,
    );
  }

  static Future<Map<String, dynamic>> _sendRequest({
    required String method,
    required String path,
    required bool requiresAuth,
    Map<String, String>? queryParameters,
    Map<String, dynamic>? jsonBody,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (jsonBody != null) 'Content-Type': 'application/json',
    };

    if (requiresAuth) {
      final token = await readToken();
      if (token == null || token.isEmpty) {
        throw const ApiException('Kamu belum login.');
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final baseUri = Uri.parse('$baseUrl$path');
    final uri = (queryParameters != null && queryParameters.isNotEmpty)
        ? baseUri.replace(queryParameters: queryParameters)
        : baseUri;

    final http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await http.get(uri, headers: headers).timeout(_timeout);
          break;
        case 'POST':
          response = await http
              .post(
                uri,
                headers: headers,
                body: jsonBody != null ? jsonEncode(jsonBody) : null,
              )
              .timeout(_timeout);
          break;
        case 'PUT':
          response = await http
              .put(
                uri,
                headers: headers,
                body: jsonBody != null ? jsonEncode(jsonBody) : null,
              )
              .timeout(_timeout);
          break;
        case 'DELETE':
          response =
              await http.delete(uri, headers: headers).timeout(_timeout);
          break;
        default:
          throw ApiException('Metode HTTP tidak didukung: $method');
      }
    } on TimeoutException {
      throw const ApiException(
        'Waktu koneksi ke server habis. Silakan coba lagi.',
      );
    } catch (error) {
      debugPrint('ApiService.$method($path) error: $error');
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
      );
    }

    return _decodeAndValidateResponse(response);
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body,
  ) async {
    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: body,
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
        'Waktu koneksi ke server habis. Silakan coba lagi.',
      );
    } catch (error) {
      debugPrint('ApiService._post($path) error: $error');
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
      );
    }

    return _decodeAndValidateResponse(response);
  }

  static Map<String, dynamic> _decodeAndValidateResponse(
    http.Response response,
  ) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('Respon server tidak dapat dibaca.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Format respon server tidak dikenali.');
    }

    final isSuccess = response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decoded['success'] != false;
    if (isSuccess) {
      return decoded;
    }

    throw ApiException(_errorMessage(decoded, response.statusCode));
  }

  static String _errorMessage(Map<String, dynamic> payload, int statusCode) {
    final errors = payload['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final messages = <String>[];
      errors.forEach((key, value) {
        if (value is List && value.isNotEmpty) {
          messages.add('$key: ${value.first}');
        } else if (value is String) {
          messages.add('$key: $value');
        }
      });
      if (messages.isNotEmpty) {
        return messages.join('\n');
      }
    }

    final message = payload['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    if (statusCode == 401) {
      return 'Sesi berakhir. Silakan masuk kembali.';
    }
    if (statusCode >= 500) {
      return 'Server sedang bermasalah. Silakan coba lagi nanti.';
    }
    return 'Permintaan gagal (kode $statusCode).';
  }
}
