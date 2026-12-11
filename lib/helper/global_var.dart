import 'package:flutter/material.dart';

// Alamat server Smart Meeting tidak lagi ditulis di sini: diisi user di halaman
// "Alamat server" (pages/server_setup.dart) dan disimpan di StorageService.
// Contoh: https://smartmeeting.onesia.id, http://192.168.69.196:8090

/// Navigator global, dipakai untuk pindah halaman dari luar widget
/// (mis. token dicabut → kembali ke halaman input kode).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
