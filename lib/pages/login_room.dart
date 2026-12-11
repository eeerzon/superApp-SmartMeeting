// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smart_meeting_controller/helper/loading_page.dart';
import 'package:smart_meeting_controller/pages/dashboard.dart';
import 'package:smart_meeting_controller/pages/server_setup.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';
import 'package:smart_meeting_controller/services/room_service.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

class RoomTokenFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text.replaceAll('-', '').toUpperCase();

    if (raw.isEmpty) {
      return const TextEditingValue(text: '');
    }

    final buffer = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      if (i == 4) buffer.write('-');
      buffer.write(raw[i]);
    }
    final formatted = buffer.toString();

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Setup tablet setelah alamat server ([ServerSetupPage]), 2 langkah:
/// 1. Kode setup ruangan (XXXX-XXXX) → token.
/// 2. Alamat IP mini PC ruangan → dicek lewat /health, lalu disimpan.
class LoginRoom extends StatefulWidget {
  const LoginRoom({
    super.key,
    this.message,
    this.startWithMiniPc = false,
  });

  /// Pesan awal, mis. saat token dicabut admin.
  final String? message;

  /// Langsung ke langkah alamat mini PC (token sudah ada).
  final bool startWithMiniPc;

  @override
  State<LoginRoom> createState() => _LoginRoomState();
}

class _LoginRoomState extends State<LoginRoom> {
  final controller = TextEditingController();
  final miniPcController = TextEditingController();
  late String? errorMessage = widget.message;
  late bool askMiniPc = widget.startWithMiniPc;

  @override
  void initState() {
    super.initState();
    _loadMiniPc();
  }

  @override
  void dispose() {
    controller.dispose();
    miniPcController.dispose();
    super.dispose();
  }

  /// Isi ulang alamat mini PC yang pernah disimpan.
  Future<void> _loadMiniPc() async {
    final url = await StorageService.getMiniPcUrl();
    if (url == null || !mounted || miniPcController.text.isNotEmpty) return;
    miniPcController.text = RoomService.miniPcInputFrom(url);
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
                ...askMiniPc ? _miniPcForm() : _codeForm(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- LANGKAH 1: KODE SETUP ----------------

  List<Widget> _codeForm() {
    return [
      Text(
        controlBahasa('login_judul', 'Masukkan kode setup ruangan'),
      ),
      const SizedBox(
        height: 8,
      ),
      TextField(
        controller: controller,
        textAlign: TextAlign.center,
        inputFormatters: [
          RoomTokenFormatter(),
          LengthLimitingTextInputFormatter(9),
        ],
        textCapitalization: TextCapitalization.characters,
        onChanged: (_) => _clearError(),
        onSubmitted: (_) => _onNext(),
        decoration: _inputDecoration('XXXX-XXXX'),
      ),
      const SizedBox(
        height: 16,
      ),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, child) {
          // Kode lengkap: XXXX-XXXX (9 karakter).
          final hasValue = value.text.trim().length == 9;
          return _nextButton(hasValue ? _onNext : null);
        },
      ),
      const SizedBox(
        height: 4,
      ),
      TextButton(
        onPressed: _changeServer,
        style: TextButton.styleFrom(foregroundColor: Colors.grey.shade700),
        child: Text(controlBahasa('ubah_server', 'Ubah alamat server')),
      ),
    ];
  }

  /// Kembali ke langkah alamat server (alamat lama diisi ulang di form).
  void _changeServer() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ServerSetupPage()),
    );
  }

  Future<void> _onNext() async {
    final code = controller.text.trim();
    if (code.length != 9) return;

    FocusScope.of(context).unfocus();
    showLoadingDialog(
      context,
      controlBahasa('login_memuat', 'Menghubungkan ruangan...'),
    );

    final result = await RoomService.pair(code);

    if (!mounted) return;
    hideLoadingDialog(context);

    if (!result.success) {
      setState(() => errorMessage = result.message);
      return;
    }

    // Pairing berhasil → lanjut isi alamat mini PC.
    setState(() {
      errorMessage = null;
      askMiniPc = true;
    });
  }

  // ---------------- LANGKAH 2: ALAMAT MINI PC ----------------

  List<Widget> _miniPcForm() {
    return [
      Text(
        controlBahasa('minipc_judul', 'Masukkan alamat IP mini PC ruangan'),
      ),
      const SizedBox(
        height: 8,
      ),
      TextField(
        controller: miniPcController,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.url,
        autocorrect: false,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9.:-]')),
        ],
        onChanged: (_) => _clearError(),
        onSubmitted: (_) => _onSaveMiniPc(),
        decoration: _inputDecoration('192.168.1.10'),
      ),
      const SizedBox(
        height: 6,
      ),
      Text(
        controlBahasa(
          'minipc_bantuan',
          'Tablet harus satu jaringan dengan mini PC. Port bawaan 8000.',
        ),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
      ),
      const SizedBox(
        height: 16,
      ),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: miniPcController,
        builder: (context, value, child) {
          final hasValue = value.text.trim().isNotEmpty;
          return _nextButton(hasValue ? _onSaveMiniPc : null);
        },
      ),
    ];
  }

  Future<void> _onSaveMiniPc() async {
    final url = RoomService.miniPcUrlFrom(miniPcController.text);
    if (url == null) {
      setState(
        () => errorMessage = controlBahasa(
          'minipc_format_salah',
          'Format alamat tidak valid. Contoh: 192.168.1.10',
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    showLoadingDialog(
      context,
      controlBahasa('minipc_memeriksa', 'Memeriksa mini PC...'),
    );

    final result = await RoomService.checkMiniPc(url);

    if (!mounted) return;
    hideLoadingDialog(context);

    if (!result.success) {
      setState(() => errorMessage = result.message);
      return;
    }

    await StorageService.setMiniPcUrl(url);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const DashboardPage()),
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
