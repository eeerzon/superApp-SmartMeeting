// ignore_for_file: unnecessary_string_interpolations

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_meeting_controller/helper/command_dialogs.dart';
import 'package:smart_meeting_controller/helper/device_utils.dart';
import 'package:smart_meeting_controller/helper/global_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/device_card_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/quick_scene_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/sidebar_widget.dart';
import 'package:smart_meeting_controller/pages/dashboard/top_bar_widget.dart';
import 'package:smart_meeting_controller/pages/devices_page.dart';
import 'package:smart_meeting_controller/pages/server_setup.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';
import 'package:smart_meeting_controller/services/room_service.dart';
import 'package:smart_meeting_controller/services/storage_services.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  static const _navCollapsedKey = 'navCollapsed';

  /// Sidebar ditutup = tinggal strip tipis + tab chevron. Disimpan antar sesi.
  bool _navCollapsed = false;
  String _menu = 'Dashboard';
  String _previousMenu = 'Dashboard';

  /// Perangkat yang dibuka di halaman Perangkat (null = yang pertama).
  String? _devicesDeviceId;

  // Data dari GET /api/v1/remote/room
  Map<String, dynamic>? _room;
  bool _kendaliTersedia = true;
  String? _kendaliPesan;
  List<Map<String, dynamic>> _devices = [];
  bool _loadingRoom = true;
  String? _roomError;

  /// ID perangkat / scene yang sedang menunggu balasan perintah,
  /// beserta label perintahnya untuk ditampilkan (mis. "Nyalakan").
  final Map<String, String> _pending = {};

  /// Scene yang terakhir diterapkan; hilang kalau perangkat diubah manual.
  String? _activeScene;

  /// Scene yang sedang dijalankan beserta progresnya ("Menerapkan 2/4…").
  SceneRun? _sceneRun;

  // Data dari GET /api/v1/remote/devices/state, per id_perangkat.
  // Kosong = status belum/tidak diketahui (mis. mini PC tidak terhubung).
  Map<String, Map<String, dynamic>> _states = {};

  /// `diperbarui_pada` dari respons status terakhir.
  DateTime? _statesUpdatedAt;

  /// True selama status pertama kali dimuat (sebelum ada data sama sekali).
  bool _loadingStates = false;

  // Data dari GET /api/v1/monitor/room-status (jadwal & status ruangan).
  Map<String, dynamic>? _roomStatus;
  Timer? _roomStatusPolling;

  /// Selisih jam server - jam perangkat, & zona waktu server (mis. +07:00).
  /// Jam di top bar mengikuti jam server, bukan jam perangkat.
  Duration _serverOffset = Duration.zero;
  Duration? _serverTimeZone;
  Timer? _clockTimer;
  String _clockText = '';
  Timer? _statePolling;
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadNavCollapsed();
    _loadRoom();
    _updateClock();
    _clockTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _updateClock(),
    );
    // Jadwal ruangan tiap 60 detik (saran API: 30–60 dtk).
    _roomStatusPolling = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_appActive) _loadRoomStatus();
    });
    // Polling status tiap 20 detik selama dashboard terbuka (saran API: 15–30 dtk).
    _statePolling = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_appActive && _menu == 'Dashboard' && _pending.isEmpty) {
        _loadStates();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statePolling?.cancel();
    _roomStatusPolling?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }

  /// Jangan polling saat aplikasi di latar belakang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) {
      _loadStates();
      _loadRoomStatus();
    }
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: error ? const Color(0xFFD6322C) : null,
          behavior: SnackBarBehavior.floating,
          width: 420,
          duration: Duration(milliseconds: error ? 4000 : 2400),
        ),
      );
  }

  // ---------------- DATA RUANGAN ----------------

  Future<void> _loadRoom() async {
    _loadRoomStatus();
    setState(() {
      _loadingRoom = true;
      _roomError = null;
    });

    final result = await RoomService.fetchRoom();
    if (!mounted) return;

    setState(() {
      _loadingRoom = false;
      if (!result.success) {
        _roomError = result.message;
        return;
      }
      final data = result.data!;
      final kendali = data['kendali'] as Map<String, dynamic>? ?? {};
      _room = data['room'] as Map<String, dynamic>?;
      _kendaliTersedia = kendali['tersedia'] != false;
      _kendaliPesan = kendali['pesan']?.toString();
      _devices = (data['devices'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
    });
    if (_roomError == null) _loadStates();
  }

  Future<void> _loadRoomStatus() async {
    final result = await RoomService.fetchRoomStatus();
    if (!mounted || !result.success) return;
    final data = result.data!;
    final serverTime = data['server_time']?.toString();
    setState(() {
      _roomStatus = data;
      final parsed = DateTime.tryParse(serverTime ?? '');
      if (parsed != null) {
        _serverOffset = parsed.difference(DateTime.now());
        _serverTimeZone = _parseTimeZone(serverTime!);
      }
    });
    _updateClock();
  }

  /// Ambil zona waktu dari string ISO 8601, mis. "...T15:17:00+07:00" → +7 jam.
  Duration? _parseTimeZone(String iso) {
    final m = RegExp(r'([+-])(\d{2}):?(\d{2})$').firstMatch(iso);
    if (m == null) return null;
    final d = Duration(
      hours: int.parse(m.group(2)!),
      minutes: int.parse(m.group(3)!),
    );
    return m.group(1) == '-' ? -d : d;
  }

  /// Label zona waktu Indonesia untuk jam dari API.
  String get _zoneLabel => switch (_serverTimeZone?.inHours) {
        7 => ' WIB',
        8 => ' WITA',
        9 => ' WIT',
        _ => '',
      };

  void _updateClock() {
    final now = DateTime.now().add(_serverOffset);
    // Tampilkan dalam zona waktu server kalau diketahui, kalau belum pakai jam perangkat.
    final shown =
        _serverTimeZone == null ? now : now.toUtc().add(_serverTimeZone!);
    final text = '${shown.hour.toString().padLeft(2, '0')}:'
        '${shown.minute.toString().padLeft(2, '0')}';
    if (text != _clockText && mounted) setState(() => _clockText = text);
  }

  Future<void> _loadStates() async {
    if (_devices.isEmpty) return;
    if (_states.isEmpty) setState(() => _loadingStates = true);
    final result = await RoomService.fetchDeviceStates();
    if (!mounted) return;
    setState(() => _loadingStates = false);
    if (!result.success) {
      // Mis. MINIPC_TIDAK_TERHUBUNG: perangkat tetap tampil, status "tidak diketahui".
      setState(() {
        _states = {};
        _statesUpdatedAt = null;
      });
      return;
    }
    final list = (result.data?['devices'] as List? ?? [])
        .whereType<Map<String, dynamic>>();
    setState(() {
      _states = {for (final s in list) s['id_perangkat'] as String: s};
      _statesUpdatedAt =
          DateTime.tryParse('${result.data?['diperbarui_pada']}')?.toLocal();
      // Respons status juga membawa daftar `perintah` terbaru.
      for (final d in _devices) {
        final perintah = _states[d['id_perangkat']]?['perintah'];
        if (perintah is List) d['perintah'] = perintah;
      }
    });
  }

  // ---------------- KIRIM PERINTAH ----------------

  /// Tombol perintah dari `perintah[]`: konfirmasi (kalau diminta),
  /// minta nilai parameter (kalau ada), kirim, lalu tunggu hasilnya.
  Future<void> _runCommand(
    Map<String, dynamic> device,
    Map<String, dynamic> perintah,
  ) async {
    final id = device['id_perangkat'] as String;
    final kode = perintah['kode'] as String;
    final label = perintah['label']?.toString() ?? kode;
    if (_pending.containsKey(id)) return;

    if (perintah['konfirmasi'] == true) {
      final ok = await showConfirmDialog(
        context,
        title: '$label ${device['nama']}?',
        message: controlBahasa(
          'konfirmasi_perintah',
          'Perintah akan langsung dikirim ke perangkat.',
        ),
        confirmLabel: label,
      );
      if (!ok || !mounted) return;
    }

    Map<String, dynamic>? parameter;
    final paramSpec = perintah['parameter'];
    if (paramSpec is Map<String, dynamic> && paramSpec.isNotEmpty) {
      parameter = await showParameterDialog(
        context,
        label,
        paramSpec,
        state: _states[id],
      );
      if (parameter == null || !mounted) return;
    }

    // Loading saat menunggu balasan perangkat dimatikan dulu: perintah langsung
    // dikirim, tombol tidak dikunci, user cukup melihat/mendengar perangkat.
    // setState(() => _pending[id] = label);
    final result =
        await RoomService.sendCommand(device, kode, parameter: parameter);
    if (!mounted) return;
    // setState(() => _pending.remove(id));

    if (result.success) {
      _toast(
        result.message ??
            controlBahasa(
              'perintah_berhasil',
              '{nama}: {label} berhasil',
              {'nama': device['nama'], 'label': label},
            ),
      );
      // Status setelah perintah (kalau dikirim mini PC), lalu muat ulang sekali.
      // Perangkat diubah manual → scene tidak lagi "Sedang aktif".
      final newState = result.data?['state'];
      setState(() {
        if (newState is Map<String, dynamic>) {
          _states[id] = {...?_states[id], ...newState};
        }
        _activeScene = null;
      });
      _loadStates();
      return;
    }

    switch (result.code) {
      case 'PERANGKAT_TIDAK_DITEMUKAN':
        _toast(result.message!, error: true);
        _loadRoom();
      case 'MINIPC_TIMEOUT' || 'TIMEOUT':
        // Perintah mungkin tetap dijalankan, jangan langsung kirim ulang.
        _toast(
          '${result.message} '
          '${controlBahasa('cek_status_dulu', 'Cek status perangkat sebelum mencoba lagi.')}',
          error: true,
        );
        _loadStates();
      default:
        _toast(result.message!, error: true);
    }
  }

  // ---------------- QUICK SCENE ----------------

  /// Perintah yang tidak perlu dikirim karena status perangkat sudah sesuai.
  bool _alreadyApplied(String kode, Map<String, dynamic>? state) {
    if (state == null || state['online'] != true) return false;
    if (kode.startsWith('input_') && state['input'] != null) {
      return inputKey(kode) == inputKey('${state['input']}');
    }
    return switch (kode) {
      'power_on' => state['daya'] == 'on',
      'power_off' => state['daya'] == 'off',
      'unmute' => state['bisu'] == false,
      'mute' => state['bisu'] == true,
      _ => false,
    };
  }

  /// Jalankan scene: kirim perintah satu per satu ke perangkat yang punya
  /// perintahnya, seperti di prototype.
  Future<void> _runScene(QuickScene scene) async {
    if (_sceneRun != null || _pending.isNotEmpty) return;
    final title = sceneTitle(scene);

    if (scene.key == 'end') {
      final ok = await showConfirmDialog(
        context,
        title: controlBahasa('akhiri_meeting_judul', 'Akhiri meeting?'),
        message: controlBahasa(
          'akhiri_meeting_desc',
          'Semua perangkat akan dimatikan. Pastikan tidak ada peserta '
              'yang masih menggunakan ruangan.',
        ),
        confirmLabel: controlBahasa('matikan_semua', 'Matikan semua'),
      );
      if (!ok || !mounted) return;
    }

    // Susun langkah: perangkat yang bisa dikontrol & tidak offline, perintah
    // yang tersedia di `perintah` perangkat itu, dan yang belum sesuai status.
    final plan = <(Map<String, dynamic>, Map<String, dynamic>)>[];
    var matched = 0;
    for (final d in _devices) {
      if (d['bisa_dikontrol'] != true) continue;
      final state = _states[d['id_perangkat']];
      if (state != null &&
          (state['dipantau'] == false || state['online'] != true)) {
        continue;
      }
      var hasStep = false;
      for (final kode in scene.steps) {
        final p = findPerintah(d, kode);
        if (p == null) continue;
        hasStep = true;
        if (!_alreadyApplied(kode, state)) plan.add((d, p));
      }
      if (hasStep) matched++;
    }

    if (plan.isEmpty) {
      if (matched > 0) {
        setState(() => _activeScene = scene.key == 'end' ? null : scene.key);
        _toast(
          controlBahasa(
            'scene_sudah_sesuai',
            'Perangkat sudah sesuai scene "{scene}"',
            {'scene': title},
          ),
        );
      } else {
        _toast(
          controlBahasa(
            'scene_tidak_ada_perangkat',
            'Tidak ada perangkat online yang bisa diatur untuk scene ini.',
          ),
          error: true,
        );
      }
      return;
    }

    setState(() => _sceneRun = (key: scene.key, done: 0, total: plan.length));
    final failures = <String>[];
    final failedDevices = <String>{};
    var roomChanged = false; // ada PERANGKAT_TIDAK_DITEMUKAN → muat ulang room
    var timedOut = false; // perintah mungkin tetap dijalankan

    for (final (d, p) in plan) {
      final id = d['id_perangkat'] as String;
      // Kalau perintah sebelumnya ke perangkat ini gagal (mis. gagal menyala),
      // langkah berikutnya untuk perangkat itu dilewati.
      if (!failedDevices.contains(id)) {
        setState(() => _pending[id] = '${p['label']}');
        final result = await RoomService.sendCommand(d, '${p['kode']}');
        if (!mounted) return;
        setState(() {
          _pending.remove(id);
          final newState = result.data?['state'];
          if (result.success && newState is Map<String, dynamic>) {
            _states[id] = {...?_states[id], ...newState};
          }
        });
        if (!result.success) {
          failedDevices.add(id);
          failures.add(
            result.message ??
                controlBahasa(
                  'perintah_gagal',
                  'Perintah {label} gagal',
                  {'label': p['label']},
                ),
          );
          switch (result.code) {
            case 'PERANGKAT_TIDAK_DITEMUKAN':
              roomChanged = true;
            case 'MINIPC_TIMEOUT' || 'TIMEOUT':
              timedOut = true;
          }
        }
      }
      setState(() {
        final run = _sceneRun!;
        _sceneRun = (key: run.key, done: run.done + 1, total: run.total);
      });
    }

    final deviceCount = plan.map((e) => e.$1['id_perangkat']).toSet().length;
    setState(() {
      _sceneRun = null;
      if (failures.isEmpty) {
        _activeScene = scene.key == 'end' ? null : scene.key;
      }
    });
    failures.isEmpty
        ? _toast(
            controlBahasa(
              'scene_diterapkan',
              'Scene "{scene}" diterapkan ke {jumlah} perangkat',
              {'scene': title, 'jumlah': deviceCount},
            ),
          )
        : _toast(
            '${controlBahasa('scene_gagal', 'Scene "{scene}": {jumlah} perintah gagal.', {
                  'scene': title,
                  'jumlah': failures.length,
                })} '
            '${failures.first}'
            '${timedOut ? ' ${controlBahasa('cek_status_dulu', 'Cek status perangkat sebelum mencoba lagi.')}' : ''}',
            error: true,
          );
    // _loadRoom ikut memuat ulang status perangkat.
    roomChanged ? _loadRoom() : _loadStates();
  }

  // ---------------- NAVIGASI ----------------

  Future<void> _loadNavCollapsed() async {
    final prefs = await SharedPreferences.getInstance();
    final collapsed = prefs.getBool(_navCollapsedKey) ?? false;
    if (mounted && collapsed != _navCollapsed) {
      setState(() => _navCollapsed = collapsed);
    }
  }

  Future<void> _toggleSidebar() async {
    setState(() => _navCollapsed = !_navCollapsed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_navCollapsedKey, _navCollapsed);
  }

  void _goTo(String menu) {
    if (menu == _menu) return;
    setState(() {
      _previousMenu = _menu;
      _menu = menu;
    });
  }

  void _goBack() => _goTo(_previousMenu == _menu ? 'Dashboard' : _previousMenu);

  void _openDevices(String? deviceId) {
    setState(() {
      _devicesDeviceId = deviceId;
      _goTo('Perangkat');
    });
  }

  /// Keluar dari ruangan: hapus alamat server, token & alamat mini PC,
  /// kembali ke langkah pertama setup (alamat server).
  Future<void> _logout() async {
    final ok = await showConfirmDialog(
      context,
      title: controlBahasa('keluar_judul', 'Keluar dari ruangan?'),
      message: controlBahasa(
        'keluar_desc',
        'Perangkat di ruangan tetap berjalan. Anda perlu memasukkan alamat '
            'server, kode setup, dan alamat IP mini PC lagi untuk '
            'mengendalikannya.',
      ),
      confirmLabel: controlBahasa('keluar', 'Keluar'),
    );
    if (!ok) return;

    await RoomService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ServerSetupPage()),
      (_) => false,
    );
  }

  /// Pilih bahasa aplikasi; disimpan dan langsung dipakai di semua halaman.
  Future<void> _pickLanguage() async {
    final code = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(controlBahasa('pilih_bahasa', 'Pilih Bahasa')),
        children: [
          for (final lang in LangService.languages)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, lang.code),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child:
                        Text(lang.name, style: const TextStyle(fontSize: 15)),
                  ),
                  if (lang.code == LangService.langCode.value)
                    const Icon(Icons.check_rounded, color: Color(0xFFD6322C)),
                ],
              ),
            ),
        ],
      ),
    );
    if (code == null || code == LangService.langCode.value) return;

    await StorageService.setLanguage(code);
    await LangService.load(code);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Tombol back Android: kalau sedang di halaman Perangkat, kembali ke
    // Dashboard dulu. Di Dashboard, back berjalan normal (keluar aplikasi).
    return PopScope(
      canPop: _menu == 'Dashboard',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo('Dashboard');
      },
      child: _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: SafeArea(
        child: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SidebarSection(
                  collapsed: _navCollapsed,
                  menu: _menu,
                  onSelect: _goTo,
                  onLogout: _logout,
                  // onLanguage: _pickLanguage,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TopBarSection(
                        roomName: _room?['nama_ruangan']?.toString(),
                        roomStatus: _roomStatus,
                        zoneLabel: _zoneLabel,
                        kendaliTersedia: _kendaliTersedia,
                        clockText: _clockText,
                      ),
                      Expanded(
                        child: _menu == 'Perangkat'
                            ? DevicesPage(
                                initialDeviceId: _devicesDeviceId,
                                onBack: _goBack,
                              )
                            : _buildDashboardContent(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SidebarToggle(
              collapsed: _navCollapsed,
              onTap: _toggleSidebar,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardContent() {
    final room = _room;
    final info = [
      if (room?['gedung'] != null) room!['gedung'],
      if (room?['lantai'] != null) room!['lantai'],
      if (room?['kapasitas'] != null)
        controlBahasa(
          'kapasitas',
          'Kapasitas {jumlah} orang',
          {'jumlah': room!['kapasitas']},
        ),
      if (!_loadingRoom && _roomError == null)
        controlBahasa(
          'jumlah_perangkat',
          '{jumlah} perangkat',
          {'jumlah': _devices.length},
        ),
    ].join(' · ');

    return RefreshIndicator(
      color: const Color(0xFFD6322C),
      onRefresh: _loadRoom,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              room?['nama_ruangan']?.toString() ??
                  controlBahasa('memuat_ruangan', 'Memuat ruangan…'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              info,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 24),
            QuickSceneSection(
              activeScene: _activeScene,
              sceneRun: _sceneRun,
              onRun: _runScene,
            ),
            const SizedBox(height: 28),
            _buildPerangkatSection(),
          ],
        ),
      ),
    );
  }

  // ---------------- PERANGKAT RUANGAN ----------------

  Widget _buildPerangkatSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              controlBahasa('perangkat_ruangan', 'Perangkat Ruangan'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: controlBahasa('muat_ulang', 'Muat ulang'),
              onPressed: _loadingRoom ? null : _loadRoom,
              icon: const Icon(Icons.refresh_rounded, size: 20),
            ),
            if (_statesUpdatedAt != null)
              Text(
                controlBahasa(
                  'status_diperbarui',
                  'Status diperbarui {jam}',
                  {'jam': hourMinute(_statesUpdatedAt!)},
                ),
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _openDevices(null),
              icon: const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: Color(0xFFD6322C),
              ),
              label: Text(
                controlBahasa('kelola_perangkat', 'Kelola perangkat'),
                style: const TextStyle(
                  color: Color(0xFFD6322C),
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: TextButton.styleFrom(iconAlignment: IconAlignment.end),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!_kendaliTersedia) ...[
          KendaliBanner(pesan: _kendaliPesan),
          const SizedBox(height: 12),
        ],
        _buildDeviceGrid(),
      ],
    );
  }

  Widget _buildDeviceGrid() {
    if (_loadingRoom && _devices.isEmpty) {
      return SectionMessage(
        icon: const SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Color(0xFFD6322C),
          ),
        ),
        text: controlBahasa('memuat_perangkat', 'Memuat perangkat ruangan…'),
      );
    }

    if (_roomError != null) {
      return SectionMessage(
        icon: const Icon(
          Icons.cloud_off_rounded,
          size: 30,
          color: Color(0xFFD6322C),
        ),
        text: _roomError!,
        action: OutlinedButton.icon(
          onPressed: _loadRoom,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(controlBahasa('coba_lagi', 'Coba lagi')),
        ),
      );
    }

    if (_devices.isEmpty) {
      return SectionMessage(
        icon: Icon(
          Icons.devices_other_outlined,
          size: 30,
          color: Colors.grey.shade400,
        ),
        text: controlBahasa(
          'belum_ada_perangkat',
          'Belum ada perangkat aktif di ruangan ini',
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1000
            ? 3
            : constraints.maxWidth > 650
                ? 2
                : 1;
        const spacing = 14.0;
        // Tinggi semua card = tinggi card yang paling tinggi.
        return EqualHeightGrid(
          columns: crossAxisCount,
          spacing: spacing,
          children: [
            for (final device in _devices)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Klik area kosong card -> buka tab perangkat yang sesuai.
                onTap: () => _openDevices(device['id_perangkat'] as String),
                child: _deviceCard(device),
              ),
          ],
        );
      },
    );
  }

  /// Card IFP (switch daya + sumber input) atau card perangkat lain.
  Widget _deviceCard(Map<String, dynamic> device) {
    final id = device['id_perangkat'] as String;
    void onCommand(Map<String, dynamic> p) => _runCommand(device, p);

    if (device['jenis_kontrol'] == 'ifp') {
      return IfpCard(
        device: device,
        state: _states[id],
        loadingStates: _loadingStates,
        pendingLabel: _pending[id],
        onCommand: onCommand,
      );
    }
    return DeviceCard(
      device: device,
      state: _states[id],
      loadingStates: _loadingStates,
      pendingLabel: _pending[id],
      kendaliTersedia: _kendaliTersedia,
      onCommand: onCommand,
    );
  }
}
