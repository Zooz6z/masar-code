import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';

class ResourcesScreen extends StatelessWidget {
  final LearningTrack activeTrack;
  final List<TrackResource> customResources;
  final ValueChanged<TrackResource> onAddResource;
  final ValueChanged<String> onRemoveResource;

  const ResourcesScreen({
    super.key,
    required this.activeTrack,
    required this.customResources,
    required this.onAddResource,
    required this.onRemoveResource,
  });

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _showAddDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    String type = 'youtube';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('إضافة قناة أو مصدر لـ ${activeTrack.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم القناة أو البلايليست',
                    hintText: 'مثال: بلايليست C++ من الصفر',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: authorCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم المحاضر / المصدر',
                    hintText: 'مثال: عادل نسيم / الزيرو',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'الرابط (YouTube / Codeforces)',
                    hintText: 'https://youtube.com/...',
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'youtube', label: Text('يوتيوب')),
                    ButtonSegment(value: 'sheet', label: Text('شيت')),
                    ButtonSegment(value: 'article', label: Text('مرجع')),
                  ],
                  selected: {type},
                  onSelectionChanged: (s) => setModalState(() => type = s.first),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty ||
                    urlCtrl.text.trim().isEmpty) {
                  return;
                }
                onAddResource(
                  TrackResource(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    title: titleCtrl.text.trim(),
                    author: authorCtrl.text.trim().isEmpty
                        ? 'مصدر مخصص'
                        : authorCtrl.text.trim(),
                    url: urlCtrl.text.trim(),
                    type: type,
                    isCustom: true,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ المصدر'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = [...customResources, ...activeTrack.resources];
    final accent = activeTrack.accentColor;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 108, 16, 110),
      children: [
        GlassContainer.card(
          surfaceStyle: GlassSurfaceStyle.solid,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مكتبة مصادر ${activeTrack.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'قنوات اليوتيوب والشيتات المختارة + يمكنك إضافة قناتك الخاصة.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: () => _showAddDialog(context),
                  icon: const Icon(CupertinoIcons.add, size: 16),
                  label: const Text('إضافة قناة'),
                  style: FilledButton.styleFrom(backgroundColor: accent),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        GlassGroupedSection(
          surfaceStyle: GlassSurfaceStyle.solid,
          children: [
            for (final res in all)
              GlassListTile(
                leading: CircleAvatar(
                  backgroundColor: accent.withValues(alpha: 0.16),
                  child: Icon(
                    res.type == 'youtube'
                        ? CupertinoIcons.play_rectangle_fill
                        : res.type == 'sheet'
                            ? CupertinoIcons.doc_text_fill
                            : CupertinoIcons.book_fill,
                    color: accent,
                    size: 18,
                  ),
                ),
                title: Text(
                  res.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${res.author} • ${res.type.toUpperCase()}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (res.isCustom)
                      IconButton(
                        icon: const Icon(CupertinoIcons.trash, size: 18),
                        onPressed: () => onRemoveResource(res.id),
                      ),
                    IconButton(
                      icon: const Icon(CupertinoIcons.arrow_up_left_square, size: 20),
                      onPressed: () => _openUrl(res.url),
                    ),
                  ],
                ),
                onTap: () => _openUrl(res.url),
              ),
          ],
        ),
      ],
    );
  }
}
