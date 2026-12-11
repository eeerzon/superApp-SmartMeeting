import 'package:flutter/material.dart';

/// Helper data perangkat dari `/remote/room` & `/remote/devices/state`,
/// dipakai di Dashboard dan halaman Perangkat.

/// Kategori perangkat, mis. "Display", "Keamanan".
String kategoriOf(Map<String, dynamic> d) =>
    d['kategori']?.toString() ?? 'Lainnya';

IconData kategoriIcon(String kategori) {
  final k = kategori.toLowerCase();
  if (k.contains('display')) return Icons.cast_rounded;
  if (k.contains('keamanan')) return Icons.sensor_door_outlined;
  if (k.contains('audio')) return Icons.speaker_outlined;
  if (k.contains('kamera')) return Icons.videocam_outlined;
  if (k.contains('ac') || k.contains('pendingin')) {
    return Icons.ac_unit_rounded;
  }
  if (k.contains('lampu') || k.contains('cahaya')) {
    return Icons.lightbulb_outline_rounded;
  }
  return Icons.devices_other_outlined;
}

IconData deviceIcon(Map<String, dynamic> d) {
  switch (d['jenis_kontrol']) {
    case 'ifp':
      return Icons.cast_rounded;
    case 'pintu':
      return Icons.sensor_door_outlined;
  }
  return kategoriIcon(kategoriOf(d));
}

IconData inputIcon(String kode) {
  if (kode.contains('android')) return Icons.android_rounded;
  if (kode.contains('vga')) return Icons.settings_input_component_rounded;
  if (kode.contains('wireless') || kode.contains('cast')) {
    return Icons.cast_rounded;
  }
  return Icons.settings_input_hdmi_rounded;
}

/// Kode perintah input → nama input di status, mis. `input_hdmi1` → `HDMI1`.
/// Contoh: `input_hdmi1`, `HDMI1`, `HDMI 1`, `hdmi-1` → `HDMI1`.
String inputKey(String value) => value
    .toLowerCase()
    .replaceFirst('input_', '')
    .replaceAll(RegExp('[^a-z0-9]'), '')
    .toUpperCase();

String capitalize(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

List<Map<String, dynamic>> perintahOf(Map<String, dynamic> d) {
  return (d['perintah'] as List? ?? [])
      .whereType<Map<String, dynamic>>()
      .toList();
}

Map<String, dynamic>? findPerintah(Map<String, dynamic> d, String kode) {
  for (final p in perintahOf(d)) {
    if (p['kode'] == kode) return p;
  }
  return null;
}

bool hasParameter(Map<String, dynamic> p) =>
    p['parameter'] is Map && (p['parameter'] as Map).isNotEmpty;

/// Status dipantau mini PC dan perangkatnya online.
bool isOnline(Map<String, dynamic>? state) =>
    state != null && state['dipantau'] != false && state['online'] == true;

/// Status dipantau tapi perangkat tidak online.
bool isOffline(Map<String, dynamic>? state) =>
    state != null && state['dipantau'] != false && state['online'] != true;

/// Tandai perintah yang sesuai status saat ini, mis. input aktif atau daya.
bool isPerintahActive(Map<String, dynamic> p, Map<String, dynamic>? state) {
  if (!isOnline(state)) return false;
  final kode = '${p['kode']}';
  if (kode.startsWith('input_') && state!['input'] != null) {
    return inputKey(kode) == inputKey('${state['input']}');
  }
  return switch (kode) {
    'power_on' => state!['daya'] == 'on',
    'power_off' => state!['daya'] == 'off',
    'hibernate' => state!['daya'] == 'hibernate',
    'mute' => state!['bisu'] == true,
    'unmute' => state!['bisu'] == false,
    _ => false,
  };
}

/// Jam:menit, mis. 09:05.
String hourMinute(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';
