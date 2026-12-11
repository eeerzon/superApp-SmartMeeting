import 'package:flutter/material.dart';
import 'package:smart_meeting_controller/services/lang_service.dart';

/// Quick Scene, dirakit di aplikasi dari perintah perangkat yang tersedia.
/// [steps] = urutan kode perintah; perangkat yang tidak punya kode itu dilewati.
typedef QuickScene = ({
  String key,
  String title,
  IconData icon,
  String desc,
  List<String> steps,
});

/// Progres scene yang sedang dijalankan ("Menerapkan 2/4…").
typedef SceneRun = ({String key, int done, int total});

const List<QuickScene> quickScenes = [
  (
    key: 'meeting',
    title: 'Mulai Meeting',
    icon: Icons.play_arrow_rounded,
    desc: 'IFP menyala, input HDMI 1, suara aktif',
    steps: ['power_on', 'input_hdmi1', 'unmute'],
  ),
  (
    key: 'present',
    title: 'Presentasi',
    icon: Icons.co_present_outlined,
    desc: 'IFP menyala, mode gambar cerah',
    steps: ['power_on', 'picture_bright'],
  ),
  (
    key: 'video',
    title: 'Video Call',
    icon: Icons.videocam_outlined,
    desc: 'IFP menyala, input Android, suara aktif',
    steps: ['power_on', 'input_android', 'unmute'],
  ),
  (
    key: 'end',
    title: 'Selesai',
    icon: Icons.power_settings_new_rounded,
    desc: 'Matikan semua perangkat',
    steps: ['power_off'],
  ),
];

/// Judul scene sesuai bahasa, mis. key `meeting` → "scene_meeting".
String sceneTitle(QuickScene scene) =>
    controlBahasa('scene_${scene.key}', scene.title);

/// Judul "Quick Scene" + kartu-kartu scene.
class QuickSceneSection extends StatelessWidget {
  /// Scene yang terakhir diterapkan (kartu merah).
  final String? activeScene;
  final SceneRun? sceneRun;
  final ValueChanged<QuickScene> onRun;

  const QuickSceneSection({
    super.key,
    required this.activeScene,
    required this.sceneRun,
    required this.onRun,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              controlBahasa('quick_scene', 'Quick Scene'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            Text(
              controlBahasa(
                'quick_scene_desc',
                'Satu sentuhan untuk mengatur semua perangkat',
              ),
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 700;
            final cards = [
              for (final scene in quickScenes)
                QuickSceneCard(
                  scene: scene,
                  run: sceneRun,
                  active: activeScene == scene.key,
                  onTap: () => onRun(scene),
                ),
            ];

            if (isWide) {
              return Row(
                children: cards
                    .map<Widget>(
                      (c) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: c,
                        ),
                      ),
                    )
                    .toList()
                  ..last = Expanded(child: cards.last),
              );
            }
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children:
                  cards.map((c) => SizedBox(width: 220, child: c)).toList(),
            );
          },
        ),
      ],
    );
  }
}

class QuickSceneCard extends StatelessWidget {
  final QuickScene scene;

  /// Scene yang sedang berjalan (bisa scene lain); selama ada, kartu dikunci.
  final SceneRun? run;
  final bool active;
  final VoidCallback onTap;

  const QuickSceneCard({
    super.key,
    required this.scene,
    required this.run,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final run = this.run;
    final loading = run?.key == scene.key;
    // Kartu merah = scene yang sedang aktif (seperti prototype).
    final highlighted = active && !loading;
    final title = sceneTitle(scene);
    final subtitle = loading
        ? controlBahasa(
            'menerapkan',
            'Menerapkan {done}/{total}…',
            {'done': run!.done, 'total': run.total},
          )
        : highlighted
            ? controlBahasa('sedang_aktif', 'Sedang aktif')
            : controlBahasa('scene_${scene.key}_desc', scene.desc);
    return InkWell(
      // Selama scene berjalan, semua kartu scene dikunci.
      onTap: run != null ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: highlighted ? const Color(0xFFD6322C) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted ? Colors.transparent : const Color(0xFFE7E8EC),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: highlighted
                    ? Colors.white.withValues(alpha: 0.2)
                    : const Color(0xFFF2F3F5),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: loading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: highlighted
                            ? Colors.white
                            : const Color(0xFFD6322C),
                      ),
                    )
                  : Icon(
                      scene.icon,
                      size: 18,
                      color: highlighted ? Colors.white : Colors.black87,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: highlighted ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color:
                          highlighted ? Colors.white70 : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
