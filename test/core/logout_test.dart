import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_meeting_controller/services/room_service.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

void main() {
  test('Keluar menghapus alamat server, token, dan IP mini PC', () async {
    FlutterSecureStorage.setMockInitialValues({
      'base_url': 'http://1.2.3.114:8090',
      'token': 'abc',
      'minipc_url': 'http://1.2.3.114:8000/api/v1',
      'language_code': 'en',
    });

    await RoomService.logout();

    expect(await StorageService.getBaseUrl(), isNull);
    expect(await StorageService.getToken(), isNull);
    expect(await StorageService.getMiniPcUrl(), isNull);
    // Pilihan bahasa bukan data setup, tetap disimpan.
    expect(await StorageService.getLanguage(), 'en');
  });
}
