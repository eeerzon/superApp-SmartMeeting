// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smart_meeting_controller/helper/loading_page.dart';
import 'package:smart_meeting_controller/pages/login_room.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';
import 'package:smart_meeting_controller/services/room_service.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

/// Langkah pertama setup tablet: alamat server Smart Meeting (base URL).
/// Dicek dulu ke server, lalu disimpan di [StorageService] → halaman kode setup.
class ServerSetupPage extends StatefulWidget {
  const ServerSetupPage({super.key});

  @override
  State<ServerSetupPage> createState() => _ServerSetupPageState();
}

class _ServerSetupPageState extends State<ServerSetupPage> {
  final controller = TextEditingController();
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  /// Isi ulang alamat server yang pernah disimpan.
  Future<void> _loadSaved() async {
    final url = await StorageService.getBaseUrl();
    if (url == null || !mounted || controller.text.isNotEmpty) return;
    controller.text = url;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/Logo-Onesia.png',
                  width: 150,
                  height: 150,
                  fit: BoxFit.contain,
                ),
                const SizedBox(
                  height: 8,
                ),
                Text(
                  controlBahasa('server_judul', 'Masukkan alamat server'),
                ),
                const SizedBox(
                  height: 8,
                ),
                TextField(
                  controller: controller,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                  onChanged: (_) => _clearError(),
                  onSubmitted: (_) => _onSave(),
                  decoration: _inputDecoration('1.2.3.10:8090'),
                ),
                const SizedBox(
                  height: 6,
                ),
                Text(
                  controlBahasa(
                    'server_bantuan',
                    'Contoh: 1.2.3.10:8090 atau https://smartmeeting.onesia.id',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(
                  height: 16,
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, child) {
                    final hasValue = value.text.trim().isNotEmpty;
                    return _nextButton(hasValue ? _onSave : null);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onSave() async {
    final url = RoomService.serverUrlFrom(controller.text);
    if (url == null) {
      setState(
        () => errorMessage = controlBahasa(
          'server_format_salah',
          'Format alamat tidak valid. Contoh: 192.168.1.10:8090',
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    showLoadingDialog(
      context,
      controlBahasa('server_memeriksa', 'Memeriksa server...'),
    );

    final result = await RoomService.checkServer(url);

    if (!mounted) return;
    hideLoadingDialog(context);

    if (!result.success) {
      setState(() => errorMessage = result.message);
      return;
    }

    await StorageService.setBaseUrl(url);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginRoom()),
    );
  }

  // ---------------- KOMPONEN ----------------

  void _clearError() {
    if (errorMessage != null) {
      setState(() => errorMessage = null);
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      errorText: errorMessage,
      errorMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.red.shade200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.red.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _nextButton(VoidCallback? onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.red.shade100,
        disabledForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(controlBahasa('next', 'Lanjut')),
    );
  }
}
