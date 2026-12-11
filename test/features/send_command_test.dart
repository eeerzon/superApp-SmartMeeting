import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_meeting_controller/helper/secret_keys.dart';
import 'package:smart_meeting_controller/services/api_services.dart';
import 'package:smart_meeting_controller/services/room_service.dart';

/// Tes kirim perintah ke server perintah mini PC tanpa mini PC asli:
/// semua request dijawab [MockClient].
void main() {
  const miniPc = 'http://192.168.1.10:8000/api/v1';
  const ifp = {'nama': 'IFP', 'sn': 'ifp-1', 'ip': '192.168.1.50'};

  late List<http.Request> requests;

  setUp(() {
    requests = [];
    RoomService.commandAuth = CommandAuth.apiKeyLama;
    RoomService.inputCheckDelay = Duration.zero;
    FlutterSecureStorage.setMockInitialValues({'minipc_url': miniPc});
  });

  /// Jalankan [sendCommand] dengan server tiruan [handler].
  Future<ApiResult> send(
    Map<String, dynamic> device,
    String kode,
    Future<http.Response> Function(http.Request) handler, {
    Map<String, dynamic>? parameter,
  }) {
    final client = MockClient((request) {
      requests.add(request);
      return handler(request);
    });
    return http.runWithClient(
      () => RoomService.sendCommand(device, kode, parameter: parameter),
      () => client,
    );
  }

  http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json'},
      );

  /// Server tiruan: POST → pending, cek perintah → [status],
  /// detail perangkat → [readings].
  Future<http.Response> Function(http.Request) server({
    String status = 'acked',
    Map<String, dynamic>? readings,
  }) {
    return (request) async {
      if (request.method == 'POST') {
        return jsonResponse({'command_id': 'cmd-1', 'status': 'pending'}, 202);
      }
      if (request.url.path.endsWith('/commands/cmd-1')) {
        return jsonResponse({'command_id': 'cmd-1', 'status': status});
      }
      if (readings == null) {
        return jsonResponse(
          {
            'error': {'code': 'not_found', 'message': 'Not found'},
          },
          404,
        );
      }
      return jsonResponse({'sn': 'ifp-1', 'readings': readings});
    };
  }

  group('API key', () {
    test('default: API key lama, SN tidak dipakai', () async {
      final result = await send(ifp, 'power_on', server());

      expect(RoomService.commandAuth, CommandAuth.apiKeyLama);
      expect(result.success, isTrue);
      for (final r in requests) {
        expect(r.headers['X-API-Key'], apiKeyCommandDevices);
        expect(r.headers.containsKey('Authorization'), isFalse);
      }
    });

    test('mode SN: SN perangkat sebagai X-API-Key', () async {
      RoomService.commandAuth = CommandAuth.snPerangkat;
      await send(ifp, 'power_on', server());
      for (final r in requests) {
        expect(r.headers['X-API-Key'], 'ifp-1');
      }
    });

    test('mode SN: perangkat tanpa SN → gagal tanpa request', () async {
      RoomService.commandAuth = CommandAuth.snPerangkat;
      final result = await send(
        {'nama': 'IFP', 'ip': '192.168.1.50'},
        'power_on',
        server(),
      );
      expect(result.code, 'PERANGKAT_TIDAK_BISA_DIKONTROL');
      expect(requests, isEmpty);
    });

    test('API key lama: perangkat tanpa SN tetap bisa (lewat IP)', () async {
      final result = await send(
        {'nama': 'IFP', 'ip': '192.168.1.50'},
        'power_on',
        server(),
      );
      expect(result.success, isTrue);
    });

    test('snApiKey & oldApiKey', () {
      expect(RoomService.snApiKey(ifp), 'ifp-1');
      expect(RoomService.snApiKey({'sn': '  '}), isNull);
      expect(RoomService.oldApiKey(), isNotEmpty);
    });
  });

  test('alur perintah: POST, cek perintah, lalu baca readings', () async {
    final result = await send(
      ifp,
      'volume_set',
      server(
        readings: {
          'volume_status': {'value': 30, 'updated_at': '2026-11-12T10:00:00Z'},
          'mute_status': {'value': false},
          'contrast_status': {'value': '55'},
        },
      ),
      parameter: {'value': 30},
    );

    expect(requests.map((r) => '${r.method} ${r.url}'), [
      'POST $miniPc/devices/volume_set',
      'GET $miniPc/commands/cmd-1',
      'GET $miniPc/devices?ip=192.168.1.50',
    ]);
    expect(jsonDecode(requests[0].body), {'ip': '192.168.1.50', 'value': 30});
    expect(result.success, isTrue);
    expect(result.data?['state'], {'volume': 30, 'bisu': false, 'kontras': 55});
  });

  test('readings gagal dibaca → perintah tetap sukses tanpa state', () async {
    final result = await send(ifp, 'power_on', server());
    expect(result.success, isTrue);
    expect(result.data?.containsKey('state'), isFalse);
  });

  test('value *_set dibulatkan & dibatasi', () async {
    Future<Object?> sentValue(String kode, num value) async {
      requests.clear();
      await send(ifp, kode, server(), parameter: {'value': value});
      return jsonDecode(requests[0].body)['value'];
    }

    expect(await sentValue('volume_set', 0), 1); // 0 tidak dipakai server
    expect(await sentValue('volume_set', 42.6), 43);
    expect(await sentValue('contrast_set', 150), 100);
    expect(await sentValue('brightness_set', -5), 0);
  });

  test('pintu dialamatkan lewat SN, power_off menyertakan confirm', () async {
    const pintu = {'nama': 'Pintu', 'sn': 'door-1', 'jenis_kontrol': 'pintu'};
    await send(pintu, 'open_door', server());
    final openBody = jsonDecode(requests[0].body) as Map;
    expect(openBody['sn'], 'door-1');
    expect(openBody.containsKey('ip'), isFalse);
    expect(openBody['requested_by'], 'superapp');
    expect((openBody['message'] as String).length, lessThanOrEqualTo(30));
    expect(requests.last.url.toString(), '$miniPc/devices?sn=door-1');

    requests.clear();
    await send(ifp, 'power_off', server());
    expect(jsonDecode(requests[0].body)['confirm'], isTrue);
  });

  test('alamat mini PC belum diatur → gagal tanpa mengirim request', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final result = await send(ifp, 'power_on', server());
    expect(result.code, 'MINIPC_BELUM_DIATUR');
    expect(requests, isEmpty);
  });

  test('API key ditolak (401) → gagal, user tidak dikeluarkan', () async {
    var loggedOut = false;
    ApiService.onUnauthorized = () => loggedOut = true;

    final result = await send(
      ifp,
      'power_on',
      (_) async => jsonResponse(
        {
          'error': {'code': 'unauthorized', 'message': 'Invalid API key'},
        },
        401,
      ),
    );

    expect(result.success, isFalse);
    expect(result.code, 'API_KEY_DITOLAK');
    expect(loggedOut, isFalse);
    ApiService.onUnauthorized = null;
  });

  test('409 command_not_supported → PERINTAH_TIDAK_DIDUKUNG', () async {
    final result = await send(
      ifp,
      'show_message',
      (_) async => jsonResponse(
        {
          'error': {'code': 'command_not_supported', 'message': 'x'},
        },
        409,
      ),
    );
    expect(result.code, 'PERINTAH_TIDAK_DIDUKUNG');
  });

  test('perintah failed → PERINTAH_GAGAL dengan alasan dari server', () async {
    final result = await send(ifp, 'power_on', (request) async {
      if (request.method == 'POST') {
        return jsonResponse({'command_id': 'cmd-4', 'status': 'pending'});
      }
      return jsonResponse({'status': 'failed', 'error': 'Device unreachable'});
    });
    expect(result.code, 'PERINTAH_GAGAL');
    expect(result.message, 'Device unreachable');
  });

  group('pindah input lama dibalas (timeout)', () {
    /// input_xxx → failed timeout; input_status → [actual].
    Future<http.Response> Function(http.Request) inputServer(String actual) {
      return (request) async {
        final path = request.url.path;
        if (request.method == 'POST') {
          final id = path.endsWith('/input_status') ? 'cmd-read' : 'cmd-1';
          return jsonResponse({'command_id': id, 'status': 'pending'});
        }
        if (path.endsWith('/commands/cmd-1')) {
          return jsonResponse({
            'status': 'failed',
            'response': {'error': 'timeout'},
          });
        }
        if (path.endsWith('/commands/cmd-read')) {
          return jsonResponse({
            'status': 'acked',
            'response': {'value': 1, 'result': actual},
          });
        }
        return jsonResponse({
          'readings': {
            'input_status': {'value': actual},
          },
        });
      };
    }

    test('input ternyata sudah pindah → berhasil', () async {
      final result = await send(ifp, 'input_android', inputServer('ANDROID'));
      expect(result.success, isTrue);
      expect(result.data?['state'], {'input': 'ANDROID'});
      expect(
        requests.where((r) => r.url.path.endsWith('/input_status')),
        hasLength(1),
      );
    });

    test('input belum pindah → tetap MINIPC_TIMEOUT', () async {
      final result = await send(ifp, 'input_hdmi1', inputServer('ANDROID'));
      expect(result.success, isFalse);
      expect(result.code, 'MINIPC_TIMEOUT');
      expect(
        requests.where((r) => r.url.path.endsWith('/input_status')),
        hasLength(3),
      );
    });
  });

  test('readingsToState: format asli dari mini PC (13 Nov 2026)', () {
    expect(RoomService.readingsToState({}), isEmpty);
    expect(RoomService.readingsToState(null), isEmpty);
    expect(
      RoomService.readingsToState({
        'power_status': {'value': 'STANDBY', 'updated_at': '2026-11-13'},
        'input_status': {'value': 'ANDROID'},
        'volume_status': {'value': 36},
        'mute_status': {'value': false},
        'contrast_status': {'value': 77},
        'brightness_status': {'value': 53},
      }),
      {
        'daya': 'off',
        'input': 'ANDROID',
        'volume': 36,
        'bisu': false,
        'kontras': 77,
        'kecerahan': 53,
      },
    );
    expect(
      RoomService.readingsToState({
        'mute_status': {'value': true},
      }),
      {'bisu': true},
    );
    for (final (value, daya) in [
      ('POWER ON', 'on'),
      ('ON', 'on'),
      ('STANDBY', 'off'),
      ('POWER OFF', 'off'),
      ('HIBERNATE', 'hibernate'),
    ]) {
      expect(
        RoomService.readingsToState({
          'power_status': {'value': value},
        }),
        {'daya': daya},
        reason: value,
      );
    }
  });

  test('gagal karena timeout → MINIPC_TIMEOUT (mungkin tetap dijalankan)',
      () async {
    final result = await send(ifp, 'input_android', (request) async {
      if (request.method == 'POST') {
        return jsonResponse({'command_id': 'cmd-5', 'status': 'pending'});
      }
      return jsonResponse({
        'status': 'failed',
        'response': {'error': 'timeout'},
      });
    });
    expect(result.success, isFalse);
    expect(result.code, 'MINIPC_TIMEOUT');
    expect(result.message, contains('mungkin tetap dijalankan'));
  });
}
