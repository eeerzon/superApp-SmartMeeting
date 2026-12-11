import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_meeting_controller/helper/global_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/device_card_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/quick_scene_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/sidebar_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/top_bar_widget.dart';
import 'package:smart_meeting_controller/pages/devices_page/control_widget.dart';
import 'package:smart_meeting_controller/pages/devices_page/tabs_widget.dart';

/// Widget pecahan dashboard & halaman Perangkat ter-render tanpa galat layout.
void main() {
  final ifp = <String, dynamic>{
    'id_perangkat': 'ifp-1',
    'nama': 'IFP',
    'kategori': 'Display',
    'jenis_kontrol': 'ifp',
    'bisa_dikontrol': true,
    'sn': 'ifp-1',
    'ip': '192.168.1.50',
    'kondisi': 'baik',
    'perintah': [
      {'kode': 'power_on', 'label': 'Nyalakan'},
      {'kode': 'power_off', 'label': 'Matikan', 'konfirmasi': true},
      {'kode': 'input_hdmi1', 'label': 'HDMI 1', 'grup': 'Sumber input'},
      {'kode': 'input_android', 'label': 'Android', 'grup': 'Sumber input'},
      {'kode': 'mute', 'label': 'Bisukan'},
      {
        'kode': 'volume_set',
        'label': 'Atur volume',
        'parameter': {
          'value': {'min': 0, 'max': 100, 'state': 'volume'},
        },
      },
      {'kode': 'contrast_up', 'label': 'Kontras +'},
      {'kode': 'contrast_down', 'label': 'Kontras -'},
      {
        'kode': 'contrast_set',
        'label': 'Atur kontras',
        'parameter': {
          'value': {'min': 0, 'max': 100, 'state': 'kontras'},
        },
      },
    ],
  };
  final pintu = <String, dynamic>{
    'id_perangkat': 'door-1',
    'nama': 'Pintu',
    'kategori': 'Keamanan',
    'jenis_kontrol': 'pintu',
    'bisa_dikontrol': true,
    'perintah': [
      {'kode': 'open_door', 'label': 'Buka pintu'},
    ],
  };
  final state = <String, dynamic>{
    'id_perangkat': 'ifp-1',
    'online': true,
    'daya': 'on',
    'input': 'HDMI1',
    'volume': 40,
    'bisu': false,
    'kontras': 50,
  };

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  testWidgets('dashboard: top bar, quick scene, kartu perangkat',
      (tester) async {
    final tapped = <String>[];
    await pump(
      tester,
      Column(
        children: [
          const TopBarSection(
            roomName: 'Ruang Rapat 1',
            roomStatus: {
              'status': 'in_use',
              'current_meeting': {'from_time': '09:00', 'to_time': '10:00'},
            },
            zoneLabel: ' WIB',
            kendaliTersedia: true,
            clockText: '09:30',
          ),
          QuickSceneSection(
            activeScene: 'meeting',
            sceneRun: null,
            onRun: (s) => tapped.add(s.key),
          ),
          EqualHeightGrid(
            columns: 2,
            spacing: 14,
            children: [
              IfpCard(
                device: ifp,
                state: state,
                loadingStates: false,
                pendingLabel: null,
                onCommand: (p) => tapped.add('${p['kode']}'),
              ),
              DeviceCard(
                device: pintu,
                state: null,
                loadingStates: false,
                pendingLabel: null,
                kendaliTersedia: true,
                onCommand: (p) => tapped.add('${p['kode']}'),
              ),
            ],
          ),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Ruang Rapat 1'), findsOneWidget);
    expect(find.text('09:00 - 10:00 WIB'), findsOneWidget);
    expect(find.text('Aktif · HDMI 1'), findsOneWidget);

    await tester.tap(find.text('Buka pintu'));
    await tester.tap(find.text('Android'));
    await tester.tap(find.text('Presentasi'));
    expect(tapped, ['open_door', 'input_android', 'present']);
  });

  testWidgets('sidebar: pindah menu & keluar', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: SidebarSection(
                  collapsed: false,
                  menu: 'Dashboard',
                  onSelect: events.add,
                  onLogout: () => events.add('logout'),
                ),
              ),
              SidebarToggle(
                collapsed: false,
                onTap: () => events.add('toggle'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Bahasa'), findsNothing);
    await tester.tap(find.text('Perangkat'));
    await tester.tap(find.text('Keluar'));
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    expect(events, ['Perangkat', 'logout', 'toggle']);
  });

  testWidgets('halaman Perangkat: tab, kontrol, slider', (tester) async {
    final tapped = <String>[];
    Map<String, dynamic>? sent;
    await pump(
      tester,
      Column(
        children: [
          CategoryTabsSection(
            tabs: const ['Display', 'Keamanan'],
            selected: 'Display',
            devices: [ifp, pintu],
            states: {'ifp-1': state},
            onSelect: tapped.add,
          ),
          UnitTabsSection(
            units: [ifp],
            selectedId: 'ifp-1',
            states: {'ifp-1': state},
            loadingStates: false,
            pending: const {},
            onSelect: tapped.add,
          ),
          ControlSection(
            device: ifp,
            state: state,
            pending: false,
            onCommand: (p) => tapped.add('${p['kode']}'),
            onParameter: (p, parameter) async {
              sent = parameter;
              return true;
            },
          ),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Display (1)'), findsOneWidget);
    expect(find.text('Status IFP'), findsOneWidget);
    expect(find.text('40/100', findRichText: true), findsOneWidget); // volume

    await tester.tap(find.text('Keamanan (1)'));
    await tester.tap(find.text('Hidup'));
    await tester.tap(find.byIcon(Icons.add_rounded));
    expect(tapped, ['Keamanan', 'power_on', 'contrast_up']);

    // Kontras sama dengan Suara: slider + pill; input aktif tidak bisa ditekan.
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.text('Kontras +'), findsNothing); // tombol bulat tanpa label
    expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
    await tester.tap(find.text('HDMI 1'));
    expect(tapped, ['Keamanan', 'power_on', 'contrast_up']);

    await tester.drag(find.byType(Slider).first, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(sent?['value'], isA<int>());
  });
}
