import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

/// Komponen kecil halaman Perangkat: tile, pill, badge, tombol, alert.

/// Kotak kontrol dengan icon, judul, subjudul, nilai di kanan, dan isi.
class DeviceTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? child;

  const DeviceTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E8EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4F4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: const Color(0xFFD6322C)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (child != null) ...[
            const SizedBox(height: 16),
            child!,
          ],
        ],
      ),
    );
  }
}

/// Angka besar + satuan kecil, mis. "45/100".
class BigValue extends StatelessWidget {
  final String value;
  final String suffix;

  const BigValue(this.value, this.suffix, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
          TextSpan(
            text: suffix,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}

/// Pill bulat dengan icon di lingkaran, seperti tombol Status IFP.
class CommandPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const CommandPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 48,
        padding: const EdgeInsets.only(left: 6, right: 18),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF4F4) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? const Color(0xFFD6322C) : const Color(0xFFE7E8EC),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFFD6322C), Color(0xFFEF5350)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: selected ? null : const Color(0xFFF2F3F5),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : Colors.grey.shade600,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color:
                    selected ? const Color(0xFFD6322C) : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tombol bulat putih dengan icon, mis. [−] / [+] / kembali.
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  /// Warna icon; null = warna bawaan tema.
  final Color? color;

  const CircleIconButton(
    this.icon, {
    super.key,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE7E8EC), width: 1.5),
        ),
        child: Icon(icon, size: 20, color: color),
      ),
    );
  }
}

class InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  const InfoChip(
    this.icon,
    this.label,
    this.value, {
    super.key,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: color ?? Colors.black87,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Peringatan: merah (default) atau kuning ([warning]).
class AlertBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final bool warning;

  const AlertBox({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = warning ? const Color(0xFF92400E) : const Color(0xFFC20014);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: warning ? const Color(0xFFFFFBEB) : const Color(0xFFFFF4F4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: warning ? const Color(0xFFFDE68A) : const Color(0xFFFFE5E6),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title\n',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: text),
                ],
              ),
              style: TextStyle(fontSize: 13.5, color: fg, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kotak pengganti konten: memuat, galat, atau kosong.
class EmptyPanel extends StatelessWidget {
  final Widget icon;
  final String text;
  final Widget? action;

  const EmptyPanel({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Tombol garis tipis dengan icon.
class GhostButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const GhostButton(this.icon, this.label, this.onPressed, {super.key});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black87,
        minimumSize: const Size(0, 44),
        side: const BorderSide(color: Color(0xFFE7E8EC), width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Badge status dari /devices/state: Online, Offline, Mati, Hibernasi,
/// Tidak dipantau, atau "Tidak diketahui" kalau status belum diketahui.
class StatusBadge extends StatelessWidget {
  final Map<String, dynamic>? state;
  final bool loadingStates;

  /// Label perintah yang sedang menunggu balasan; null = tidak ada.
  final String? pendingLabel;

  const StatusBadge({
    super.key,
    required this.state,
    required this.loadingStates,
    required this.pendingLabel,
  });

  @override
  Widget build(BuildContext context) {
    final state = this.state;
    var label = loadingStates && state == null
        ? controlBahasa('memuat', 'Memuat…')
        : controlBahasa('tidak_diketahui', 'Tidak diketahui');
    var icon = Icons.help_outline_rounded;
    var fg = Colors.grey.shade600;
    var bg = const Color(0xFFF7F7F8);

    if (pendingLabel != null) {
      return _badge(
        '$pendingLabel…',
        Icons.sync_rounded,
        const Color(0xFFB45309),
        const Color(0xFFFFFBEB),
      );
    }

    if (state != null && state['dipantau'] == false) {
      label = controlBahasa('tidak_dipantau', 'Tidak dipantau');
      icon = Icons.visibility_off_outlined;
    } else if (state != null && state['online'] != true) {
      label = controlBahasa('offline', 'Offline');
      icon = Icons.wifi_off_rounded;
      fg = const Color(0xFFD6322C);
      bg = const Color(0xFFFFF4F4);
    } else if (state != null) {
      switch (state['daya']) {
        case 'off':
          label = controlBahasa('mati', 'Mati');
          icon = Icons.power_settings_new_rounded;
        case 'hibernate':
          label = controlBahasa('hibernasi', 'Hibernasi');
          icon = Icons.bedtime_outlined;
          fg = const Color(0xFFB45309);
          bg = const Color(0xFFFFFBEB);
        default:
          label = controlBahasa('online', 'Online');
          icon = Icons.check_rounded;
          fg = const Color(0xFF16A34A);
          bg = const Color(0xFFEAF7EE);
      }
    }

    return _badge(label, icon, fg, bg);
  }

  Widget _badge(String label, IconData icon, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
