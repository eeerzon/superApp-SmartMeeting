import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => LangService.bahasa = {});

  group('controlBahasa', () {
    test('pakai teks dari bahasa aktif', () {
      LangService.bahasa = {'keluar': 'Log out'};
      expect(controlBahasa('keluar', 'Keluar'), 'Log out');
    });

    test('key belum ada → fallback', () {
      LangService.bahasa = {};
      expect(controlBahasa('keluar', 'Keluar'), 'Keluar');
    });

    test('{placeholder} diganti nilai args', () {
      LangService.bahasa = {'menerapkan': 'Applying {done}/{total}…'};
      expect(
        controlBahasa('menerapkan', 'Menerapkan {done}/{total}…', {
          'done': 2,
          'total': 5,
        }),
        'Applying 2/5…',
      );
    });

    test('placeholder di fallback juga diganti', () {
      expect(
        controlBahasa('status_nama', 'Status {nama}', {'nama': 'IFP'}),
        'Status IFP',
      );
    });

    test('placeholder tanpa args dibiarkan apa adanya', () {
      expect(controlBahasa('x', 'Halo {nama}'), 'Halo {nama}');
    });
  });

  group('LangService.load', () {
    test('memuat bahasa Inggris dari assets', () async {
      await LangService.load('en');
      expect(LangService.langCode.value, 'en');
      expect(controlBahasa('keluar', 'Keluar'), 'Log out');
    });

    test('bahasa tidak dikenal → kembali ke Indonesia', () async {
      await LangService.load('xx');
      expect(LangService.langCode.value, 'id');
      expect(controlBahasa('keluar', 'x'), 'Keluar');
    });
  });

  test('id.json dan en.json punya key yang sama', () {
    Set<String> keys(String code) {
      final file = File('assets/lang/$code.json').readAsStringSync();
      return (jsonDecode(file)['bahasa'] as Map).keys.cast<String>().toSet();
    }

    final id = keys('id');
    final en = keys('en');
    expect(id.difference(en), isEmpty, reason: 'ada di id, tidak di en');
    expect(en.difference(id), isEmpty, reason: 'ada di en, tidak di id');
  });
}
