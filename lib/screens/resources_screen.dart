import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/youtube_engine_service.dart';
import '../theme/app_theme.dart';
import 'native_video_player_screen.dart';
import 'pdf_guide_screen.dart';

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
  final TextEditingController _searchCtrl = TextEditingController();
  final YoutubeEngineService _ytEngine = YoutubeEngineService();

  // 0 = فيديوهات كثيرة, 1 = قوائم تشغيل كاملة (Playlists)
  int _mode = 0;

  YtSearchSession? _session;
  List<YtVideoItem> _ytResults = const [];
  List<YtPlaylistItem> _playlists = const [];
  bool _searchingYt = false;
  bool _loadingMore = false;
  bool _searchingPlaylists = false;
  String _activeQuery = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    widget.scrollController?.addListener(_onScroll);
    _runSearchForCurrentMode(
        '${widget.activeTrack.name} كورس شرح عربي من الصفر');
  }

  void _onScroll() {
    if (_mode != 0) return;
    final ctrl = widget.scrollController;
    if (ctrl == null || !ctrl.hasClients || _loadingMore || _searchingYt) {
      return;
    }
    if (ctrl.position.pixels >= ctrl.position.maxScrollExtent - 460) {
      _loadMoreVideos();
    }
  }

  @override
  void didUpdateWidget(covariant ResourcesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeTrack.id != widget.activeTrack.id &&
        _searchCtrl.text.trim().isEmpty) {
      _runSearchForCurrentMode(
          '${widget.activeTrack.name} كورس شرح عربي من الصفر');
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    _session?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearchForCurrentMode(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    if (_mode == 0) {
      await _runYtSearch(q);
    } else {
      await _runPlaylistSearch(q);
    }
  }

  Future<void> _runYtSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _session?.dispose();
    _session = _ytEngine.startSearch(q, beginnerOrder: true);
    setState(() {
      _searchingYt = true;
      _loadingMore = false;
      _activeQuery = q;
    });
    final list = await _session!.loadInitial();
    if (!mounted) return;
    setState(() {
      _ytResults = list;
      _searchingYt = false;
    });
  }

  Future<void> _runPlaylistSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    setState(() {
      _searchingPlaylists = true;
      _activeQuery = q;
    });
    final list = await _ytEngine.searchPlaylists(q, limit: 28);
    if (!mounted) return;
    setState(() {
      _playlists = list;
      _searchingPlaylists = false;
    });
  }

  Future<void> _loadMoreVideos() async {
    final session = _session;
    if (session == null || !session.hasMore || _loadingMore) return;
    setState(() => _loadingMore = true);
    final updated = await session.loadMore();
    if (!mounted) return;
    setState(() {
      _ytResults = updated;
      _loadingMore = false;
    });
  }

  void _openVideo(YtVideoItem video, List<YtVideoItem> queue) {
    Haptics.light();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NativeVideoPlayerScreen(
          title: video.title,
          urlOrQuery: 'https://www.youtube.com/watch?v=${video.videoId}',
          accent: widget.activeTrack.accentColor,
          isDark: isDark,
          initialVideo: video,
          initialQueue: queue,
        ),
      ),
    );
  }

  Future<void> _openPlaylistSheet(YtPlaylistItem playlist) async {
    Haptics.light();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PlaylistEpisodesSheet(
        playlist: playlist,
        ytEngine: _ytEngine,
        accent: accent,
        isDark: isDark,
        onPlayEpisode: (video, allEpisodes) {
          Navigator.of(ctx).pop();
          _openVideo(video, allEpisodes);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final quickTopics = [
      '${widget.activeTrack.name} كورس كامل من الصفر',
      'C++ Assiut Newcomers Sheet',
      'ECPC ACPC شرح من الصفر',
      'Flutter كورس كامل عربي',
      'Python للمبتدئين كامل',
      'Algorithms & Data Structures عربي',
      'Dynamic Programming Arabic',
      'SQL كورس كامل',
    ];

    return CustomScrollView(
      controller: widget.scrollController,
      physics: AppTheme.smoothPhysics,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 108, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Comprehensive PDF Guide Banner
                GestureDetector(
                  onTap: () {
                    Haptics.light();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PdfGuideScreen(
                          accent: accent,
                          isDark: isDark,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          accent,
                          const Color(0xFF0284C7),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            CupertinoIcons.doc_richtext,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bidiSafe('دليل مسار كود الشامل (PDF)'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                bidiSafe(
                                    'خريطة ECPC 2027 • قوالب C++ • Big-O • تكتيك المسابقة'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          CupertinoIcons.chevron_back,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Mode Switcher: Videos vs Full Playlists
                GlassSurface(
                  padding: const EdgeInsets.all(5),
                  borderRadius: 18,
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModeTab(
                          label: 'فيديوهات كثيرة (${_ytResults.length})',
                          icon: CupertinoIcons.play_rectangle_fill,
                          selected: _mode == 0,
                          accent: accent,
                          onTap: () {
                            if (_mode == 0) return;
                            Haptics.tap();
                            setState(() => _mode = 0);
                            if (_ytResults.isEmpty) {
                              _runYtSearch(_activeQuery.isNotEmpty
                                  ? _activeQuery
                                  : '${widget.activeTrack.name} كورس شرح عربي من الصفر');
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ModeTab(
                          label: 'قوائم تشغيل (Playlists)',
                          icon: CupertinoIcons.list_bullet_below_rectangle,
                          selected: _mode == 1,
                          accent: accent,
                          onTap: () {
                            if (_mode == 1) return;
                            Haptics.tap();
                            setState(() => _mode = 1);
                            if (_playlists.isEmpty) {
                              _runPlaylistSearch(_activeQuery.isNotEmpty
                                  ? _activeQuery
                                  : '${widget.activeTrack.name} كورس كامل');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Search Card
                GlassSurface(
                  padding: const EdgeInsets.all(14),
                  borderRadius: 22,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: GlassSearchField(
                              controller: _searchCtrl,
                              hintText: _mode == 0
                                  ? 'ابحث عن أي فيديو أو كورس...'
                                  : 'ابحث عن قائمة تشغيل (Playlist) كاملة...',
                              showClear: _searchCtrl.text.isNotEmpty,
                              onClear: () {
                                _searchCtrl.clear();
                                FocusScope.of(context).unfocus();
                              },
                              onSubmitted: (v) {
                                FocusScope.of(context).unfocus();
                                _runSearchForCurrentMode(v);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              _runSearchForCurrentMode(_searchCtrl.text);
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                            child: const Text(
                              'بحث',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: AppTheme.smoothPhysics,
                          itemCount: quickTopics.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final topic = quickTopics[idx];
                            return GestureDetector(
                              onTap: () {
                                Haptics.tap();
                                _searchCtrl.text = topic;
                                _runSearchForCurrentMode(topic);
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : accent.withValues(alpha: 0.09),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Text(
                                  bidiSafe(topic),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        bidiSafe(_mode == 0
                            ? 'نتائج الفيديوهات: $_activeQuery'
                            : 'قوائم التشغيل الكاملة: $_activeQuery'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                    ),
                    if (_searchingYt || _searchingPlaylists)
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // MODE 0: VIDEOS LIST
        if (_mode == 0) ...[
          if (!_searchingYt && _ytResults.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Center(
                  child: Text(
                    'لم يتم العثور على فيديوهات — جرّب كلمة بحث أخرى.',
                    style: TextStyle(color: muted, fontSize: 13.5),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.separated(
                itemCount: _ytResults.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final video = _ytResults[index];
                  return _VideoCard(
                    video: video,
                    accent: accent,
                    isDark: isDark,
                    onTap: () => _openVideo(video, _ytResults),
                  );
                },
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              child: _loadingMore
                  ? const Center(child: CircularProgressIndicator())
                  : (_session != null && _session!.hasMore
                      ? Center(
                          child: OutlinedButton.icon(
                            onPressed: _loadMoreVideos,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: accent,
                              side: BorderSide(
                                  color: accent.withValues(alpha: 0.45)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            icon: const Icon(CupertinoIcons.refresh, size: 16),
                            label: const Text(
                              'تحميل المزيد من الفيديوهات',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        )
                      : const SizedBox.shrink()),
            ),
          ),
        ]
        // MODE 1: FULL PLAYLISTS LIST
        else ...[
          if (!_searchingPlaylists && _playlists.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Center(
                  child: Text(
                    'لم يتم العثور على قوائم تشغيل — جرّب البحث باسم الكورس أو اللغة.',
                    style: TextStyle(color: muted, fontSize: 13.5),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.separated(
                itemCount: _playlists.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final pl = _playlists[index];
                  return _PlaylistCard(
                    playlist: pl,
                    accent: accent,
                    isDark: isDark,
                    onTap: () => _openPlaylistSheet(pl),
                  );
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.icon,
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
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                bidiSafe(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF334155)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoCard extends StatelessWidget {
  final YtVideoItem video;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  const _VideoCard({
    required this.video,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return GestureDetector(
      onTap: onTap,
      child: GlassSurface(
        padding: const EdgeInsets.all(11),
        borderRadius: 20,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 128,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      video.thumbnailUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: accent.withValues(alpha: 0.15),
                        child: Icon(CupertinoIcons.play_fill, color: accent),
                      ),
                    ),
                    Positioned(
                      bottom: 5,
                      left: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          video.durationLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (video.episodeNumber != null)
                      Positioned(
                        top: 5,
                        right: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#${video.episodeNumber}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bidiSafe(video.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    bidiSafe(video.author),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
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

class _PlaylistCard extends StatelessWidget {
  final YtPlaylistItem playlist;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  const _PlaylistCard({
    required this.playlist,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return GestureDetector(
      onTap: onTap,
      child: GlassSurface(
        padding: const EdgeInsets.all(11),
        borderRadius: 20,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 132,
                height: 80,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (playlist.thumbnailUrl.isNotEmpty)
                      Image.network(
                        playlist.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: accent.withValues(alpha: 0.16),
                          child: Icon(
                              CupertinoIcons.list_bullet_below_rectangle,
                              color: accent),
                        ),
                      )
                    else
                      Container(
                        color: accent.withValues(alpha: 0.16),
                        child: Icon(CupertinoIcons.list_bullet_below_rectangle,
                            color: accent),
                      ),
                    Positioned(
                      bottom: 5,
                      left: 5,
                      right: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              CupertinoIcons.list_bullet,
                              size: 11,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                bidiSafe(playlist.videoCountLabel),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      'قائمة تشغيل كاملة',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    bidiSafe(playlist.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    bidiSafe(playlist.author),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted),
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

class _PlaylistEpisodesSheet extends StatefulWidget {
  final YtPlaylistItem playlist;
  final YoutubeEngineService ytEngine;
  final Color accent;
  final bool isDark;
  final void Function(YtVideoItem, List<YtVideoItem>) onPlayEpisode;

  const _PlaylistEpisodesSheet({
    required this.playlist,
    required this.ytEngine,
    required this.accent,
    required this.isDark,
    required this.onPlayEpisode,
  });

  @override
  State<_PlaylistEpisodesSheet> createState() => _PlaylistEpisodesSheetState();
}

class _PlaylistEpisodesSheetState extends State<_PlaylistEpisodesSheet> {
  List<YtVideoItem> _episodes = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.ytEngine
        .fetchPlaylistVideos(widget.playlist.playlistId, maxVideos: 100);
    if (!mounted) return;
    setState(() {
      _episodes = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted =
        widget.isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: widget.isDark
            ? const Color(0xFF0F172A)
            : const Color(0xFFF4F8FB),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4.5,
            decoration: BoxDecoration(
              color: muted.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  bidiSafe(widget.playlist.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  bidiSafe(
                      '${widget.playlist.author} • ${_loading ? 'جاري جلب الحلقات...' : '${_episodes.length} حلقة مرتبة'}'),
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                if (!_loading && _episodes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () =>
                        widget.onPlayEpisode(_episodes.first, _episodes),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(CupertinoIcons.play_fill, size: 17),
                    label: Text(
                      'تشغيل الكورس كامل من الحلقة #1 (${_episodes.length} فيديو)',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : (_episodes.isEmpty
                    ? Center(
                        child: Text(
                          'تعذر تحميل حلقات القائمة حالياً.',
                          style: TextStyle(color: muted),
                        ),
                      )
                    : ListView.separated(
                        physics: AppTheme.smoothPhysics,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        itemCount: _episodes.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final ep = _episodes[idx];
                          return GestureDetector(
                            onTap: () => widget.onPlayEpisode(ep, _episodes),
                            child: GlassSurface(
                              padding: const EdgeInsets.all(10),
                              borderRadius: 16,
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color:
                                          widget.accent.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '#${idx + 1}',
                                      style: TextStyle(
                                        color: widget.accent,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          bidiSafe(ep.title),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: fg,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          ep.durationLabel,
                                          style: TextStyle(
                                              fontSize: 11, color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    CupertinoIcons.play_circle_fill,
                                    color: widget.accent,
                                    size: 24,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      )),
          ),
        ],
      ),
    );
  }
}
