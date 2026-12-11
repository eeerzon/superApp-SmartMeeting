import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:smart_meeting_controller/services/lang_service.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

class ApiService {
  /// Dipanggil saat endpoint ber-token membalas 401 (token dicabut admin).
  /// Diisi di main.dart: hapus token & kembali ke halaman input kode.
  static void Function()? onUnauthorized;

  static const _defaultTimeout = Duration(seconds: 15);

  /// [host] = server tujuan; null = alamat server Smart Meeting yang diisi user
  /// ([StorageService.getBaseUrl]). Diisi untuk server lain, mis. server
  /// perintah di mini PC. [extraHeaders] untuk header tambahan (mis. `X-API-Key`).
  static Future<Map<String, dynamic>?> post(
    String endpoint, {
    Map<String, dynamic>? body,
    String? token,
    Duration timeout = _defaultTimeout,
    String? host,
    Map<String, String> extraHeaders = const {},
  }) async {
    host ??= await StorageService.getBaseUrl();
    if (host == null || host.isEmpty) return _baseUrlNotSet();

    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      ...extraHeaders,
    };

    final url = Uri.parse('$host$endpoint');

    try {
      final response = await http
          .post(
            url,
            headers: headers,
            body: body != null ? json.encode(body) : null,
          )
          .timeout(timeout);

      return _handleResponse(response, withToken: token != null);
    } on TimeoutException {
      return _error(
        controlBahasa('server_timeout', 'Server tidak merespons. Coba lagi.'),
        'TIMEOUT',
      );
    } catch (e) {
      return _error(
        controlBahasa(
          'network_error',
          'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        ),
        'NETWORK_ERROR',
      );
    }
  }

  static Future<Map<String, dynamic>?> get(
    String endpoint, {
    String? token,
    Duration timeout = _defaultTimeout,
    String? host,
    Map<String, String> extraHeaders = const {},
  }) async {
    host ??= await StorageService.getBaseUrl();
    if (host == null || host.isEmpty) return _baseUrlNotSet();

    final headers = {
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      ...extraHeaders,
    };

    final url = Uri.parse('$host$endpoint');

    try {
      final response = await http.get(url, headers: headers).timeout(timeout);

      return _handleResponse(response, withToken: token != null);
    } on TimeoutException {
      return _error(
        controlBahasa('server_timeout', 'Server tidak merespons. Coba lagi.'),
        'TIMEOUT',
      );
    } catch (e) {
      return _error(
        controlBahasa(
          'network_error',
          'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        ),
        'NETWORK_ERROR',
      );
    }
  }

  /// Format respons API: { success, data } atau { success: false, message, code }.
  /// Status HTTP ikut disimpan di 'http_status'.
  static Map<String, dynamic> _handleResponse(
    http.Response response, {
    required bool withToken,
  }) {
    if (response.statusCode == 401 && withToken) {
      onUnauthorized?.call();
    }

    final status = response.statusCode;
    Map<String, dynamic> result;
    try {
      result = json.decode(response.body) as Map<String, dynamic>;
      // Error 5xx bawaan Laravel ({"message": "Server Error"}) tidak berformat
      // API → tampilkan pesan umum + kode HTTP. Error 5xx berformat API
      // (mis. 503 MINIPC_TIDAK_TERHUBUNG) atau server perintah ({error: {...}})
      // tetap memakai pesannya sendiri.
      if (status >= 500 &&
          !result.containsKey('success') &&
          result['error'] is! Map) {
        result = _serverError(status, 'SERVER_ERROR');
      }
    } catch (_) {
      result = _serverError(status, 'INVALID_RESPONSE');
    }
    result['http_status'] = status;
    return result;
  }

  /// "Terjadi kesalahan pada server (HTTP 500). Hubungi admin."
  static Map<String, dynamic> _serverError(int status, String code) {
    return _error(
      controlBahasa(
        'server_error_kode',
        'Terjadi kesalahan pada server (HTTP {kode}). Hubungi admin.',
        {'kode': status},
      ),
      code,
    );
  }

  static Map<String, dynamic> _baseUrlNotSet() => _error(
        controlBahasa(
          'server_belum_diatur',
          'Alamat server belum diatur. Isi alamat server terlebih dahulu.',
        ),
        'BASE_URL_BELUM_DIATUR',
      );

  static Map<String, dynamic> _error(String message, String code) {
    return {
      'success': false,
      'message': message,
      'code': code,
      'data': null,
    };
  }
}
