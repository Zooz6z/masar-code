import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../theme/app_theme.dart';
import 'in_app_player_screen.dart';

class ResourcesScreen extends StatefulWidget {
  final ScrollController? scrollController;
  final List<LearningTrack> tracks;
  final LearningTrack activeTrack;
  final List<TrackResource> customResources;
  final ValueChanged<TrackResource> onAddResource;
  final ValueChanged<String> onRemoveResource;

  const ResourcesScreen({
    super.key,
    this.scrollController,
    required this.tracks,
    required this.activeTrack,
    required this.customResources,
    required this.onAddResource,
    required this.onRemoveResource,
  });

  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  String _filterTrackId = 'active';
  String _query = '';

  void _openInAppVideo(String title, String url, Color accent) {
    Haptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => InAppPlayerScreen(
          title: title,
          url: url,
          accent: accent,
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    Haptics.light();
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
          title: Text('إضافة قناة أو بلايليست لـ ${widget.activeTrack.name}'),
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
                    labelText: 'اسم المحاضر / القناة',
                    hintText: 'مثال: عادل نسيم / الزيرو',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رابط يوتيوب أو شيت',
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
                widget.onAddResource(
                  TrackResource(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    title: titleCtrl.text.trim(),
                    author: authorCtrl.text.trim().isEmpty
                        ? 'مصدر مخصص'
                        : authorCtrl.text.trim(),
                    duration: 'مضاف بواسطتك',
                    url: urlCtrl.text.trim(),
                    type: type,
                    isCustom: true,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.activeTrack.accentColor;

    final List<({TrackResource res, String trackName, Color color})> entries = [];
    if (_filterTrackId == 'active') {
      for (final r in widget.customResources) {
        entries.add((res: r, trackName: widget.activeTrack.shortName, color: accent));
      }
      for (final r in widget.activeTrack.resources) {
        entries.add((res: r, trackName: widget.activeTrack.shortName, color: accent));
      }
    } else {
      for (final t in widget.tracks) {
        for (final r in t.resources) {
          entries.add((res: r, trackName: t.shortName, color: t.accentColor));
        }
      }
    }

    final filtered = _query.trim().isEmpty
        ? entries
        : entries
            .where((e) =>
                e.res.title.toLowerCase().contains(_query.toLowerCase()) ||
                e.res.author.toLowerCase().contains(_query.toLowerCase()) ||
                e.trackName.toLowerCase().contains(_query.toLowerCase()))
            .toList();

    return ListView(
      controller: widget.scrollController,
      physics: AppTheme.smoothPhysics,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 114, 16, 118),
      children: [
        CleanCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن قناة، بلايليست، أو شيت...',
                        prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                        filled: true,
                        fillColor: Theme.of(context)
                            .dividerColor
                            .withValues(alpha: 0.25),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _showAddDialog(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 13),
                    ),
                    child: const Icon(CupertinoIcons.add, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'active',
                          label: Text(widget.activeTrack.shortName),
                        ),
                        const ButtonSegment(
                          value: 'all',
                          label: Text('كل المسارات'),
                        ),
                      ],
                      selected: {_filterTrackId},
                      onSelectionChanged: (s) =>
                          setState(() => _filterTrackId = s.first),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final entry in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CleanCard(
              padding: const EdgeInsets.all(14),
              onTap: () => entry.res.type == 'youtube' ? _openInAppVideo(entry.res.title, entry.res.url, entry.color) : _openUrl(entry.res.url),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: entry.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      entry.res.type == 'youtube'
                          ? CupertinoIcons.play_rectangle_fill
                          : entry.res.type == 'sheet'
                              ? CupertinoIcons.doc_text_fill
                              : CupertinoIcons.book_fill,
                      color: entry.color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.res.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: entry.color.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                entry.trackName,
                                style: TextStyle(
                                  color: entry.color,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${entry.res.author}${entry.res.duration.isNotEmpty ? ' • ${entry.res.duration}' : ''}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.color
                                      ?.withValues(alpha: 0.72),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (entry.res.isCustom)
                    IconButton(
                      icon: const Icon(CupertinoIcons.trash, size: 18),
                      onPressed: () => widget.onRemoveResource(entry.res.id),
                    ),
                  Icon(CupertinoIcons.arrow_up_left_square,
                      color: entry.color, size: 19),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
