// ignore_for_file: non_constant_identifier_names

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static Future<void> setToken(String token) async {
    await _storage.write(key: 'token', value: token);
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: 'token');
  }

  static Future<void> removeToken() async {
    await _storage.delete(key: 'token');
  }

  /// Alamat server Smart Meeting (Laravel), mis. `http://192.168.1.10:8090`.
  /// Diisi user di halaman pertama setup, sebelum kode setup ruangan.
  static Future<void> setBaseUrl(String url) async {
    await _storage.write(key: 'base_url', value: url);
  }

  static Future<String?> getBaseUrl() async {
    return await _storage.read(key: 'base_url');
  }

  static Future<void> removeBaseUrl() async {
    await _storage.delete(key: 'base_url');
  }

  /// Base URL server perintah di mini PC, mis. `http://192.168.1.10:8000/api/v1`.
  static Future<void> setMiniPcUrl(String url) async {
    await _storage.write(key: 'minipc_url', value: url);
  }

  static Future<String?> getMiniPcUrl() async {
    return await _storage.read(key: 'minipc_url');
  }

  static Future<void> removeMiniPcUrl() async {
    await _storage.delete(key: 'minipc_url');
  }

  static Future<void> setLanguage(String langCode) async {
    await _storage.write(key: 'language_code', value: langCode);
  }

  static Future<String?> getLanguage() async {
    return await _storage.read(key: 'language_code');
  }
}
