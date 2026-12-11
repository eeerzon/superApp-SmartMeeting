import 'package:flutter_test/flutter_test.dart';
import 'package:smart_meeting_controller/services/room_service.dart';

/// Isian alamat mini PC di halaman setup ↔ base URL server perintah.
void main() {
  group('miniPcUrlFrom', () {
    test('IP saja → port bawaan 8000', () {
      expect(
        RoomService.miniPcUrlFrom('192.168.1.10'),
        'http://192.168.1.10:8000/api/v1',
      );
    });

    test('IP + port', () {
      expect(
        RoomService.miniPcUrlFrom('192.168.1.10:9000'),
        'http://192.168.1.10:9000/api/v1',
      );
    });

    test('hostname diterima', () {
      expect(
        RoomService.miniPcUrlFrom('minipc-gateway.local'),
        'http://minipc-gateway.local:8000/api/v1',
      );
    });

    test('spasi, http(s):// dan path dibuang', () {
      expect(
        RoomService.miniPcUrlFrom('  http://192.168.1.10:8000/api/v1/  '),
        'http://192.168.1.10:8000/api/v1',
      );
      expect(
        RoomService.miniPcUrlFrom('HTTPS://100.101.149.51'),
        'http://100.101.149.51:8000/api/v1',
      );
    });

    test('format salah → null', () {
      for (final input in [
        '',
        '   ',
        '192.168.1.10:',
        '192.168.1.10:123456',
        '192.168.1.10:abc',
        'mini pc',
        ':8000',
      ]) {
        expect(RoomService.miniPcUrlFrom(input), isNull, reason: input);
      }
    });
  });

  group('miniPcInputFrom', () {
    test('port bawaan disembunyikan', () {
      expect(
        RoomService.miniPcInputFrom('http://192.168.1.10:8000/api/v1'),
        '192.168.1.10',
      );
    });

    test('port lain tetap ditampilkan', () {
      expect(
        RoomService.miniPcInputFrom('http://192.168.1.10:9000/api/v1'),
        '192.168.1.10:9000',
      );
    });

    test('bolak-balik menghasilkan URL yang sama', () {
      for (final input in ['192.168.1.10', '10.0.0.5:9000', 'minipc.local']) {
        final url = RoomService.miniPcUrlFrom(input)!;
        expect(
          RoomService.miniPcUrlFrom(RoomService.miniPcInputFrom(url)),
          url,
        );
      }
    });
  });
}
