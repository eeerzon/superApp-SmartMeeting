import 'package:flutter/foundation.dart';
import 'package:smart_meeting_controller/helper/device_utils.dart';
import 'package:smart_meeting_controller/helper/secret_keys.dart';
import 'package:smart_meeting_controller/services/api_services.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

class ApiResult {
  const ApiResult({
    required this.success,
    this.data,
    this.message,
    this.code,
  });

  final bool success;
  final Map<String, dynamic>? data;

  /// Pesan dari API, sudah Bahasa Indonesia & aman ditampilkan ke pengguna.
  final String? message;

  /// Kode galat dari API, untuk logika aplikasi.
  final String? code;

  factory ApiResult.from(Map<String, dynamic>? response) {
    final success = response?['success'] == true;
    final data = response?['data'];
    return ApiResult(
      success: success,
      data: data is Map<String, dynamic> ? data : null,
      message: response?['message']?.toString() ??
          (success
              ? null
              : controlBahasa('error_umum', 'Terjadi kesalahan. Coba lagi.')),
      code: response?['code']?.toString(),
    );
  }
}

/// Isi header `X-API-Key` ke server perintah mini PC.
enum CommandAuth {
  /// API key server perintah ([apiKeyCommandDevices] di secret_keys.dart).
  apiKeyLama,

  /// SN perangkat yang diberi perintah. Dipakai kalau backend sudah final.
  snPerangkat,
}

/// Pairing ruangan & data ruangan. Satu token = satu ruangan.
class RoomService {
  /// Tukar kode setup (XXXX-XXXX) dengan token, lalu simpan token di
  /// penyimpanan aman (Keychain / Keystore). Kode tidak disimpan.
  static Future<ApiResult> pair(String pairingCode) async {
    final response = await ApiService.post(
      '/api/v1/monitor/pair',
      body: {'pairing_code': pairingCode},
    );

    final result = ApiResult.from(response);
    final token = result.data?['token']?.toString() ?? '';

    if (!result.success || token.isEmpty) {
      return ApiResult(
        success: false,
        message: response?['http_status'] == 401
            ? controlBahasa(
                'kode_salah',
                'Kode salah atau sudah diganti admin. Masukkan kode terbaru.',
              )
            : result.message ??
                controlBahasa(
                  'gagal_hubungkan',
                  'Gagal menghubungkan ruangan.',
                ),
        code: result.code,
      );
    }

    await StorageService.setToken(token);
    return result;
  }

  /// Data ruangan + daftar perangkat.
  /// data = { room: {...}, kendali: { tersedia }, devices: [...] }
  static Future<ApiResult> fetchRoom() async {
    final response = await ApiService.get(
      '/api/v1/remote/room',
      token: await StorageService.getToken(),
    );
    return ApiResult.from(response);
  }

  /// Status ruangan + agenda meeting hari ini.
  /// data = { status: available | in_use, available_until, current_meeting,
  /// next_meeting, schedule, server_time, ... }
  static Future<ApiResult> fetchRoomStatus() async {
    final response = await ApiService.get(
      '/api/v1/monitor/room-status',
      token: await StorageService.getToken(),
    );
    return ApiResult.from(response);
  }

  /// Status semua perangkat di ruangan, ditanyakan langsung ke mini PC
  /// (server menunggu sampai 5 detik).
  /// data = { diperbarui_pada, devices: [{ id_perangkat, online, daya, volume,
  /// bisu, input, kontras, kecerahan, dipantau, perintah }] }
  /// Mini PC mati → gagal dengan code `MINIPC_TIDAK_TERHUBUNG` (503).
  static Future<ApiResult> fetchDeviceStates() async {
    final response = await ApiService.get(
      '/api/v1/remote/devices/state',
      token: await StorageService.getToken(),
    );
    return ApiResult.from(response);
  }

  // ---------------- PERINTAH PERANGKAT ----------------

  /// Port server perintah di mini PC kalau tidak ditulis di alamat.
  static const miniPcPort = 8000;

  /// API key yang dipakai sekarang. Ganti ke [CommandAuth.snPerangkat]
  /// kalau backend sudah final memakai SN perangkat sebagai API key.
  static CommandAuth commandAuth = CommandAuth.apiKeyLama;

  /// Nilai header `X-API-Key` untuk perintah ke [device] sesuai [commandAuth].
  static String? commandApiKey(Map<String, dynamic> device) =>
      switch (commandAuth) {
        CommandAuth.apiKeyLama => oldApiKey(),
        CommandAuth.snPerangkat => snApiKey(device),
      };

  /// API key lama; null kalau belum diisi di secret_keys.dart.
  static String? oldApiKey() =>
      apiKeyCommandDevices.trim().isEmpty ? null : apiKeyCommandDevices.trim();

  /// SN perangkat sebagai API key; null kalau SN belum diisi.
  static String? snApiKey(Map<String, dynamic> device) {
    final sn = device['sn']?.toString().trim() ?? '';
    return sn.isEmpty ? null : sn;
  }

  /// Batas nilai perintah `*_set` (body `value`). Volume mulai 1:
  /// 0 tidak dipakai server, untuk diam pakai `mute`.
  static const _valueRange = {
    'volume_set': (min: 1, max: 100),
    'contrast_set': (min: 0, max: 100),
    'brightness_set': (min: 0, max: 100),
  };

  /// Perintah yang wajib menyertakan `confirm: true` di body.
  static const _confirmCommands = {'power_off', 'hibernate', 'restart'};

  /// Batas waktu menunggu perangkat menjalankan perintah.
  static const _commandDeadline = Duration(seconds: 30);
  static const _commandPollInterval = Duration(seconds: 1);

  /// Kirim perintah ke satu perangkat dan tunggu sampai dijalankan:
  /// 1. POST /devices/{kode} → { command_id, status: pending }
  /// 2. GET /commands/{command_id} berulang sampai `acked`, `failed`, atau
  ///    `expired`. Lewat [_commandDeadline] → code `MINIPC_TIMEOUT`.
  /// [kode] dari `perintah[].kode` di data ruangan, mis. `power_on`, `volume_set`.
  /// Server = mini PC yang alamatnya diisi saat setup, API key dari
  /// [commandApiKey]. 401 dari server ini tidak mengeluarkan user dari ruangan.
  /// Berhasil → `data.state` berisi status terbaru dari readings mini PC
  /// (kalau bisa dibaca), supaya tampilan langsung ikut berubah.
  static Future<ApiResult> sendCommand(
    Map<String, dynamic> device,
    String kode, {
    Map<String, dynamic>? parameter,
  }) async {
    final host = await StorageService.getMiniPcUrl();
    if (host == null || host.isEmpty) {
      return ApiResult(
        success: false,
        message: controlBahasa(
          'minipc_belum_diatur',
          'Alamat mini PC belum diatur. Keluar, lalu masuk lagi untuk mengaturnya.',
        ),
        code: 'MINIPC_BELUM_DIATUR',
      );
    }

    final apiKey = commandApiKey(device);
    if (apiKey == null) {
      return commandAuth == CommandAuth.snPerangkat
          ? ApiResult(
              success: false,
              message: controlBahasa(
                'perangkat_tanpa_sn',
                'SN perangkat belum diisi. Hubungi admin.',
              ),
              code: 'PERANGKAT_TIDAK_BISA_DIKONTROL',
            )
          : ApiResult(
              success: false,
              message: controlBahasa(
                'api_key_belum_diatur',
                'API key server perintah belum diatur.',
              ),
              code: 'API_KEY_BELUM_DIATUR',
            );
    }
    final headers = {'X-API-Key': apiKey};

    final address = _commandAddress(device);
    if (address == null) {
      return ApiResult(
        success: false,
        message: controlBahasa(
          'perangkat_tanpa_alamat',
          'IP dan SN perangkat belum diisi. Hubungi admin.',
        ),
        code: 'PERANGKAT_TIDAK_BISA_DIKONTROL',
      );
    }

    final response = await ApiService.post(
      '/devices/$kode',
      host: host,
      extraHeaders: headers,
      body: {
        ...address,
        ...?_withValueRange(kode, parameter),
        if (_confirmCommands.contains(kode)) 'confirm': true,
        if (kode == 'open_door') ...{
          'message': 'Pintu dibuka dari aplikasi',
          'requested_by': 'superapp',
        },
      },
    );

    final commandId = response?['command_id'];
    if (commandId is! String) return _commandError(response);
    var result = await _waitForCommand(host, headers, commandId);
    // Pindah input ke sumber lain (mis. Android) bisa lebih lama dari batas
    // tunggu mini PC → dilaporkan timeout padahal inputnya sudah pindah
    // (13 Nov 2026). Pastikan lewat input_status sebelum dianggap gagal.
    if (result.code == 'MINIPC_TIMEOUT' &&
        kode.startsWith('input_') &&
        await _inputSwitched(host, headers, address, kode)) {
      result = const ApiResult(success: true, data: {});
    }
    if (!result.success) return result;

    // Setelah perintah, mini PC membaca ulang status layar (readings).
    final detail = await fetchMiniPcDevice(device);
    final state = readingsToState(detail.data?['readings']);
    return ApiResult(
      success: true,
      data: {...?result.data, if (state.isNotEmpty) 'state': state},
    );
  }

  /// Baca `input_status` beberapa kali: true kalau input layar sudah sama
  /// dengan tujuan perintah [kode], mis. `input_android` ↔ "ANDROID".
  static Future<bool> _inputSwitched(
    String host,
    Map<String, String> headers,
    Map<String, dynamic> address,
    String kode,
  ) async {
    for (var i = 0; i < 3; i++) {
      await Future.delayed(_inputCheckDelay);
      final response = await ApiService.post(
        '/devices/input_status',
        host: host,
        extraHeaders: headers,
        body: address,
      );
      final id = response?['command_id'];
      if (id is! String) return false;
      final check = await _waitForCommand(host, headers, id);
      final reading = check.data?['response'];
      final input = reading is Map ? reading['result'] : null;
      if (input != null && inputKey('$input') == inputKey(kode)) return true;
    }
    return false;
  }

  /// Jeda sebelum membaca ulang input; diperkecil di test.
  static Duration _inputCheckDelay = const Duration(seconds: 2);

  @visibleForTesting
  static set inputCheckDelay(Duration value) => _inputCheckDelay = value;

  /// `value` perintah `*_set` dibulatkan & dibatasi sesuai [_valueRange].
  static Map<String, dynamic>? _withValueRange(
    String kode,
    Map<String, dynamic>? parameter,
  ) {
    final range = _valueRange[kode];
    final value = parameter?['value'];
    if (range == null || value is! num) return parameter;
    return {
      ...parameter!,
      'value': value.round().clamp(range.min, range.max),
    };
  }

  /// Pintu dialamatkan lewat SN, perangkat lain lewat IP. Hanya boleh salah satu.
  static Map<String, dynamic>? _commandAddress(Map<String, dynamic> device) {
    final ip = device['ip']?.toString() ?? '';
    final sn = device['sn']?.toString() ?? '';
    final preferSn = device['jenis_kontrol'] == 'pintu';
    if (sn.isNotEmpty && (preferSn || ip.isEmpty)) return {'sn': sn};
    if (ip.isNotEmpty) return {'ip': ip};
    return null;
  }

  /// Gangguan jaringan saat mengecek tidak menggagalkan perintah: tetap dicek
  /// lagi sampai batas waktu, karena perintahnya mungkin sudah dijalankan.
  static Future<ApiResult> _waitForCommand(
    String host,
    Map<String, String> headers,
    String commandId,
  ) async {
    final deadline = DateTime.now().add(_commandDeadline);

    while (DateTime.now().isBefore(deadline)) {
      await Future.delayed(_commandPollInterval);
      final response = await ApiService.get(
        '/commands/$commandId',
        host: host,
        extraHeaders: headers,
        timeout: const Duration(seconds: 5),
      );

      switch (response?['status']) {
        case 'acked':
          return ApiResult(success: true, data: response);
        case 'failed':
          // Gagal karena perangkat telat membalas: perintahnya bisa saja tetap
          // dijalankan (mis. pindah input ke Android, 13 Nov 2026). Diperlakukan
          // seperti MINIPC_TIMEOUT supaya halaman memuat ulang status.
          final timedOut = _isTimeoutFailure(response!);
          return ApiResult(
            success: false,
            message: _commandFailureMessage(response) ??
                controlBahasa(
                  'perintah_gagal_perangkat',
                  'Perangkat tidak menjalankan perintah.',
                ),
            code: timedOut ? 'MINIPC_TIMEOUT' : 'PERINTAH_GAGAL',
          );
        case 'expired':
          return ApiResult(
            success: false,
            message: controlBahasa(
              'perintah_kedaluwarsa',
              'Perintah kedaluwarsa sebelum dijalankan perangkat.',
            ),
            code: 'PERINTAH_KEDALUWARSA',
          );
      }
    }

    return ApiResult(
      success: false,
      message: controlBahasa(
        'perintah_belum_selesai',
        'Perintah belum selesai dijalankan perangkat.',
      ),
      code: 'MINIPC_TIMEOUT',
    );
  }

  /// Alasan gagal dari check command, kalau server menyertakannya.
  /// Alasan gagal mentah dari check command, mis. `response: { error: "timeout" }`.
  static Object? _failureDetail(Map<String, dynamic> command) {
    final result = command['response'];
    final detail = command['error'] ??
        (result is Map ? result['error'] ?? result['message'] : null);
    return detail is Map ? detail['message'] : detail;
  }

  /// Perangkat tidak membalas (layar standby / booting / sedang pindah input).
  static bool _isTimeoutFailure(Map<String, dynamic> command) =>
      _failureDetail(command) == 'timeout';

  static String? _commandFailureMessage(Map<String, dynamic> command) {
    if (_isTimeoutFailure(command)) {
      return controlBahasa(
        'perangkat_tidak_merespons',
        'Perangkat tidak merespons. Perintah mungkin tetap dijalankan.',
      );
    }
    return _failureDetail(command)?.toString();
  }

  /// Error server perintah: { error: { code, message } }.
  /// Gangguan jaringan dari [ApiService] sudah berformat { message, code }.
  static ApiResult _commandError(Map<String, dynamic>? response) {
    final error = response?['error'];
    if (error is! Map) return ApiResult.from(response);

    final status = response?['http_status'];
    final code = error['code']?.toString();
    if (status == 401) {
      return ApiResult(
        success: false,
        message: controlBahasa(
          'api_key_ditolak',
          'API key ditolak server perintah. Hubungi admin.',
        ),
        code: 'API_KEY_DITOLAK',
      );
    }
    if (code == 'command_not_supported') {
      return ApiResult(
        success: false,
        message: controlBahasa(
          'perintah_tidak_didukung',
          'Perintah ini belum didukung perangkat.',
        ),
        code: 'PERINTAH_TIDAK_DIDUKUNG',
      );
    }
    if (code == 'ambiguous_device') {
      return ApiResult(
        success: false,
        message: controlBahasa(
          'perangkat_ambigu',
          'IP perangkat dipakai lebih dari satu perangkat. Hubungi admin.',
        ),
        code: 'PERANGKAT_AMBIGU',
      );
    }
    if (status == 404) {
      return ApiResult(
        success: false,
        message: controlBahasa(
          'perangkat_tidak_ditemukan',
          'Perangkat tidak ditemukan di server perintah.',
        ),
        code: 'PERANGKAT_TIDAK_DITEMUKAN',
      );
    }
    return ApiResult(
      success: false,
      message: error['message']?.toString() ??
          controlBahasa('error_umum', 'Terjadi kesalahan. Coba lagi.'),
      code: code,
    );
  }

  // ---------------- DATA PERANGKAT DI MINI PC ----------------

  /// Header ke server perintah untuk [device], atau null kalau mini PC /
  /// API key belum diatur.
  static Future<({String host, Map<String, String> headers})?> _miniPcRequest(
    Map<String, dynamic> device,
  ) async {
    final host = await StorageService.getMiniPcUrl();
    final apiKey = commandApiKey(device);
    if (host == null || host.isEmpty || apiKey == null) return null;
    return (host: host, headers: {'X-API-Key': apiKey});
  }

  /// Query `sn=` / `ip=` untuk [device], sama seperti alamat perintah.
  static String? _deviceQuery(Map<String, dynamic> device) {
    final address = _commandAddress(device);
    if (address == null) return null;
    final MapEntry(:key, :value) = address.entries.first;
    return '$key=${Uri.encodeQueryComponent('$value')}';
  }

  static ApiResult _miniPcNotReady() => ApiResult(
        success: false,
        message: controlBahasa(
          'minipc_belum_diatur',
          'Alamat mini PC belum diatur. Keluar, lalu masuk lagi untuk mengaturnya.',
        ),
        code: 'MINIPC_BELUM_DIATUR',
      );

  /// Detail perangkat di mini PC: `GET /devices?sn=` atau `?ip=`.
  /// data = { devinfo, readings: { power_status: { value, updated_at }, ... } }
  /// `readings` = status layar IFP terakhir dari cache mini PC; `{}` untuk pintu.
  static Future<ApiResult> fetchMiniPcDevice(
    Map<String, dynamic> device,
  ) async {
    final request = await _miniPcRequest(device);
    final query = _deviceQuery(device);
    if (request == null || query == null) return _miniPcNotReady();

    final response = await ApiService.get(
      '/devices?$query',
      host: request.host,
      extraHeaders: request.headers,
      timeout: const Duration(seconds: 5),
    );
    if (response == null || response['error'] is Map) {
      return _commandError(response);
    }
    if (response['success'] == false) return ApiResult.from(response);
    return ApiResult(success: true, data: response);
  }

  /// Minta mini PC membaca ulang status layar sekarang (`POST /devices/refresh_status`).
  /// Async: hasilnya dibaca lewat [fetchMiniPcDevice] → readings.
  /// Biasanya tidak perlu, mini PC sudah membaca ulang tiap 60 detik & setelah perintah.
  static Future<ApiResult> refreshMiniPcStatus(
    Map<String, dynamic> device,
  ) async {
    final request = await _miniPcRequest(device);
    final address = _commandAddress(device);
    if (request == null || address == null) return _miniPcNotReady();

    final response = await ApiService.post(
      '/devices/refresh_status',
      host: request.host,
      extraHeaders: request.headers,
      body: address,
    );
    if (response?['command_id'] is String) {
      return ApiResult(success: true, data: response);
    }
    return _commandError(response);
  }

  /// Riwayat perintah satu perangkat, terbaru dulu (`GET /devices/commands`).
  static Future<ApiResult> fetchCommandHistory(
    Map<String, dynamic> device, {
    int limit = 15,
  }) async {
    final request = await _miniPcRequest(device);
    final query = _deviceQuery(device);
    if (request == null || query == null) return _miniPcNotReady();

    final response = await ApiService.get(
      '/devices/commands?$query&limit=$limit',
      host: request.host,
      extraHeaders: request.headers,
    );
    if (response == null || response['error'] is Map) {
      return _commandError(response);
    }
    return ApiResult(success: true, data: response);
  }

  /// `readings` mini PC → format status aplikasi (seperti /remote/devices/state).
  /// Contoh readings (13 Nov 2026), `power_status` = "STANDBY" / "POWER ON":
  /// `{ power_status: {value: "STANDBY"}, input_status: {value: "ANDROID"},
  ///    volume_status: {value: 36}, mute_status: {value: false},
  ///    contrast_status: {value: 77}, brightness_status: {value: 53} }`
  /// `mute_status` = sedang dibisukan? (`false` = suara aktif). Terbukti 13 Nov 2026:
  /// balasan perintah `mute_status` `value: 1` (tidak bisu) → readings `false`.
  static Map<String, dynamic> readingsToState(Object? readings) {
    if (readings is! Map) return {};
    Object? valueOf(String key) {
      final reading = readings[key];
      return reading is Map ? reading['value'] : reading;
    }

    num? number(String key) {
      final value = valueOf(key);
      return value is num ? value : num.tryParse('${value ?? ''}');
    }

    String? text(String key) {
      final value = valueOf(key)?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    final mute = switch (valueOf('mute_status')) {
      final bool v => v,
      'true' => true,
      'false' => false,
      _ => null,
    };
    // Contoh nilai asli: "POWER ON", "STANDBY", "HIBERNATE".
    final power =
        text('power_status')?.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
    return {
      if (power != null)
        'daya': switch (power) {
          'ON' || 'POWERON' => 'on',
          'STANDBY' || 'OFF' || 'POWEROFF' => 'off',
          'HIBERNATE' || 'HIBERNATION' => 'hibernate',
          _ => power.toLowerCase(),
        },
      // Dicocokkan ke perintah input lewat inputKey, mis. "ANDROID" ↔ input_android.
      if (text('input_status') case final v?) 'input': v,
      if (number('volume_status') case final v?) 'volume': v,
      if (mute != null) 'bisu': mute,
      if (number('contrast_status') case final v?) 'kontras': v,
      if (number('brightness_status') case final v?) 'kecerahan': v,
    };
  }

  // ---------------- ALAMAT SERVER ----------------

  /// Isian alamat server → base URL server Smart Meeting, atau null kalau
  /// formatnya salah. Tanpa `http(s)://` dianggap `http://`; garis miring
  /// & `/api/v1` di akhir dibuang (endpoint sudah diawali `/api/v1`).
  /// `192.168.1.10:8090` → `http://192.168.1.10:8090`,
  /// `https://smartmeeting.onesia.id/` → `https://smartmeeting.onesia.id`.
  static String? serverUrlFrom(String input) {
    var text = input.trim();
    if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
    if (!text.contains('://')) text = 'http://$text';
    text = text
        .replaceFirst(RegExp(r'/+$'), '')
        .replaceFirst(RegExp(r'/api/v1$', caseSensitive: false), '');

    final uri = Uri.tryParse(text);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty ||
        !RegExp(r'^[A-Za-z0-9.-]+$').hasMatch(uri.host) ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    return text;
  }

  /// Cek alamat server Smart Meeting: `POST /api/v1/monitor/pair` tanpa kode.
  /// Server Smart Meeting membalas 422 ("pairing code field is required")
  /// tanpa efek apa pun; 401 juga dianggap benar. Selain itu = bukan server
  /// Smart Meeting / tidak terjangkau.
  static Future<ApiResult> checkServer(String url) async {
    final response = await ApiService.post(
      '/api/v1/monitor/pair',
      host: url,
      body: const {},
      timeout: const Duration(seconds: 8),
    );
    final status = response?['http_status'];
    if (status == 422 || status == 401) {
      return const ApiResult(success: true);
    }
    return ApiResult(
      success: false,
      message: switch (response?['code']) {
        'TIMEOUT' || 'NETWORK_ERROR' => controlBahasa(
            'server_tidak_terhubung',
            'Server tidak bisa dihubungi di alamat ini. '
                'Periksa alamat dan jaringan tablet.',
          ),
        _ => controlBahasa(
            'server_bukan_smart_meeting',
            'Alamat ini bukan server Smart Meeting. Periksa kembali alamatnya.',
          ),
      },
      code: 'SERVER_TIDAK_VALID',
    );
  }

  // ---------------- ALAMAT MINI PC ----------------

  /// Isian alamat → base URL server perintah, atau null kalau formatnya salah.
  /// `192.168.1.10` → `http://192.168.1.10:8000/api/v1`;
  /// port boleh ditulis, mis. `192.168.1.10:9000`.
  static String? miniPcUrlFrom(String input) {
    final address = input
        .trim()
        .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
        .replaceFirst(RegExp(r'/.*$'), '');
    final match =
        RegExp(r'^([A-Za-z0-9.-]+)(?::(\d{1,5}))?$').firstMatch(address);
    if (match == null) return null;
    final port = match.group(2) ?? '$miniPcPort';
    return 'http://${match.group(1)}:$port/api/v1';
  }

  /// Kebalikan [miniPcUrlFrom], untuk mengisi ulang form: port bawaan disembunyikan.
  static String miniPcInputFrom(String url) => url
      .replaceFirst('http://', '')
      .replaceFirst('/api/v1', '')
      .replaceFirst(RegExp(':$miniPcPort\$'), '');

  /// Cek alamat mini PC lewat `GET /health` (tanpa API key).
  /// Berhasil kalau balasannya `{ status: "ok", site, ... }`.
  static Future<ApiResult> checkMiniPc(String url) async {
    final response = await ApiService.get(
      '/health',
      host: url,
      timeout: const Duration(seconds: 5),
    );
    if (response?['status'] == 'ok') {
      return ApiResult(success: true, data: response);
    }
    return ApiResult(
      success: false,
      message: controlBahasa(
        'minipc_tidak_terhubung',
        'Mini PC tidak bisa dihubungi di alamat ini. '
            'Pastikan tablet satu jaringan dengan mini PC.',
      ),
      code: 'MINIPC_TIDAK_TERHUBUNG',
    );
  }

  /// Keluar dari ruangan: hapus alamat server, token (hasil kode setup), dan
  /// alamat mini PC, jadi setup berikutnya mulai dari awal (alamat server).
  static Future<void> logout() async {
    await StorageService.removeBaseUrl();
    await StorageService.removeToken();
    await StorageService.removeMiniPcUrl();
  }
}
