import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:smart_meeting_controller/pages/dashboard.dart';
import 'package:smart_meeting_controller/pages/login_room.dart';
import 'package:smart_meeting_controller/pages/server_setup.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

class SplashLogoPage extends StatefulWidget {
  const SplashLogoPage({super.key});

  @override
  State<SplashLogoPage> createState() => _SplashLogoPageState();
}

class _SplashLogoPageState extends State<SplashLogoPage> {
  String appVersion = '';
  String? langCode;
  String? token;
  Map<String, dynamic>? getUserData;
  bool isTokenValid = false;
  Map<String, dynamic>? bahasa;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadVersion();

      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      _navigate();
    });
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      appVersion = 'v${info.version}';
    });
  }

  /// Urutan setup: alamat server → kode setup → alamat mini PC → dashboard.
  /// Langsung ke langkah pertama yang belum diisi.
  Future<void> _navigate() async {
    final baseUrl = await StorageService.getBaseUrl();
    final token = await StorageService.getToken();
    final miniPcUrl = await StorageService.getMiniPcUrl();
    if (!mounted) return;
    bool hasServer = baseUrl != null && baseUrl.isNotEmpty;
    bool hasToken = token != null && token.isNotEmpty;
    bool hasMiniPc = miniPcUrl != null && miniPcUrl.isNotEmpty;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => !hasServer
            ? const ServerSetupPage()
            : !hasToken
                ? const LoginRoom()
                : hasMiniPc
                    ? const DashboardPage()
                    : const LoginRoom(startWithMiniPc: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Image.asset(
              'assets/images/Logo-Onesia.png',
              width: 200,
              height: 200,
              fit: BoxFit.contain,
            ),
          ),
          Positioned(
            bottom: 20,
            child: Text(
              appVersion.isNotEmpty ? appVersion : '',
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
