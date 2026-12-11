import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/helper/device_utils.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

/// Perintah yang diklik di card; perangkatnya sudah diketahui card.
typedef PerintahTap = void Function(Map<String, dynamic> perintah);

/// Label status di bawah nama perangkat, dari `/devices/state`.
String deviceStatusText(
  Map<String, dynamic> d,
  Map<String, dynamic>? state, {
  required bool loadingStates,
}) {
  if (state == null && loadingStates) {
    return controlBahasa('memuat_status', 'Memuat status…');
  }
  if (state == null || state['dipantau'] == false) {
    return '${d['kategori'] ?? '-'} · '
        '${controlBahasa('status_tidak_diketahui', 'Status tidak diketahui')}';
  }
  if (state['online'] != true) return controlBahasa('offline', 'Offline');
  return switch (state['daya']) {
    'on' => controlBahasa('aktif', 'Aktif'),
    'off' => controlBahasa('mati', 'Mati'),
    'hibernate' => controlBahasa('hibernasi', 'Hibernasi'),
    _ => controlBahasa('online', 'Online'),
  };
}

Color deviceStatusColor(Map<String, dynamic>? state) {
  if (state == null || state['dipantau'] == false) return Colors.grey;
  if (state['online'] != true) return const Color(0xFFD6322C);
  if (state['daya'] == 'off') return Colors.grey;
  if (state['daya'] == 'hibernate') return Colors.orange;
  return Colors.green;
}

// ---------------- CARD IFP ----------------

class IfpCard extends StatelessWidget {
  final Map<String, dynamic> device;

  /// Status IFP dari GET /remote/devices/state, dicocokkan lewat id_perangkat.
  final Map<String, dynamic>? state;
  final bool loadingStates;

  /// Label perintah yang sedang menunggu balasan; null = tidak ada.
  final String? pendingLabel;
  final PerintahTap onCommand;

  const IfpCard({
    super.key,
    required this.device,
    required this.state,
    required this.loadingStates,
    required this.pendingLabel,
    required this.onCommand,
  });

  @override
  Widget build(BuildContext context) {
    final d = device;
    final state = this.state;
    final loading = pendingLabel != null;
    final daya = state?['daya'];
    final online = state?['online'] == true;
    final powerOn = findPerintah(d, 'power_on');
    final powerOff = findPerintah(d, 'power_off');

    // Daftar perintah terbaru dari status; kalau status belum ada, dari /remote/room.
    final perintah = state?['perintah'] is List
        ? (state!['perintah'] as List).whereType<Map<String, dynamic>>()
        : perintahOf(d);
    final inputs = perintah
        .where(
          (p) =>
              p['grup'] == 'Sumber input' ||
              p['kode'].toString().startsWith('input_'),
        )
        .toList();

    // Input aktif dari status, dicocokkan ke perintah input, mis. HDMI1 → "HDMI 1".
    final activeInput = state?['input'] == null
        ? null
        : inputs
            .where(
              (p) =>
                  inputKey('${p['kode']}') ==
                  inputKey(state!['input'].toString()),
            )
            .firstOrNull;
    var status = deviceStatusText(d, state, loadingStates: loadingStates);
    if (daya == 'on' && state?['online'] == true) {
      status = '${controlBahasa('aktif', 'Aktif')} · '
          '${activeInput?['label'] ?? state?['input'] ?? '-'}';
    }

    return _CardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            device: d,
            pendingLabel: pendingLabel,
            status: status,
            statusColor: deviceStatusColor(state),
            trailing: powerOn == null || powerOff == null
                ? null
                : Transform.scale(
                    scale: 0.9,
                    child: Switch(
                      value: daya == 'on',
                      // Status tidak diketahui → tetap bisa dinyalakan.
                      onChanged: loading
                          ? null
                          : (v) => onCommand(v ? powerOn : powerOff),
                      activeTrackColor: const Color(0xFFD6322C),
                      activeThumbColor: Colors.white,
                    ),
                  ),
          ),
          if (online) ...[
            const SizedBox(height: 10),
            _IfpInfoRow(state: state!),
          ],
          const SizedBox(height: 12),
          Text(
            controlBahasa('sumber_input', 'Sumber input'),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: inputs.isEmpty
                ? _CardInfo(
                    controlBahasa(
                      'tidak_ada_input',
                      'Tidak ada sumber input untuk perangkat ini',
                    ),
                  )
                : IgnorePointer(
                    ignoring: loading || daya == 'off',
                    child: Opacity(
                      opacity: loading || daya == 'off' ? 0.45 : 1,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Column(
                          children: [
                            for (var i = 0; i < inputs.length; i += 2) ...[
                              if (i > 0) const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _input(inputs[i], activeInput),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: i + 1 < inputs.length
                                        ? _input(inputs[i + 1], activeInput)
                                        : const SizedBox(),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _input(Map<String, dynamic> p, Map<String, dynamic>? activeInput) {
    final selected = p == activeInput;
    return _IfpInputButton(
      perintah: p,
      selected: selected,
      onTap: selected ? null : () => onCommand(p),
    );
  }
}

/// Info dari key status lain: volume (+ bisu), kontras, kecerahan, suhu.
/// Key bernilai null tidak ditampilkan.
class _IfpInfoRow extends StatelessWidget {
  final Map<String, dynamic> state;

  const _IfpInfoRow({required this.state});

  @override
  Widget build(BuildContext context) {
    // `bisu` & `volume` dari status; volume tetap ditampilkan walau bisu.
    final bisu = state['bisu'] == true ||
        state['bisu'] == 1 ||
        state['bisu'].toString() == 'true';
    final vol = controlBahasa('vol', 'Vol {nilai}', {'nilai': state['volume']});
    final bisuLabel = controlBahasa('bisu', 'Bisu');
    final items = [
      if (state['volume'] != null)
        (
          bisu ? Icons.volume_off_rounded : Icons.volume_up_outlined,
          bisu ? '$vol · $bisuLabel' : vol,
        )
      else if (bisu)
        (Icons.volume_off_rounded, bisuLabel),
      if (state['kontras'] != null)
        (
          Icons.contrast_rounded,
          controlBahasa(
            'kontras_nilai',
            'Kontras {nilai}',
            {'nilai': state['kontras']},
          ),
        ),
      if (state['kecerahan'] != null)
        (
          Icons.wb_sunny_outlined,
          controlBahasa(
            'cerah_nilai',
            'Cerah {nilai}',
            {'nilai': state['kecerahan']},
          ),
        ),
      if (state['suhu'] != null)
        (
          Icons.thermostat_rounded,
          // Key 'suhu' = label "Suhu" (tanpa placeholder), jadi pakai 'suhu_nilai'.
          controlBahasa('suhu_nilai', '{nilai}°C', {'nilai': state['suhu']}),
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (icon, label) in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F3F5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: Colors.grey.shade700),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade800),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _IfpInputButton extends StatelessWidget {
  final Map<String, dynamic> perintah;
  final bool selected;
  final VoidCallback? onTap;

  const _IfpInputButton({
    required this.perintah,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = perintah;
    final color = selected ? const Color(0xFFD6322C) : Colors.grey.shade700;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFCEBEA) : const Color(0xFFF7F7F8),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFFD6322C) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(inputIcon('${p['kode']}'), size: 16, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                p['label']?.toString() ?? '${p['kode']}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- CARD PERANGKAT LAIN ----------------

class DeviceCard extends StatelessWidget {
  final Map<String, dynamic> device;
  final Map<String, dynamic>? state;
  final bool loadingStates;
  final String? pendingLabel;
  final bool kendaliTersedia;
  final PerintahTap onCommand;

  const DeviceCard({
    super.key,
    required this.device,
    required this.state,
    required this.loadingStates,
    required this.pendingLabel,
    required this.kendaliTersedia,
    required this.onCommand,
  });

  @override
  Widget build(BuildContext context) {
    final d = device;
    final loading = pendingLabel != null;
    final bisaDikontrol = d['bisa_dikontrol'] == true;
    // Tombol utama di card; perintah `lanjutan` ada di halaman Perangkat.
    final utama = perintahOf(d).where((p) => p['lanjutan'] != true).toList();

    return _CardFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status langsung dari /devices/state. Kalau gagal dimuat (mis. mini PC
          // tidak terhubung): "Kategori · Status tidak diketahui", titik abu-abu.
          _CardHeader(
            device: d,
            pendingLabel: pendingLabel,
            status: deviceStatusText(d, state, loadingStates: loadingStates),
            statusColor: deviceStatusColor(state),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: !bisaDikontrol || utama.isEmpty
                ? _CardInfo(
                    !bisaDikontrol
                        ? controlBahasa(
                            'belum_bisa_dikontrol',
                            'Perangkat belum bisa dikontrol dari aplikasi',
                          )
                        : !kendaliTersedia
                            ? controlBahasa(
                                'kendali_sedang_tidak_tersedia',
                                'Kendali sedang tidak tersedia',
                              )
                            : controlBahasa(
                                'tidak_ada_perintah',
                                'Tidak ada perintah untuk perangkat ini',
                              ),
                  )
                : IgnorePointer(
                    ignoring: loading,
                    child: Opacity(
                      opacity: loading ? 0.5 : 1,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final p in utama)
                                _CommandButton(
                                  label:
                                      p['label']?.toString() ?? '${p['kode']}',
                                  onPressed: () => onCommand(p),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CommandButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _CommandButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black87,
        backgroundColor: const Color(0xFFF7F7F8),
        side: const BorderSide(color: Color(0xFFE7E8EC)),
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

// ---------------- KOMPONEN CARD ----------------

/// Header card: icon (jadi loading saat menunggu perintah), nama, status.
class _CardHeader extends StatelessWidget {
  final Map<String, dynamic> device;
  final String? pendingLabel;
  final String status;
  final Color statusColor;
  final Widget? trailing;

  const _CardHeader({
    required this.device,
    required this.pendingLabel,
    required this.status,
    required this.statusColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final d = device;
    final loading = pendingLabel != null;
    final aktif = d['bisa_dikontrol'] == true;

    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: aktif ? const Color(0xFFD6322C) : const Color(0xFFF2F3F5),
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Icon(
                  deviceIcon(d),
                  size: 17,
                  color: aktif ? Colors.white : Colors.grey.shade500,
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${d['nama']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: loading ? Colors.orange : statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      loading
                          ? controlBahasa(
                              'menunggu_perangkat',
                              '{label}… menunggu perangkat',
                              {'label': pendingLabel},
                            )
                          : status,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _CardFrame extends StatelessWidget {
  final Widget child;

  const _CardFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E8EC)),
      ),
      child: child,
    );
  }
}

class _CardInfo extends StatelessWidget {
  final String text;

  const _CardInfo(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
      ),
    );
  }
}

// ---------------- SECTION ----------------

/// Kotak pesan pengganti grid: memuat, galat, atau kosong.
class SectionMessage extends StatelessWidget {
  final Widget icon;
  final String text;
  final Widget? action;

  const SectionMessage({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E8EC)),
      ),
      child: Column(
        children: [
          icon,
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Peringatan kuning saat kendali perangkat tidak tersedia.
class KendaliBanner extends StatelessWidget {
  /// `kendali.pesan` dari API; null → teks bawaan.
  final String? pesan;

  const KendaliBanner({super.key, this.pesan});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              pesan ??
                  controlBahasa(
                    'kendali_banner',
                    'Kendali perangkat sedang tidak tersedia. '
                        'Coba lagi beberapa saat lagi.',
                  ),
              style: const TextStyle(color: Color(0xFF92400E), fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}
