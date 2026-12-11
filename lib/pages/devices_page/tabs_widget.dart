import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/helper/device_utils.dart';
import 'package:smart_meeting_controller/pages/devices_page/component_widget.dart';

/// Tab kategori perangkat (mis. "Display", "Keamanan"), dengan jumlah perangkat
/// dan titik kuning kalau ada perangkat offline di kategori itu.
class CategoryTabsSection extends StatelessWidget {
  final List<String> tabs;
  final String? selected;
  final List<Map<String, dynamic>> devices;
  final Map<String, Map<String, dynamic>> states;
  final ValueChanged<String> onSelect;

  const CategoryTabsSection({
    super.key,
    required this.tabs,
    required this.selected,
    required this.devices,
    required this.states,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E8EC)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (final tab in tabs) _tabButton(tab)],
        ),
      ),
    );
  }

  Widget _tabButton(String tab) {
    final isSelected = selected == tab;
    final color = isSelected ? Colors.white : Colors.grey.shade700;
    final inTab = devices.where((d) => kategoriOf(d) == tab);
    final hasOffline = inTab.any((d) => isOffline(states[d['id_perangkat']]));

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: () => onSelect(tab),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFD6322C) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(kategoriIcon(tab), size: 18, color: color),
              const SizedBox(width: 8),
              Text(
                '$tab (${inTab.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              if (hasOffline) ...[
                const SizedBox(width: 8),
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Daftar perangkat dalam satu kategori, sebagai baris tab di atas panel.
class UnitTabsSection extends StatelessWidget {
  final List<Map<String, dynamic>> units;
  final String? selectedId;
  final Map<String, Map<String, dynamic>> states;
  final bool loadingStates;

  /// id_perangkat yang sedang menunggu balasan perintah → label perintahnya.
  final Map<String, String> pending;
  final ValueChanged<String> onSelect;

  const UnitTabsSection({
    super.key,
    required this.units,
    required this.selectedId,
    required this.states,
    required this.loadingStates,
    required this.pending,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < units.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            SizedBox(width: 260, child: _unitTile(units[i])),
          ],
        ],
      ),
    );
  }

  Widget _unitTile(Map<String, dynamic> d) {
    final id = d['id_perangkat'] as String;
    final selected = id == selectedId;
    return InkWell(
      onTap: () => onSelect(id),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF4F4) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? const Color(0xFFD6322C) : const Color(0xFFE7E8EC),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected ? Colors.white : const Color(0xFFF7F7F8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                deviceIcon(d),
                size: 20,
                color:
                    selected ? const Color(0xFFD6322C) : Colors.grey.shade600,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${d['nama']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'SN ${d['sn'] ?? '-'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            StatusBadge(
              state: states[id],
              loadingStates: loadingStates,
              pendingLabel: pending[id],
            ),
          ],
        ),
      ),
    );
  }
}
