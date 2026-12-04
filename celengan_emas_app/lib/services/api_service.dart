import 'dart:async';
import 'dart:convert';
import 'dart:io';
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

class ForgotPinVerifyResult {
  const ForgotPinVerifyResult({required this.message, required this.resetToken});

  final String message;
  final String resetToken;
}


class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();


  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api',
  );
  static const String tokenKey = 'sanctum_token';
  static const Duration _timeout = Duration(seconds: 15);
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  
  /// deterministik yang memenuhi syarat minimal 8 karakter dan `confirmed`.
  static String passwordFromPin(String pin) {
    return 'CelenganEmas-$pin';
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
    String? email,
    String? phone,
    required String password,
  }) async {
    final body = <String, String>{'password': password};
    if (phone != null && phone.trim().isNotEmpty) {
      body['phone'] = normalizePhone(phone);
    } else if (email != null && email.trim().isNotEmpty) {
      body['email'] = email.trim().toLowerCase();
    }

    final payload = await _post('/login', body);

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
    String? phone,
    required String password,
  }) async {
    final body = <String, String>{
      'name': name,
      'email': email.trim().toLowerCase(),
      'password': password,
      'password_confirmation': password,
    };
    if (phone != null && phone.trim().isNotEmpty) {
      body['phone'] = normalizePhone(phone);
    }
    await _post('/register', body);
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

  static Future<OtpSendResult> sendForgotPinOtp({
    required String target,
    required String type,
  }) async {
    final payload = await _post('/forgot-pin/send-otp', <String, String>{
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

  static Future<ForgotPinVerifyResult> verifyForgotPinOtp({
    required String target,
    required String type,
    required String code,
  }) async {
    final payload = await _post('/forgot-pin/verify-otp', <String, String>{
      'target': target,
      'type': type,
      'code': code,
    });
    final data = payload['data'];
    final resetToken = data is Map ? data['reset_token'] : null;
    if (resetToken is! String || resetToken.isEmpty) {
      throw const ApiException('Token reset PIN tidak ditemukan dari server.');
    }

    return ForgotPinVerifyResult(
      message: payload['message'] is String
          ? payload['message'] as String
          : 'Kode OTP berhasil diverifikasi.',
      resetToken: resetToken,
    );
  }

  static Future<String> resetForgotPin({
    required String target,
    required String type,
    required String resetToken,
    required String pin,
    required String pinConfirmation,
  }) async {
    final payload = await _post('/forgot-pin/reset', <String, String>{
      'target': target,
      'type': type,
      'reset_token': resetToken,
      'pin': pin,
      'pin_confirmation': pinConfirmation,
    });
    return payload['message'] is String
        ? payload['message'] as String
        : 'PIN berhasil diperbarui.';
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
    final decoded = await getJson('/user');
    return _extractUser(decoded);
  }

  static Map<String, dynamic> _extractUser(Map<String, dynamic> decoded) {
    final data = decoded['data'] is Map ? decoded['data'] : decoded;
    final user = data is Map && data['user'] is Map ? data['user'] : data;
    if (user is! Map) {
      throw const ApiException('Format data pengguna tidak dikenali.');
    }
    return Map<String, dynamic>.from(user);
  }

  /// Memperbarui nama dan nomor telepon/WhatsApp pengguna (POST /api/user/profile).
  static Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? phone,
  }) async {
    final normalizedPhone =
        phone != null && phone.trim().isNotEmpty ? normalizePhone(phone) : null;
    final payload = await postJson('/user/profile', <String, dynamic>{
      'name': name.trim(),
      'phone': normalizedPhone,
    });
    return _extractUser(payload);
  }

  /// Mengunggah foto profil baru (POST /api/user/avatar) via multipart/form-data.
  static Future<Map<String, dynamic>> uploadAvatar(File imageFile) async {
    final token = await readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Kamu belum login.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/user/avatar'),
    )
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(
        await http.MultipartFile.fromPath('avatar', imageFile.path),
      );

    final http.Response response;
    try {
      final streamed = await request.send().timeout(_timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException(
        'Waktu koneksi ke server habis. Silakan coba lagi.',
      );
    } catch (error) {
      debugPrint('ApiService.uploadAvatar error: $error');
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
      );
    }

    final decoded = _decodeAndValidateResponse(response);
    return _extractUser(decoded);
  }

  /// Menghapus foto profil pengguna (DELETE /api/user/avatar).
  static Future<Map<String, dynamic>> deleteAvatar() async {
    final decoded = await deleteJson('/user/avatar');
    return _extractUser(decoded);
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

  /// Menghapus akun beserta seluruh data pengguna secara permanen (POST /api/user/delete).
  static Future<String> deleteAccount({required String pin}) async {
    final payload = await postJson('/user/delete', <String, dynamic>{
      'pin': pin,
    });
    await clearToken();
    return payload['message'] is String
        ? payload['message'] as String
        : 'Akun dan seluruh data berhasil dihapus.';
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
