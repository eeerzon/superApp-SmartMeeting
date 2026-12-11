import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Teks aplikasi per bahasa dari `assets/lang/{kode}.json`, bagian "bahasa".
class LangService {
  static const languages = [
    (code: 'id', name: 'Bahasa Indonesia'),
    (code: 'en', name: 'English'),
  ];

  /// Kode bahasa aktif. MaterialApp ikut ganti locale saat nilainya berubah.
  static final langCode = ValueNotifier<String>('id');

  /// Isi "bahasa" untuk bahasa aktif. Dipakai lewat [controlBahasa].
  static Map<String, dynamic> bahasa = {};

  /// Muat teks bahasa [code]. Kalau file-nya tidak ada, pakai bahasa Indonesia.
  static Future<void> load(String code) async {
    try {
      bahasa = await getJsonData(code, 'bahasa');
    } catch (_) {
      if (code != 'id') return load('id');
      bahasa = {};
    }
    langCode.value = code;
  }

  static Future<Map<String, dynamic>> getJsonData(
    String langCode,
    String header,
  ) async {
    final String response =
        await rootBundle.loadString('assets/lang/$langCode.json');
    final data = json.decode(response);
    return Map<String, dynamic>.from(data[header]);
  }
}

/// Teks [key] di bahasa aktif, atau [fallback] kalau key belum ada.
/// `{nama}` di teks diganti nilai dari [args],
/// mis. `controlBahasa('tidak_terhubung', '{nama} tidak terhubung', {'nama': 'IFP'})`.
String controlBahasa(
  String key,
  String fallback, [
  Map<String, Object?> args = const {},
]) {
  var text = LangService.bahasa[key]?.toString() ?? fallback;
  args.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
  return text;
}
