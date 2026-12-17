import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/gold_certificate.dart';
import '../models/gold_market_price.dart';
import '../models/user_notification.dart';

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
    final decoded = await sendMultipart(
      '/user/avatar',
      fileField: 'avatar',
      file: imageFile,
    );
    return _extractUser(decoded);
  }

  /// Menghapus foto profil pengguna (DELETE /api/user/avatar).
  static Future<Map<String, dynamic>> deleteAvatar() async {
    final decoded = await deleteJson('/user/avatar');
    return _extractUser(decoded);
  }

  /// Memperbarui target tabungan emas (gram) pengguna (PUT /api/user/target).
  static Future<Map<String, dynamic>> updateTargetGrams(
    double targetGrams,
  ) async {
    final payload = await putJson('/user/target', <String, dynamic>{
      'target_grams': targetGrams,
    });
    return _extractUser(payload);
  }

  /// Mengubah PIN keamanan akun (PUT /api/user/change-pin).
  static Future<String> changePin({
    required String currentPin,
    required String newPin,
    required String newPinConfirmation,
  }) async {
    final payload = await putJson('/user/change-pin', <String, dynamic>{
      'current_pin': currentPin,
      'new_pin': newPin,
      'new_pin_confirmation': newPinConfirmation,
    });
    return payload['message'] is String
        ? payload['message'] as String
        : 'PIN keamanan berhasil diperbarui.';
  }

  /// Memperbarui preferensi notifikasi harga emas (PUT /api/user/notification-preference).
  static Future<Map<String, dynamic>> updateNotificationPreference(
    bool enabled,
  ) async {
    final payload = await putJson(
      '/user/notification-preference',
      <String, dynamic>{'price_alert_enabled': enabled},
    );
    return _extractUser(payload);
  }

  /// Memuat daftar notifikasi pengguna (GET /api/notifications).
  static Future<UserNotificationFeed> fetchNotifications() async {
    final payload = await getJson('/notifications');
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException('Data notifikasi tidak valid.');
    }
    return UserNotificationFeed.fromJson(Map<String, dynamic>.from(data));
  }

  /// Menandai 1 notifikasi sudah dibaca (PATCH /api/notifications/{id}/read).
  static Future<void> markNotificationRead(int id) async {
    await patchJson('/notifications/$id/read');
  }

  /// Menandai semua notifikasi sudah dibaca (PATCH /api/notifications/read-all).
  static Future<void> markAllNotificationsRead() async {
    await patchJson('/notifications/read-all');
  }

  /// Menghapus 1 notifikasi (DELETE /api/notifications/{id}).
  static Future<void> deleteNotification(int id) async {
    await deleteJson('/notifications/$id');
  }

  /// Menghapus semua notifikasi milik pengguna (DELETE /api/notifications).
  static Future<void> clearAllNotifications() async {
    await deleteJson('/notifications');
  }

  /// Mengambil riwayat harga emas publik untuk rentang `1m`, `6m`, `1y`, `3y`, `5y`.
  static Future<GoldPriceHistory> fetchGoldPriceHistory({
    required String range,
  }) async {
    final payload = await getJson(
      '/gold-prices/history',
      requiresAuth: false,
      queryParameters: <String, String>{'range': range},
    );
    final data = payload['data'];
    if (data is! Map) {
      throw const ApiException('Data riwayat harga emas tidak valid.');
    }
    return GoldPriceHistory.fromJson(Map<String, dynamic>.from(data));
  }

  /// Memuat daftar sertifikat emas pengguna dengan pencarian opsional.
  static Future<List<GoldCertificate>> fetchCertificates({
    String? search,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final payload = await getJson(
      '/certificates',
      queryParameters: query.isEmpty ? null : query,
    );
    final data = payload['data'];
    final rawList = data is Map ? data['certificates'] : null;
    if (rawList is! List) {
      throw const ApiException('Data sertifikat tidak valid.');
    }
    return rawList
        .whereType<Map>()
        .map(
          (item) => GoldCertificate.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  /// Menyimpan sertifikat baru beserta file lampiran (PDF/JPG/PNG).
  static Future<GoldCertificate> createCertificate({
    required String title,
    String? issuer,
    required String serialNumber,
    double? weight,
    String? notes,
    int? goldAssetId,
    required File file,
  }) async {
    final fields = <String, String>{
      'title': title.trim(),
      'serial_number': serialNumber.trim(),
      if (issuer != null && issuer.trim().isNotEmpty) 'issuer': issuer.trim(),
      if (weight != null && weight > 0) 'weight': weight.toString(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (goldAssetId != null) 'gold_asset_id': goldAssetId.toString(),
    };

    final payload = await sendMultipart(
      '/certificates',
      fields: fields,
      fileField: 'file',
      file: file,
    );
    return _extractCertificate(payload);
  }

  /// Memperbarui metadata dan/atau file lampiran sertifikat yang sudah ada.
  static Future<GoldCertificate> updateCertificate({
    required int id,
    required String title,
    String? issuer,
    required String serialNumber,
    double? weight,
    String? notes,
    int? goldAssetId,
    File? file,
  }) async {
    final fields = <String, String>{
      '_method': 'PUT',
      'title': title.trim(),
      'serial_number': serialNumber.trim(),
      'issuer': issuer?.trim() ?? '',
      'notes': notes?.trim() ?? '',
      'gold_asset_id': goldAssetId != null ? goldAssetId.toString() : '',
      if (weight != null && weight > 0) 'weight': weight.toString(),
    };

    final Map<String, dynamic> payload;
    if (file != null) {
      payload = await sendMultipart(
        '/certificates/$id',
        fields: fields,
        fileField: 'file',
        file: file,
      );
    } else {
      payload = await postJson('/certificates/$id', <String, dynamic>{
        '_method': 'PUT',
        'title': title.trim(),
        'serial_number': serialNumber.trim(),
        'issuer': issuer != null && issuer.trim().isNotEmpty
            ? issuer.trim()
            : null,
        'notes': notes != null && notes.trim().isNotEmpty ? notes.trim() : null,
        'gold_asset_id': goldAssetId,
        if (weight != null && weight > 0) 'weight': weight,
      });
    }

    return _extractCertificate(payload);
  }

  /// Menghapus sertifikat beserta file fisiknya dari server.
  static Future<void> deleteCertificate(int id) async {
    await deleteJson('/certificates/$id');
  }

  static GoldCertificate _extractCertificate(Map<String, dynamic> payload) {
    final data = payload['data'];
    final certMap =
        data is Map && data['certificate'] is Map ? data['certificate'] : data;
    if (certMap is! Map) {
      throw const ApiException('Format data sertifikat tidak dikenali.');
    }
    return GoldCertificate.fromJson(Map<String, dynamic>.from(certMap));
  }

  /// Mengirim request `multipart/form-data` terautentikasi dengan file opsional.
  static Future<Map<String, dynamic>> sendMultipart(
    String path, {
    Map<String, String>? fields,
    String? fileField,
    File? file,
  }) async {
    final token = await readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Kamu belum login.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl$path'),
    )
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token';

    if (fields != null) {
      request.fields.addAll(fields);
    }
    if (fileField != null && file != null) {
      request.files.add(
        await http.MultipartFile.fromPath(fileField, file.path),
      );
    }

    final http.Response response;
    try {
      final streamed = await request.send().timeout(_timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException(
        'Waktu koneksi ke server habis. Silakan coba lagi.',
      );
    } catch (error) {
      debugPrint('ApiService.sendMultipart($path) error: $error');
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi Anda.',
      );
    }

    return _decodeAndValidateResponse(response);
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

  /// Melakukan PATCH JSON request ke endpoint terautentikasi.
  static Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) async {
    return _sendRequest(
      method: 'PATCH',
      path: path,
      requiresAuth: requiresAuth,
      jsonBody: body,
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
        case 'PATCH':
          response = await http
              .patch(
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
