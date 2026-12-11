import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

const sidebarWidth = 220.0;
const sidebarCollapsedWidth = 12.0;
const sidebarAnim = Duration(milliseconds: 250);

/// Menu kiri dashboard. Ditutup = tinggal strip tipis ([sidebarCollapsedWidth]).
class SidebarSection extends StatelessWidget {
  final bool collapsed;

  /// Menu yang sedang dibuka, mis. "Dashboard" / "Perangkat".
  final String menu;
  final ValueChanged<String> onSelect;
  final VoidCallback onLogout;

  /// Menu Bahasa di atas Keluar; disembunyikan kalau null.
  final VoidCallback? onLanguage;

  const SidebarSection({
    super.key,
    required this.collapsed,
    required this.menu,
    required this.onSelect,
    required this.onLogout,
    this.onLanguage,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: sidebarAnim,
      curve: Curves.easeInOut,
      width: collapsed ? sidebarCollapsedWidth : sidebarWidth,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFE7E8EC))),
      ),
      child: OverflowBox(
        maxWidth: sidebarWidth,
        alignment: Alignment.topLeft,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: collapsed ? 0 : 1,
          child: IgnorePointer(
            ignoring: collapsed,
            child: SizedBox(
              width: sidebarWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 28),
                  _item(
                    Icons.grid_view_rounded,
                    'Dashboard',
                    controlBahasa('menu_dashboard', 'Dashboard'),
                  ),
                  _item(
                    Icons.devices_other_outlined,
                    'Perangkat',
                    controlBahasa('menu_perangkat', 'Perangkat'),
                  ),
                  // _item(Icons.tune_rounded, 'Pengaturan', 'Pengaturan'),
                  // _item(Icons.person_outline_rounded, 'User', 'User'),
                  const Spacer(),
                  const Divider(height: 1),
                  if (onLanguage != null)
                    _item(
                      Icons.translate_rounded,
                      'Bahasa',
                      controlBahasa('bahasa', 'Bahasa'),
                      onTap: onLanguage,
                      trailing: LangService.langCode.value.toUpperCase(),
                    ),
                  _item(
                    Icons.logout_rounded,
                    'Keluar',
                    controlBahasa('keluar', 'Keluar'),
                    onTap: onLogout,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    IconData icon,
    String name,
    String label, {
    VoidCallback? onTap,
    String? trailing,
  }) {
    return SidebarItem(
      icon: icon,
      label: label,
      selected: menu == name,
      onTap: onTap ?? () => onSelect(name),
      trailing: trailing,
    );
  }
}

/// Satu baris menu sidebar. [trailing] = teks kecil di kanan, mis. kode bahasa.
class SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? trailing;

  const SidebarItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFCEBEA) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: selected
              ? const Border(
                  left: BorderSide(color: Color(0xFFD6322C), width: 3),
                )
              : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? const Color(0xFFD6322C) : Colors.grey.shade600,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color:
                    selected ? const Color(0xFFD6322C) : Colors.grey.shade800,
              ),
            ),
            if (trailing != null) ...[
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F3F5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  trailing!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tab chevron di tengah tepi kanan sidebar untuk buka/tutup menu.
/// Dipasang di dalam [Stack] di atas sidebar.
class SidebarToggle extends StatelessWidget {
  final bool collapsed;
  final VoidCallback onTap;

  const SidebarToggle({
    super.key,
    required this.collapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = collapsed
        ? controlBahasa('tampilkan_menu', 'Tampilkan menu')
        : controlBahasa('sembunyikan_menu', 'Sembunyikan menu');
    return AnimatedPositioned(
      duration: sidebarAnim,
      curve: Curves.easeInOut,
      left: (collapsed ? sidebarCollapsedWidth : sidebarWidth) - 1,
      top: 0,
      bottom: 0,
      child: Center(
        child: Tooltip(
          message: label,
          child: Semantics(
            button: true,
            label: label,
            child: Material(
              color: Colors.white,
              shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.horizontal(right: Radius.circular(12)),
                side: BorderSide(color: Color(0xFFE7E8EC)),
              ),
              elevation: 3,
              shadowColor: const Color(0x2E101828),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                hoverColor: const Color(0xFFFFF4F4),
                highlightColor: const Color(0xFFFFE5E6),
                child: SizedBox(
                  width: 24,
                  height: 56,
                  child: AnimatedRotation(
                    duration: sidebarAnim,
                    turns: collapsed ? 0.5 : 0,
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      size: 20,
                      color: Color(0xFFD6322C),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
