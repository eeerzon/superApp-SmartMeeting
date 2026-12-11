import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/helper/command_dialogs.dart';
import 'package:smart_meeting_controller/helper/device_utils.dart';
import 'package:smart_meeting_controller/pages/devices_page/component_widget.dart';
import 'package:smart_meeting_controller/pages/devices_page/control_widget.dart';
import 'package:smart_meeting_controller/pages/devices_page/tabs_widget.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';
import 'package:smart_meeting_controller/services/room_service.dart';

class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, this.initialDeviceId, this.onBack});

  /// Perangkat yang langsung dibuka (mis. dari klik card di dashboard).
  /// Null = perangkat pertama.
  final String? initialDeviceId;

  /// Kembali ke halaman sebelumnya. Tombol back disembunyikan kalau null.
  final VoidCallback? onBack;

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  // Data dari GET /api/v1/remote/room
  Map<String, dynamic>? _room;
  bool _kendaliTersedia = true;
  String? _kendaliPesan;
  List<Map<String, dynamic>> _devices = [];
  bool _loading = true;
  String? _error;

  // Data dari GET /api/v1/remote/devices/state, per id_perangkat.
  Map<String, Map<String, dynamic>> _states = {};
  DateTime? _statesUpdatedAt;
  bool _loadingStates = false;

  /// Pesan kalau status gagal dimuat (mis. mini PC tidak terhubung).
  String? _stateError;

  /// Tab = kategori perangkat (mis. "Display", "Keamanan").
  String? _tab;

  /// id_perangkat yang sedang dibuka di panel.
  String? _selectedId;

  /// id_perangkat yang sedang menunggu balasan perintah → label perintahnya.
  final Map<String, String> _pending = {};

  /// Alur hit API:
  /// 1. Halaman dibuka → GET /remote/room (daftar perangkat → tab), lalu
  ///    GET /remote/devices/state untuk detail tab yang terbuka.
  /// 2. Tab diklik → GET /remote/devices/state lagi (detail terbaru).
  /// 3. Tombol "Segarkan status" / tarik layar → muat ulang.
  @override
  void initState() {
    super.initState();
    _loadRoom();
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: error ? const Color(0xFFD6322C) : null,
          behavior: SnackBarBehavior.floating,
          width: 380,
          duration: Duration(milliseconds: error ? 3600 : 2400),
        ),
      );
  }

  // ---------------- LOAD DATA ----------------

  Future<void> _loadRoom() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final result = await RoomService.fetchRoom();
    if (!mounted) return;

    setState(() {
      _loading = false;
      if (!result.success) {
        _error = result.message;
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

      // Pilih perangkat awal: dari dashboard, yang sedang dibuka, atau yang pertama.
      final wanted = _selectedId ?? widget.initialDeviceId;
      final initial =
          _devices.where((d) => d['id_perangkat'] == wanted).firstOrNull ??
              _devices.firstOrNull;
      _selectedId = initial?['id_perangkat'] as String?;
      _tab = initial == null ? null : kategoriOf(initial);
    });

    // Detail status untuk tab yang terbuka.
    if (_error == null) _loadStates();
  }

  Future<void> _loadStates() async {
    if (_devices.isEmpty || _loadingStates) return;
    setState(() => _loadingStates = true);

    final result = await RoomService.fetchDeviceStates();
    if (!mounted) return;

    setState(() {
      _loadingStates = false;
      if (!result.success) {
        // Mis. MINIPC_TIDAK_TERHUBUNG (503): perangkat tetap tampil, status tidak diketahui.
        _states = {};
        _statesUpdatedAt = null;
        _stateError = result.message;
        return;
      }
      _stateError = null;
      final list = (result.data?['devices'] as List? ?? [])
          .whereType<Map<String, dynamic>>();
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

  // ---------------- HELPER DATA ----------------

  /// Daftar tab sesuai urutan perangkat dari API (sudah urut per kategori).
  List<String> get _tabs {
    final tabs = <String>[];
    for (final d in _devices) {
      final k = kategoriOf(d);
      if (!tabs.contains(k)) tabs.add(k);
    }
    return tabs;
  }

  List<Map<String, dynamic>> get _tabDevices =>
      _devices.where((d) => kategoriOf(d) == _tab).toList();

  Map<String, dynamic>? get _selected =>
      _devices.where((d) => d['id_perangkat'] == _selectedId).firstOrNull;

  /// Klik tab → tampilkan perangkat kategori itu & ambil detail statusnya.
  void _selectTab(String tab) {
    setState(() {
      _tab = tab;
      _selectedId = _tabDevices.firstOrNull?['id_perangkat'] as String?;
    });
    _loadStates();
  }

  // ---------------- KIRIM PERINTAH ----------------

  /// Tombol di panel selalu milik perangkat yang sedang dibuka.
  void _onCommandTap(Map<String, dynamic> perintah) {
    final device = _selected;
    if (device != null) _runCommand(device, perintah);
  }

  /// POST /remote/devices/{id}/commands: konfirmasi (kalau diminta), isian
  /// parameter (kalau ada & belum diisi), kirim, lalu tunggu hasilnya.
  /// [parameter] diisi langsung oleh slider, jadi dialog isian dilewati.
  Future<bool> _runCommand(
    Map<String, dynamic> device,
    Map<String, dynamic> perintah, {
    Map<String, dynamic>? parameter,
  }) async {
    final id = device['id_perangkat'] as String;
    final kode = perintah['kode'] as String;
    final label = perintah['label']?.toString() ?? kode;
    if (_pending.containsKey(id)) return false;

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
      if (!ok || !mounted) return false;
    }

    final paramSpec = perintah['parameter'];
    if (parameter == null &&
        paramSpec is Map<String, dynamic> &&
        paramSpec.isNotEmpty) {
      parameter = await showParameterDialog(
        context,
        label,
        paramSpec,
        state: _states[id],
      );
      if (parameter == null || !mounted) return false;
    }

    // Loading saat menunggu balasan perangkat dimatikan dulu: perintah langsung
    // dikirim, tombol tidak dikunci, user cukup melihat/mendengar perangkat.
    // setState(() => _pending[id] = label);
    final result =
        await RoomService.sendCommand(device, kode, parameter: parameter);
    if (!mounted) return false;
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
      final newState = result.data?['state'];
      if (newState is Map<String, dynamic>) {
        setState(() => _states[id] = {...?_states[id], ...newState});
      }
      _loadStates();
      return true;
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
    return false;
  }

  // ---------------- BUILD ----------------

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: const Color(0xFFD6322C),
      onRefresh: _loadRoom,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildContent(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        if (widget.onBack != null) ...[
          Tooltip(
            message: controlBahasa('kembali', 'Kembali'),
            child: CircleIconButton(
              Icons.arrow_back_rounded,
              onTap: widget.onBack!,
            ),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controlBahasa('manajemen_perangkat', 'Manajemen Perangkat'),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _room == null
                    ? controlBahasa(
                        'detail_perangkat',
                        'Detail setiap perangkat di ruangan ini',
                      )
                    : controlBahasa(
                        'detail_perangkat_di',
                        'Detail setiap perangkat di {ruangan}',
                        {'ruangan': _room!['nama_ruangan']},
                      ),
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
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
      ],
    );
  }

  Widget _buildContent() {
    if (_loading && _devices.isEmpty) {
      return EmptyPanel(
        icon: const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: Color(0xFFD6322C),
          ),
        ),
        text: controlBahasa('memuat_data_perangkat', 'Memuat data perangkat…'),
      );
    }

    if (_error != null) {
      return EmptyPanel(
        icon: const Icon(
          Icons.cloud_off_rounded,
          size: 32,
          color: Color(0xFFD6322C),
        ),
        text: _error!,
        action: GhostButton(
          Icons.refresh_rounded,
          controlBahasa('coba_lagi', 'Coba lagi'),
          _loadRoom,
        ),
      );
    }

    final device = _selected;
    if (_devices.isEmpty || device == null) {
      return EmptyPanel(
        icon: Icon(
          Icons.devices_other_outlined,
          size: 32,
          color: Colors.grey.shade400,
        ),
        text: controlBahasa(
          'belum_ada_perangkat',
          'Belum ada perangkat aktif di ruangan ini',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CategoryTabsSection(
          tabs: _tabs,
          selected: _tab,
          devices: _devices,
          states: _states,
          onSelect: _selectTab,
        ),
        const SizedBox(height: 16),
        if (!_kendaliTersedia) ...[
          AlertBox(
            icon: Icons.warning_amber_rounded,
            title: controlBahasa(
              'kendali_tidak_tersedia',
              'Kendali tidak tersedia',
            ),
            text: _kendaliPesan ??
                controlBahasa(
                  'minipc_tidak_bisa',
                  'Mini PC ruangan tidak bisa dihubungi.',
                ),
            warning: true,
          ),
          const SizedBox(height: 12),
        ],
        _buildPanel(device),
      ],
    );
  }

  // ---------------- PANEL DETAIL ----------------

  Widget _buildPanel(Map<String, dynamic> d) {
    final id = d['id_perangkat'] as String;
    final state = _states[id];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E8EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          UnitTabsSection(
            units: _tabDevices,
            selectedId: _selectedId,
            states: _states,
            loadingStates: _loadingStates,
            pending: _pending,
            onSelect: (id) => setState(() => _selectedId = id),
          ),
          const SizedBox(height: 20),
          _panelHeader(d),
          const SizedBox(height: 16),
          ..._stateAlerts(d, state),
          ControlSection(
            device: d,
            state: state,
            pending: _pending.containsKey(id),
            onCommand: _onCommandTap,
            onParameter: (p, parameter) =>
                _runCommand(d, p, parameter: parameter),
          ),
        ],
      ),
    );
  }

  Widget _panelHeader(Map<String, dynamic> d) {
    final id = d['id_perangkat'] as String;
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: d['bisa_dikontrol'] == true
                ? const Color(0xFFD6322C)
                : const Color(0xFFF2F3F5),
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: _pending.containsKey(id)
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Icon(
                  deviceIcon(d),
                  color: d['bisa_dikontrol'] == true
                      ? Colors.white
                      : Colors.grey.shade500,
                ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      '${d['nama']}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  StatusBadge(
                    state: _states[id],
                    loadingStates: _loadingStates,
                    pendingLabel: _pending[id],
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                kategoriOf(d),
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
        GhostButton(
          Icons.refresh_rounded,
          _loadingStates
              ? controlBahasa('memuat_status', 'Memuat status…')
              : controlBahasa('segarkan_status', 'Segarkan status'),
          _loadingStates ? null : _loadStates,
        ),
      ],
    );
  }

  /// Peringatan di atas panel sesuai status perangkat.
  List<Widget> _stateAlerts(
    Map<String, dynamic> d,
    Map<String, dynamic>? state,
  ) {
    Widget? alert;
    if (state == null && _stateError != null) {
      alert = AlertBox(
        icon: Icons.help_outline_rounded,
        title:
            controlBahasa('status_tidak_diketahui', 'Status tidak diketahui'),
        text: _stateError!,
        warning: true,
      );
    } else if (state != null && state['dipantau'] == false) {
      alert = AlertBox(
        icon: Icons.visibility_off_outlined,
        title: controlBahasa('tidak_dipantau', 'Tidak dipantau'),
        text: controlBahasa(
          'tidak_dipantau_desc',
          'Perangkat ini tidak dikenali mini PC, jadi statusnya '
              'tidak bisa dibaca.',
        ),
        warning: true,
      );
    } else if (state != null && state['online'] != true) {
      alert = AlertBox(
        icon: Icons.wifi_off_rounded,
        title: controlBahasa(
          'tidak_terhubung',
          '{nama} tidak terhubung',
          {'nama': d['nama']},
        ),
        text: controlBahasa(
          'periksa_daya',
          'Periksa daya dan kabel jaringan perangkat.',
        ),
      );
    }
    if (alert == null) return const [];
    return [alert, const SizedBox(height: 12)];
  }
}
