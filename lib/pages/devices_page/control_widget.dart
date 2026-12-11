import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/helper/device_utils.dart';
import 'package:smart_meeting_controller/pages/devices_page/component_widget.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

/// Perintah yang diklik di panel; perangkatnya = perangkat yang sedang dibuka.
typedef PerintahTap = void Function(Map<String, dynamic> perintah);

/// Perintah ber-parameter dari slider, mis. `{value: 30}`.
typedef PerintahParameter = Future<bool> Function(
  Map<String, dynamic> perintah,
  Map<String, dynamic> parameter,
);

/// Kontrol perangkat: kartu daya + grid tile per grup perintah
/// (Suara, Sumber input, Kontras, Kecerahan, ...) + informasi perangkat.
class ControlSection extends StatelessWidget {
  final Map<String, dynamic> device;
  final Map<String, dynamic>? state;

  /// Perintah perangkat ini sedang dikirim → semua kontrol dikunci.
  final bool pending;
  final PerintahTap onCommand;
  final PerintahParameter onParameter;

  const ControlSection({
    super.key,
    required this.device,
    required this.state,
    required this.pending,
    required this.onCommand,
    required this.onParameter,
  });

  @override
  Widget build(BuildContext context) {
    final d = device;
    final perintah = perintahOf(d);
    final groups = <String, List<Map<String, dynamic>>>{};
    if (d['bisa_dikontrol'] == true) {
      for (final p in perintah) {
        groups.putIfAbsent(_groupOf(p), () => []).add(p);
      }
    }

    final daya = groups.remove('Daya');
    groups.remove('Mode gambar'); // disembunyikan dulu, belum ada action
    final tiles = <Widget>[
      for (final entry in groups.entries)
        switch (entry.key) {
          'Suara' => _soundTile(entry.value),
          'Sumber input' => _inputTile(entry.value),
          // 'Mode gambar' => _pictureTile(entry.value),
          'Kontras' => _levelTile(
              controlBahasa('kontras', 'Kontras'),
              Icons.contrast_rounded,
              'kontras',
              entry.value,
            ),
          'Kecerahan' => _levelTile(
              controlBahasa('kecerahan', 'Kecerahan'),
              Icons.wb_sunny_outlined,
              'kecerahan',
              entry.value,
            ),
          _ => _genericTile(entry.key, entry.value),
        },
      _infoTile(),
      if (d['bisa_dikontrol'] != true || perintah.isEmpty)
        DeviceTile(
          icon: Icons.block_rounded,
          title: controlBahasa('kontrol', 'Kontrol'),
          subtitle: d['bisa_dikontrol'] != true
              ? controlBahasa(
                  'belum_bisa_dikontrol',
                  'Perangkat belum bisa dikontrol dari aplikasi',
                )
              : controlBahasa(
                  'tidak_ada_perintah',
                  'Tidak ada perintah untuk perangkat ini',
                ),
        ),
    ];

    // Selama perintah dikirim, semua kontrol perangkat ini dikunci & diredupkan.
    return IgnorePointer(
      ignoring: pending,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: pending ? 0.55 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (daya != null) ...[
              _PowerCard(
                device: d,
                perintah: daya,
                state: state,
                onCommand: onCommand,
              ),
              const SizedBox(height: 14),
            ],
            _TileGrid(tiles: tiles),
          ],
        ),
      ),
    );
  }

  /// Kelompok tampilan perintah, dari kode (lebih pasti) lalu `grup`.
  String _groupOf(Map<String, dynamic> p) {
    final kode = '${p['kode']}';
    if (kode.startsWith('power_') ||
        kode == 'wake' ||
        kode == 'hibernate' ||
        kode == 'restart') {
      return 'Daya';
    }
    if (kode.startsWith('volume') || kode == 'mute' || kode == 'unmute') {
      return 'Suara';
    }
    if (kode.startsWith('input_')) return 'Sumber input';
    if (kode.startsWith('picture_')) return 'Mode gambar';
    if (kode.startsWith('contrast_')) return 'Kontras';
    if (kode.startsWith('brightness_')) return 'Kecerahan';
    return p['grup']?.toString() ?? 'Kontrol';
  }

  // ---------------- TILE GRUP ----------------

  Widget _soundTile(List<Map<String, dynamic>> perintah) {
    final online = isOnline(state);
    final volume = online ? state!['volume'] as num? : null;
    final bisu = online && state!['bisu'] == true;
    final (:down, :up, :slider, :others) = _splitLevel(perintah);

    return DeviceTile(
      icon: bisu ? Icons.volume_off_rounded : Icons.volume_up_rounded,
      title: controlBahasa('suara', 'Suara'),
      subtitle: bisu
          ? controlBahasa('sedang_dibisukan', 'Sedang dibisukan')
          : controlBahasa('volume_speaker', 'Volume speaker layar'),
      trailing: BigValue(volume == null ? '-' : '${volume.round()}', '/100'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (down != null || up != null || slider != null)
            _levelRow(down: down, up: up, slider: slider, value: volume),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in others)
                  CommandPill(
                    icon: p['kode'] == 'mute'
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    label: '${p['label']}',
                    selected: isPerintahActive(p, state),
                    onTap: () => onCommand(p),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _inputTile(List<Map<String, dynamic>> perintah) {
    final active =
        perintah.where((p) => isPerintahActive(p, state)).firstOrNull;
    return DeviceTile(
      icon: Icons.settings_input_hdmi_rounded,
      title: controlBahasa('sumber_input_judul', 'Sumber Input'),
      subtitle: active != null
          ? controlBahasa(
              'input_aktif',
              'Aktif: {input}',
              {'input': active['label']},
            )
          : isOnline(state) && state!['input'] != null
              ? controlBahasa(
                  'input_aktif',
                  'Aktif: {input}',
                  {'input': state!['input']},
                )
              : controlBahasa('pilih_sumber', 'Pilih sumber tampilan layar'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in perintah)
            _InputSourceButton(
              perintah: p,
              selected: p == active,
              // Input yang sedang aktif tidak dikirim ulang ke layar.
              onTap: p == active ? null : () => onCommand(p),
            ),
        ],
      ),
    );
  }

  // Widget _pictureTile(List<Map<String, dynamic>> perintah) {
  //   return DeviceTile(
  //     icon: Icons.palette_outlined,
  //     title: 'Mode Gambar',
  //     subtitle: 'Preset warna & ketajaman layar',
  //     child: Wrap(
  //       spacing: 8,
  //       runSpacing: 8,
  //       children: [
  //         for (final p in perintah)
  //           CommandPill(
  //             icon: switch ('${p['kode']}') {
  //               'picture_bright' => Icons.wb_sunny_outlined,
  //               'picture_clear' => Icons.contrast_rounded,
  //               'picture_custom' => Icons.tune_rounded,
  //               _ => Icons.adjust_rounded,
  //             },
  //             label: '${p['label']}',
  //             selected: false,
  //             onTap: () => onCommand(p),
  //           ),
  //       ],
  //     ),
  //   );
  // }

  /// Kontras / kecerahan, tampilannya sama dengan tile Suara:
  /// [−] slider [+] (lihat [_levelRow]), lalu pill untuk perintah lain (reset).
  Widget _levelTile(
    String title,
    IconData icon,
    String stateKey,
    List<Map<String, dynamic>> perintah,
  ) {
    final value = isOnline(state) ? state![stateKey] as num? : null;
    final (:down, :up, :slider, :others) = _splitLevel(perintah);

    return DeviceTile(
      icon: icon,
      title: title,
      subtitle: controlBahasa('atur_bertahap', 'Atur bertahap, 0-100'),
      trailing: BigValue(value == null ? '-' : '${value.round()}', '/100'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _levelRow(down: down, up: up, slider: slider, value: value),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in others)
                  CommandPill(
                    icon: '${p['kode']}'.endsWith('_reset')
                        ? Icons.restart_alt_rounded
                        : Icons.tune_rounded,
                    label: '${p['label']}',
                    selected: false,
                    onTap: () => onCommand(p),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Pisahkan perintah satu grup: turun (`*_down`), naik (`*_up`), slider
  /// (perintah ber-parameter, mis. `volume_set`), dan sisanya untuk pill.
  ({
    Map<String, dynamic>? down,
    Map<String, dynamic>? up,
    Map<String, dynamic>? slider,
    List<Map<String, dynamic>> others,
  }) _splitLevel(List<Map<String, dynamic>> perintah) {
    final buttons = perintah.where((p) => !hasParameter(p));
    Map<String, dynamic>? find(String suffix) =>
        buttons.where((p) => '${p['kode']}'.endsWith(suffix)).firstOrNull;
    final down = find('_down');
    final up = find('_up');
    return (
      down: down,
      up: up,
      slider: perintah.where(hasParameter).firstOrNull,
      others: buttons.where((p) => p != down && p != up).toList(),
    );
  }

  /// Baris [−] slider [+]: tombol bulat tanpa label di kiri & kanan slider.
  /// Tanpa perintah ber-parameter, slider diganti bar nilai [value] (0–100).
  Widget _levelRow({
    required Map<String, dynamic>? down,
    required Map<String, dynamic>? up,
    required Map<String, dynamic>? slider,
    required num? value,
  }) {
    return Row(
      children: [
        if (down != null)
          CircleIconButton(
            Icons.remove_rounded,
            color: Colors.black87,
            onTap: () => onCommand(down),
          ),
        const SizedBox(width: 12),
        Expanded(
          child: slider != null
              ? _slider(slider)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: value == null ? 0 : (value / 100).clamp(0, 1),
                    minHeight: 10,
                    color: const Color(0xFFD6322C),
                    backgroundColor: const Color(0xFFF2F3F5),
                  ),
                ),
        ),
        const SizedBox(width: 12),
        if (up != null)
          CircleIconButton(
            Icons.add_rounded,
            color: Colors.black87,
            onTap: () => onCommand(up),
          ),
      ],
    );
  }

  /// Grup yang belum punya tampilan khusus: pill biasa.
  Widget _genericTile(String title, List<Map<String, dynamic>> perintah) {
    return DeviceTile(
      icon: Icons.tune_rounded,
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in perintah.where((p) => !hasParameter(p)))
                CommandPill(
                  icon: Icons.play_arrow_rounded,
                  label: '${p['label']}',
                  selected: isPerintahActive(p, state),
                  onTap: () => onCommand(p),
                ),
            ],
          ),
          for (final p in perintah.where(hasParameter)) _slider(p),
        ],
      ),
    );
  }

  Widget _infoTile() {
    final d = device;
    final kondisi = d['kondisi']?.toString() ?? '-';
    final suhu = isOnline(state) ? state!['suhu'] : null;
    return DeviceTile(
      icon: Icons.info_outline_rounded,
      title: controlBahasa('informasi_perangkat', 'Informasi Perangkat'),
      subtitle: kategoriOf(d),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          InfoChip(
            Icons.qr_code_2_rounded,
            controlBahasa('nomor_seri', 'Nomor seri'),
            '${d['sn'] ?? '-'}',
          ),
          InfoChip(
            Icons.lan_outlined,
            controlBahasa('alamat_ip', 'Alamat IP'),
            '${d['ip'] ?? '-'}',
          ),
          InfoChip(
            Icons.health_and_safety_outlined,
            controlBahasa('kondisi', 'Kondisi'),
            controlBahasa('kondisi_$kondisi', capitalize(kondisi)),
            color: switch (kondisi) {
              'baik' => const Color(0xFF16A34A),
              'maintenance' => const Color(0xFFB45309),
              'rusak' => const Color(0xFFD6322C),
              _ => null,
            },
          ),
          InfoChip(
            Icons.memory_rounded,
            controlBahasa('jenis_kontrol', 'Jenis kontrol'),
            '${d['jenis_kontrol'] ?? '-'}',
          ),
          if (suhu != null)
            InfoChip(
              Icons.thermostat_rounded,
              controlBahasa('suhu', 'Suhu'),
              '$suhu°C',
            ),
        ],
      ),
    );
  }

  Widget _slider(Map<String, dynamic> p) {
    return ParameterSlider(
      // Satu slider per perangkat & perintah; ganti perangkat = nilai baru.
      key: ValueKey('${device['id_perangkat']}:${p['kode']}'),
      perintah: p,
      state: state,
      onSubmit: (parameter) => onParameter(p, parameter),
    );
  }
}

/// Grid 2 kolom (1 kolom di layar sempit); tile satu baris sama tinggi.
class _TileGrid extends StatelessWidget {
  final List<Widget> tiles;

  const _TileGrid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 720 ? 2 : 1;
        return Column(
          children: [
            for (var i = 0; i < tiles.length; i += columns) ...[
              if (i > 0) const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < columns; c++) ...[
                      if (c > 0) const SizedBox(width: 14),
                      Expanded(
                        child: i + c < tiles.length
                            ? tiles[i + c]
                            : const SizedBox(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ---------------- DAYA ----------------

class _PowerCard extends StatelessWidget {
  final Map<String, dynamic> device;
  final List<Map<String, dynamic>> perintah;
  final Map<String, dynamic>? state;
  final PerintahTap onCommand;

  const _PowerCard({
    required this.device,
    required this.perintah,
    required this.state,
    required this.onCommand,
  });

  @override
  Widget build(BuildContext context) {
    final daya = isOnline(state) ? state!['daya'] : null;
    final subtitle = switch (daya) {
      'on' => controlBahasa('menyala', 'Menyala'),
      'off' => controlBahasa('mati', 'Mati'),
      'hibernate' => controlBahasa(
          'hibernasi_desc',
          'Hibernasi, layar mati dan bangun cepat',
        ),
      _ => isOnline(state)
          ? controlBahasa('online', 'Online')
          : controlBahasa('status_tidak_diketahui', 'Status tidak diketahui'),
    };

    // Perintah yang mewakili status daya diurutkan dulu: Hidup, Hibernasi, Mati.
    const order = ['power_on', 'hibernate', 'power_off', 'wake', 'restart'];
    final sorted = [...perintah]..sort((a, b) {
        final ia = order.indexOf('${a['kode']}');
        final ib = order.indexOf('${b['kode']}');
        return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
      });

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E8EC)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 14,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controlBahasa(
                  'status_nama',
                  'Status {nama}',
                  {'nama': device['nama']},
                ),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final p in sorted)
                CommandPill(
                  icon: switch ('${p['kode']}') {
                    'hibernate' => Icons.bedtime_outlined,
                    'wake' => Icons.wb_twilight_rounded,
                    'restart' => Icons.restart_alt_rounded,
                    _ => Icons.power_settings_new_rounded,
                  },
                  label: switch ('${p['kode']}') {
                    'power_on' => controlBahasa('hidup', 'Hidup'),
                    'power_off' => controlBahasa('mati', 'Mati'),
                    _ => '${p['label']}',
                  },
                  selected: isPerintahActive(p, state),
                  onTap: () => onCommand(p),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------- KOMPONEN KONTROL ----------------

class _InputSourceButton extends StatelessWidget {
  final Map<String, dynamic> perintah;
  final bool selected;

  /// null = input yang sedang aktif (tidak bisa ditekan).
  final VoidCallback? onTap;

  const _InputSourceButton({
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
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 132,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF4F4) : const Color(0xFFF7F7F8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFFD6322C) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Icon(inputIcon('${p['kode']}'), size: 24, color: color),
            const SizedBox(height: 6),
            Text(
              '${p['label']}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slider untuk perintah ber-parameter (mis. volume_set), mulai dari nilai
/// status saat ini (`parameter.value.state`, mis. "volume").
/// Nilai dikirim sekali saat slider dilepas.
class ParameterSlider extends StatefulWidget {
  final Map<String, dynamic> perintah;
  final Map<String, dynamic>? state;

  /// Kirim nilai slider, mis. `{value: 30}`.
  final Future<bool> Function(Map<String, dynamic> parameter) onSubmit;

  const ParameterSlider({
    super.key,
    required this.perintah,
    required this.state,
    required this.onSubmit,
  });

  @override
  State<ParameterSlider> createState() => _ParameterSliderState();
}

class _ParameterSliderState extends State<ParameterSlider> {
  /// Nilai yang sedang digeser / dikirim; null = ikut status perangkat.
  double? _draft;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final spec = widget.perintah['parameter'] as Map<String, dynamic>;
    final paramName = spec.keys.first;
    final param = spec[paramName] as Map<String, dynamic>;
    final min = (param['min'] as num? ?? 0).toDouble();
    final max = (param['max'] as num? ?? 100).toDouble();
    final current = isOnline(state) ? state![param['state']] as num? : null;
    final value = (_draft ?? current ?? min).toDouble();
    final enabled = isOnline(state);

    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 8,
        activeTrackColor: const Color(0xFFD6322C),
        inactiveTrackColor: const Color(0xFFF2F3F5),
        thumbColor: const Color(0xFFD6322C),
        disabledActiveTrackColor: const Color(0xFFD6322C),
        disabledInactiveTrackColor: const Color(0xFFF2F3F5),
        disabledThumbColor: const Color(0xFFD6322C),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      ),
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: (max - min).round(),
        label: '${value.round()}',
        onChanged: !enabled ? null : (v) => setState(() => _draft = v),
        onChangeEnd: !enabled
            ? null
            : (v) async {
                await widget.onSubmit({paramName: v.round()});
                // Berhasil: nilai ikut status terbaru. Gagal: kembali ke nilai lama.
                if (mounted) setState(() => _draft = null);
              },
      ),
    );
  }
}
