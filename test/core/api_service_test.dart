import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_meeting_controller/services/api_services.dart';
import 'package:smart_meeting_controller/services/room_service.dart';

/// Pesan galat dari [ApiService] untuk balasan server yang tidak berformat API.
void main() {
  const server = 'http://192.168.1.20:8090';

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'base_url': server});
  });

  group('alamat server dari storage', () {
    test('request tanpa host → ke alamat server yang disimpan', () async {
      Uri? url;
      final client = MockClient((request) async {
        url = request.url;
        return http.Response('{"success":true,"data":{}}', 200);
      });
      await http.runWithClient(
        () => ApiService.get('/api/v1/remote/room'),
        () => client,
      );
      expect(url.toString(), '$server/api/v1/remote/room');
    });

    test('alamat server belum diisi → gagal tanpa request', () async {
      FlutterSecureStorage.setMockInitialValues({});
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      });
      final r = await http.runWithClient(
        () => ApiService.post('/api/v1/monitor/pair'),
        () => client,
      );
      expect(r?['code'], 'BASE_URL_BELUM_DIATUR');
      expect(called, isFalse);
    });
  });

  group('serverUrlFrom', () {
    test('format yang diterima', () {
      for (final (input, url) in [
        ('192.168.1.10:8090', 'http://192.168.1.10:8090'),
        ('  1.2.3.114:8090/ ', 'http://1.2.3.114:8090'),
        ('http://1.2.3.114:8090/', 'http://1.2.3.114:8090'),
        ('http://1.2.3.114:8090/api/v1', 'http://1.2.3.114:8090'),
        ('https://smartmeeting.onesia.id', 'https://smartmeeting.onesia.id'),
        ('smartmeeting.onesia.id', 'http://smartmeeting.onesia.id'),
        ('https://onesia.id/smartmeeting/', 'https://onesia.id/smartmeeting'),
      ]) {
        expect(RoomService.serverUrlFrom(input), url, reason: input);
      }
    });

    test('format salah → null', () {
      for (final input in [
        '',
        '   ',
        'ftp://1.2.3.114',
        'http://',
        'server smart',
        'http://1.2.3.114:8090?x=1',
        'http://a_b.com',
      ]) {
        expect(RoomService.serverUrlFrom(input), isNull, reason: input);
      }
    });
  });

  group('checkServer', () {
    Future<ApiResult> check(http.Response Function() reply) {
      final client = MockClient((_) async => reply());
      return http.runWithClient(
        () => RoomService.checkServer(server),
        () => client,
      );
    }

    test('422 dari endpoint pairing → server Smart Meeting', () async {
      final r = await check(
        () => http.Response(
          '{"message":"The pairing code field is required."}',
          422,
        ),
      );
      expect(r.success, isTrue);
    });

    test('404 / HTML → bukan server Smart Meeting', () async {
      expect(
        (await check(() => http.Response('{"message":"not found"}', 404)))
            .success,
        isFalse,
      );
      expect(
        (await check(() => http.Response('<html></html>', 200))).success,
        isFalse,
      );
    });

    test('tidak terjangkau → pesan server tidak bisa dihubungi', () async {
      final client = MockClient((_) => throw Exception('no route'));
      final r = await http.runWithClient(
        () => RoomService.checkServer(server),
        () => client,
      );
      expect(r.success, isFalse);
      expect(r.message, contains('tidak bisa dihubungi'));
    });
  });

  Future<Map<String, dynamic>?> post(int status, String body) {
    final client = MockClient(
      (_) async => http.Response(
        body,
        status,
        headers: {'content-type': 'application/json'},
      ),
    );
    return http.runWithClient(() => ApiService.post('/x'), () => client);
  }

  test('500 bawaan Laravel → pesan umum + kode HTTP', () async {
    final r = await post(500, '{"message":"Server Error"}');
    expect(r?['message'], contains('HTTP 500'));
    expect(r?['message'], isNot(contains('Server Error')));
    expect(r?['code'], 'SERVER_ERROR');
    expect(r?['http_status'], 500);
  });

  test('balasan bukan JSON → pesan umum + kode HTTP', () async {
    final r = await post(502, '<html>Bad Gateway</html>');
    expect(r?['message'], contains('HTTP 502'));
    expect(r?['code'], 'INVALID_RESPONSE');
  });

  test('5xx berformat API tetap memakai pesan server', () async {
    final r = await post(
      503,
      '{"success":false,"message":"Mini PC ruangan tidak terhubung.",'
      '"code":"MINIPC_TIDAK_TERHUBUNG"}',
    );
    expect(r?['message'], 'Mini PC ruangan tidak terhubung.');
    expect(r?['code'], 'MINIPC_TIDAK_TERHUBUNG');
  });

  test('5xx server perintah ({error: {...}}) tidak diubah', () async {
    final r = await post(503, '{"error":{"code":"x","message":"y"}}');
    expect(r?['error'], {'code': 'x', 'message': 'y'});
  });

  test('4xx tidak diubah', () async {
    final r = await post(
      401,
      '{"success":false,"message":"Kode setup tidak valid."}',
    );
    expect(r?['message'], 'Kode setup tidak valid.');
  });

  test('pairing kena 500 → pesan di form kode setup menyebut HTTP 500',
      () async {
    final client = MockClient(
      (_) async => http.Response('{"message":"Server Error"}', 500),
    );
    final result = await http.runWithClient(
      () => RoomService.pair('XM6F-AQGM'),
      () => client,
    );
    expect(result.success, isFalse);
    expect(
      result.message,
      'Terjadi kesalahan pada server (HTTP 500). Hubungi admin.',
    );
  });
}
