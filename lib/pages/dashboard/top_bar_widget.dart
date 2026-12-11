import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

/// Bar atas dashboard: nama ruangan, status & jadwal meeting, status kendali, jam.
class TopBarSection extends StatelessWidget {
  final String? roomName;

  /// Data dari GET /api/v1/monitor/room-status (null = belum dimuat).
  final Map<String, dynamic>? roomStatus;

  /// Mis. " WIB"; ditempel di belakang jam meeting.
  final String zoneLabel;
  final bool kendaliTersedia;
  final String clockText;

  const TopBarSection({
    super.key,
    required this.roomName,
    required this.roomStatus,
    required this.zoneLabel,
    required this.kendaliTersedia,
    required this.clockText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE7E8EC))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          PillBadge(
            icon: Icons.location_on_outlined,
            label: roomName ?? '…',
            bg: const Color(0xFFFCE9E8),
            fg: const Color(0xFFD6322C),
          ),
          const Spacer(),
          ..._meetingBadges(),
          // Status kendali dari `kendali.tersedia` (mini PC bisa dihubungi).
          Row(
            children: [
              Icon(
                kendaliTersedia ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                size: 16,
                color: kendaliTersedia ? Colors.green : const Color(0xFFD6322C),
              ),
              const SizedBox(width: 4),
              Text(
                kendaliTersedia
                    ? controlBahasa('terhubung', 'Terhubung')
                    : controlBahasa(
                        'kendali_tidak_tersedia',
                        'Kendali tidak tersedia',
                      ),
                style: const TextStyle(fontSize: 13, color: Colors.black87),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Text(
            clockText,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(width: 16),
          const CircleAvatar(
            radius: 16,
            backgroundColor: Color(0xFFD6322C),
            child: Text(
              'A',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Badge status ruangan + jam meeting dari /monitor/room-status.
  /// in_use    → "Meeting Aktif" + jam meeting yang sedang berlangsung.
  /// available → "Tersedia" + jam meeting berikutnya hari ini (kalau ada).
  List<Widget> _meetingBadges() {
    final status = roomStatus;
    if (status == null) return const [];

    final current = status['current_meeting'] as Map<String, dynamic>?;
    final next = status['next_meeting'] as Map<String, dynamic>?;
    final inUse = status['status'] == 'in_use';

    String range(Map<String, dynamic> m) =>
        '${m['from_time']} - ${m['to_time']}$zoneLabel';

    final String timeLabel;
    if (inUse && current != null) {
      timeLabel = range(current);
    } else if (next != null) {
      timeLabel = controlBahasa(
        'berikutnya',
        'Berikutnya {jam}',
        {'jam': range(next)},
      );
    } else {
      timeLabel = controlBahasa(
        'kosong_hingga_akhir',
        'Kosong hingga akhir hari',
      );
    }

    final meeting = inUse ? current : next;
    final tooltip = meeting == null
        ? ''
        : '${meeting['agenda_meeting']} · ${meeting['organizer']}';

    return [
      Tooltip(
        message: inUse ? tooltip : '',
        child: PillBadge(
          dotColor: Colors.white,
          label: inUse
              ? controlBahasa('meeting_aktif', 'Meeting Aktif')
              : controlBahasa('tersedia', 'Tersedia'),
          bg: inUse ? const Color(0xFFD6322C) : const Color(0xFF16A34A),
          fg: Colors.white,
        ),
      ),
      const SizedBox(width: 10),
      Tooltip(
        message: tooltip,
        child: PillBadge(
          icon: Icons.access_time_rounded,
          label: timeLabel,
          bg: const Color(0xFFF2F3F5),
          fg: Colors.black87,
        ),
      ),
      const SizedBox(width: 16),
    ];
  }
}

/// Badge bulat lonjong dengan icon atau titik di depan label.
class PillBadge extends StatelessWidget {
  final IconData? icon;
  final Color? dotColor;
  final String label;
  final Color bg;
  final Color fg;

  const PillBadge({
    super.key,
    this.icon,
    this.dotColor,
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
