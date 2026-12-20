import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/live_api_service.dart';
import '../theme/app_theme.dart';
import 'track_detail_screen.dart';

class TracksHubScreen extends StatefulWidget {
  final ScrollController? scrollController;
  final List<LearningTrack> tracks;
  final Set<String> myTrackIds;
  final LearningTrack activeTrack;
  final Set<String> completedLessons;
  final int streak;
  final bool examMode;
  final bool isDark;
  final Map<String, List<TrackResource>> customResourcesByTrack;
  final Map<String, List<String>> syncedTopicsByTrack;
  final List<LiveContest> upcomingContests;
  final List<LiveRoadmapMeta> liveCatalog;
  final ValueChanged<String> onSelectTrack;
  final ValueChanged<String> onToggleMyTrack;
  final Future<void> Function(LiveRoadmapMeta) onAddLiveRoadmap;
  final ValueChanged<String> onToggleLesson;
  final ValueChanged<TrackLesson> onAskAiAboutLesson;

  const TracksHubScreen({
    super.key,
    this.scrollController,
    required this.tracks,
    required this.myTrackIds,
    required this.activeTrack,
    required this.completedLessons,
    required this.streak,
    required this.examMode,
    required this.isDark,
    required this.customResourcesByTrack,
    required this.syncedTopicsByTrack,
    required this.upcomingContests,
    required this.liveCatalog,
    required this.onSelectTrack,
    required this.onToggleMyTrack,
    required this.onAddLiveRoadmap,
    required this.onToggleLesson,
    required this.onAskAiAboutLesson,
  });

  @override
  State<TracksHubScreen> createState() => _TracksHubScreenState();
}

class _TracksHubScreenState extends State<TracksHubScreen> {
  String _category = 'all'; // all, mine, competitive, language, web
  bool _addingLive = false;

  void _openTrackPage(LearningTrack track) {
    Haptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => TrackDetailScreen(
          track: track,
          isActiveTrack: track.id == widget.activeTrack.id,
          isDark: widget.isDark,
          completedLessons: widget.completedLessons,
          customResources: widget.customResourcesByTrack[track.id] ?? const [],
          syncedTopics: widget.syncedTopicsByTrack[track.id] ?? const [],
          onSetActive: () => widget.onSelectTrack(track.id),
          onToggleLesson: widget.onToggleLesson,
          onAskAiAboutLesson: (lesson) {
            Navigator.of(context).pop();
            widget.onAskAiAboutLesson(lesson);
          },
        ),
      ),
    );
  }

  Future<void> _openContestUrl(String url) async {
    Haptics.light();
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _showLiveCatalogSheet() {
    Haptics.light();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    String query = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = widget.liveCatalog.where((m) {
              if (query.trim().isEmpty) return true;
              final q = query.toLowerCase();
              return m.title.toLowerCase().contains(q) ||
                  m.slug.toLowerCase().contains(q) ||
                  m.description.contains(query);
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.80,
              minChildSize: 0.55,
              maxChildSize: 0.94,
              builder: (_, scrollCtrl) => Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'إضافة مسار حي من roadmap.sh API',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'اختر أي مسار عالمي ليتم جلب خريطته ودروسه مباشرة وإضافته إلى "مساراتي".',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          onChanged: (v) => setSheetState(() => query = v),
                          decoration: InputDecoration(
                            hintText: 'ابحث مثل: backend, devops, cyber, rust...',
                            prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      physics: AppTheme.smoothPhysics,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final meta = filtered[idx];
                        final alreadyAdded = widget.tracks
                            .any((t) => t.id == 'live_${meta.slug}');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CleanCard(
                            padding: const EdgeInsets.all(14),
                            onTap: _addingLive
                                ? null
                                : () async {
                                    Haptics.medium();
                                    setState(() => _addingLive = true);
                                    Navigator.of(ctx).pop();
                                    await widget.onAddLiveRoadmap(meta);
                                    if (mounted) {
                                      setState(() {
                                        _addingLive = false;
                                        _category = 'mine';
                                      });
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'تم إضافة مسار "${meta.title}" المباشر إلى مساراتي',
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    CupertinoIcons.globe,
                                    size: 20,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        meta.title,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        meta.description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.4,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  alreadyAdded
                                      ? CupertinoIcons.check_mark_circled_solid
                                      : CupertinoIcons.add_circled_solid,
                                  color: accent,
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = widget.activeTrack;
    final activeLessons = active.allLessons;
    final activeDone = activeLessons
        .where((l) => widget.completedLessons.contains(l.id))
        .length;
    final activeProgress =
        activeLessons.isEmpty ? 0.0 : activeDone / activeLessons.length;
    final nextLesson = activeLessons.cast<TrackLesson?>().firstWhere(
          (l) => l != null && !widget.completedLessons.contains(l.id),
          orElse: () => null,
        );

    final filteredTracks = switch (_category) {
      'mine' =>
        widget.tracks.where((t) => widget.myTrackIds.contains(t.id)).toList(),
      'all' => widget.tracks,
      _ => widget.tracks.where((t) => t.category == _category).toList(),
    };

    final myCount =
        widget.tracks.where((t) => widget.myTrackIds.contains(t.id)).length;
    final compCount =
        widget.tracks.where((t) => t.category == 'competitive').length;
    final langCount =
        widget.tracks.where((t) => t.category == 'language').length;
    final webCount = widget.tracks.where((t) => t.category == 'web').length;

    return CustomScrollView(
      controller: widget.scrollController,
      physics: AppTheme.smoothPhysics,
      cacheExtent: 700,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 116, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_addingLive)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: active.accentColor,
                    ),
                  ),

                // Active Track Hero Card
                CleanCard(
                  borderColor: active.accentColor.withValues(alpha: 0.45),
                  onTap: () => _openTrackPage(active),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  active.accentColor,
                                  active.secondaryColor
                                ],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(active.iconData,
                                color: Colors.white, size: 23),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: active.accentColor
                                            .withValues(alpha: 0.16),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'مسارك النشط',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: active.accentColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.amber
                                            .withValues(alpha: 0.16),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(CupertinoIcons.flame_fill,
                                              size: 11, color: Colors.amber),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${widget.streak} يوم',
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.amber,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  active.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            CupertinoIcons.chevron_left,
                            size: 18,
                            color: active.accentColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        active.tagline,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.48,
                          color: isDark ? Colors.white70 : Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'التقدم: $activeDone من ${activeLessons.length} درس',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${(activeProgress * 100).round()}%',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: active.accentColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: activeProgress,
                          minHeight: 7,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.07),
                          valueColor: AlwaysStoppedAnimation(active.accentColor),
                        ),
                      ),
                      if (nextLesson != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: active.accentColor.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(CupertinoIcons.play_circle_fill,
                                  size: 17, color: active.accentColor),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'التالي: ${nextLesson.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                widget.examMode ? '20 د' : nextLesson.duration,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: active.accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Live Upcoming Codeforces Contests Strip (Real API)
                if (widget.upcomingContests.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  CleanCard(
                    padding: const EdgeInsets.all(14),
                    borderColor: const Color(0xFF10B981).withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            const Text(
                              'المسابقات القادمة مباشرة (Codeforces API)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...widget.upcomingContests.take(2).map(
                              (c) => InkWell(
                                onTap: () => _openContestUrl(c.url),
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          c.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981)
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          c.countdownLabel,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF10B981),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // Header + Live Catalog Button
                Row(
                  children: [
                    Text(
                      'المسارات (${widget.tracks.length})',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _showLiveCatalogSheet,
                      icon: Icon(
                        CupertinoIcons.add_circled_solid,
                        size: 16,
                        color: active.accentColor,
                      ),
                      label: Text(
                        'مسارات حية (API)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: active.accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Filter Pills including "مساراتي"
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _FilterChipPill(
                        label: 'الكل (${widget.tracks.length})',
                        selected: _category == 'all',
                        accent: active.accentColor,
                        onTap: () {
                          Haptics.tap();
                          setState(() => _category = 'all');
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: 'مساراتي ($myCount)',
                        selected: _category == 'mine',
                        accent: active.accentColor,
                        onTap: () {
                          Haptics.tap();
                          setState(() => _category = 'mine');
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: 'المسابقات ($compCount)',
                        selected: _category == 'competitive',
                        accent: active.accentColor,
                        onTap: () {
                          Haptics.tap();
                          setState(() => _category = 'competitive');
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: 'لغات و AI ($langCount)',
                        selected: _category == 'language',
                        accent: active.accentColor,
                        onTap: () {
                          Haptics.tap();
                          setState(() => _category = 'language');
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChipPill(
                        label: 'ويب وموبايل ($webCount)',
                        selected: _category == 'web',
                        accent: active.accentColor,
                        onTap: () {
                          Haptics.tap();
                          setState(() => _category = 'web');
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Lazy 120Hz SliverList for Track Cards
        if (filteredTracks.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
            sliver: SliverToBoxAdapter(
              child: CleanCard(
                child: Column(
                  children: [
                    Icon(CupertinoIcons.bookmark,
                        size: 34, color: active.accentColor),
                    const SizedBox(height: 10),
                    const Text(
                      'لا توجد مسارات محفوظة في "مساراتي" بعد',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'اضغط على أيقونة الحفظ في أي مسار أو أضف مساراً حياً من roadmap.sh.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 128),
            sliver: SliverList.builder(
              itemCount: filteredTracks.length,
              itemBuilder: (context, index) {
                final track = filteredTracks[index];
                final total = track.allLessons.length;
                final done = track.allLessons
                    .where((l) => widget.completedLessons.contains(l.id))
                    .length;
                final ratio = total == 0 ? 0.0 : done / total;
                final isCurrent = track.id == active.id;
                final isSaved = widget.myTrackIds.contains(track.id);
                final liveTopicsCount =
                    widget.syncedTopicsByTrack[track.id]?.length ?? 0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CleanCard(
                    borderColor: isCurrent
                        ? track.accentColor.withValues(alpha: 0.55)
                        : null,
                    onTap: () => _openTrackPage(track),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    track.accentColor,
                                    track.secondaryColor
                                  ],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(track.iconData,
                                  color: Colors.white, size: 21),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${track.level} • ${track.durationWeeks}'
                                    '${liveTopicsCount > 0 ? " • $liveTopicsCount موضوع حي" : ""}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? Colors.white60
                                          : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                Haptics.tap();
                                widget.onToggleMyTrack(track.id);
                              },
                              tooltip: isSaved
                                  ? 'إزالة من مساراتي'
                                  : 'حفظ في مساراتي',
                              icon: Icon(
                                isSaved
                                    ? CupertinoIcons.bookmark_fill
                                    : CupertinoIcons.bookmark,
                                size: 20,
                                color: isSaved
                                    ? track.accentColor
                                    : (isDark
                                        ? Colors.white38
                                        : Colors.black38),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          track.overview.isNotEmpty
                              ? track.overview
                              : track.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.8,
                            height: 1.48,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 6,
                                  backgroundColor: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.07),
                                  valueColor:
                                      AlwaysStoppedAnimation(track.accentColor),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$done/$total درس',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: track.accentColor,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              CupertinoIcons.chevron_left,
                              size: 15,
                              color: isDark ? Colors.white54 : Colors.black45,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? accent
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.85)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accent
                : (isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.07)),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? Colors.white
                : (isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
    );
  }
}
