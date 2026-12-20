import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/youtube_engine_service.dart';
import '../theme/app_theme.dart';
import 'native_video_player_screen.dart';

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
  final YoutubeEngineService _yt = YoutubeEngineService.instance;

  YtSearchSession? _session;
  List<YtVideoItem> _ytResults = const [];
  bool _searchingYt = false;
  bool _loadingMore = false;
  bool _beginnerOrder = true;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    widget.scrollController?.addListener(_onScroll);
    _loadDefaultVideosForTrack(widget.activeTrack);
  }

  void _onScroll() {
    final ctrl = widget.scrollController;
    if (ctrl == null || !ctrl.hasClients || _loadingMore || _searchingYt) {
      return;
    }
    if (ctrl.position.pixels >= ctrl.position.maxScrollExtent - 320 &&
        (_session?.hasMore ?? false)) {
      _loadNextPage();
    }
  }

  @override
  void didUpdateWidget(covariant ResourcesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeTrack.id != widget.activeTrack.id &&
        _searchCtrl.text.trim().isEmpty) {
      _loadDefaultVideosForTrack(widget.activeTrack);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    _session?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultVideosForTrack(LearningTrack track) async {
    final q = '${track.shortName} كورس شرح من الصفر الدرس 1';
    await _runYtSearch(q);
  }

  Future<void> _runYtSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _session?.dispose();
    final session = _yt.createSearchSession(q, beginnerOrder: _beginnerOrder);
    _session = session;

    setState(() {
      _searchingYt = true;
      _loadingMore = false;
      _lastQuery = q;
      _ytResults = const [];
    });

    final items = await session.loadInitial();
    if (!mounted || _session != session) return;
    setState(() {
      _ytResults = items;
      _searchingYt = false;
    });
  }

  Future<void> _loadNextPage() async {
    final session = _session;
    if (session == null || !session.hasMore || _loadingMore) return;
    setState(() => _loadingMore = true);
    final items = await session.loadMore();
    if (!mounted || _session != session) return;
    setState(() {
      _ytResults = items;
      _loadingMore = false;
    });
  }

  void _openVideo(YtVideoItem video) {
    Haptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => NativeVideoPlayerScreen(
          title: video.title,
          urlOrQuery: _lastQuery.isNotEmpty ? _lastQuery : video.videoId,
          accent: widget.activeTrack.accentColor,
          isDark: Theme.of(context).brightness == Brightness.dark,
          initialVideo: video,
          initialQueue: _ytResults,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;

    final quickTopics = [
      'ما هي مسابقة ECPC من الصفر',
      'عادل نسيم C++ الدرس 1',
      'ICPC Assiut Newcomers Level 0',
      'كورس Python الزيرو #1',
      'كورس Flutter بالعربي الدرس 1',
      'Dynamic Programming Arabic #1',
    ];

    return CustomScrollView(
      controller: widget.scrollController,
      physics: AppTheme.smoothPhysics,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      cacheExtent: 700,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 118, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CleanCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              bidiSafe('ابحث وشاهد كل فيديوهات YouTube'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Haptics.tap();
                              setState(() => _beginnerOrder = !_beginnerOrder);
                              if (_lastQuery.isNotEmpty) {
                                _runYtSearch(_lastQuery);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _beginnerOrder
                                    ? accent.withValues(alpha: 0.16)
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.black.withValues(alpha: 0.06)),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _beginnerOrder
                                      ? accent.withValues(alpha: 0.45)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Text(
                                _beginnerOrder ? 'ترتيب #1 أولاً' : 'ترتيب يوتيوب',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _beginnerOrder ? accent : null,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GlassSearchField(
                        controller: _searchCtrl,
                        hintText: 'ابحث عن أي كورس أو درس برمجي...',
                        accent: accent,
                        showClear: _searchCtrl.text.isNotEmpty,
                        onClear: () {
                          Haptics.tap();
                          _searchCtrl.clear();
                        },
                        onSubmitted: (v) {
                          FocusScope.of(context).unfocus();
                          _runYtSearch(v);
                        },
                        onSearchPressed: () {
                          Haptics.tap();
                          FocusScope.of(context).unfocus();
                          _runYtSearch(_searchCtrl.text);
                        },
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: quickTopics.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final topic = quickTopics[idx];
                            final activeChip = _lastQuery == topic;
                            return GestureDetector(
                              onTap: () {
                                Haptics.tap();
                                _searchCtrl.text = topic;
                                _runYtSearch(topic);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: activeChip
                                      ? accent
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.07)
                                          : const Color(0xFFEFF3F9)),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: activeChip
                                        ? accent
                                        : (isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.10)
                                            : Colors.black
                                                .withValues(alpha: 0.06)),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  bidiSafe(topic),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: activeChip ? Colors.white : null,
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
                        bidiSafe(
                          _lastQuery.isEmpty
                              ? 'فيديوهات مقترحة'
                              : 'نتائج (${_ytResults.length}+): $_lastQuery',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (_searchingYt)
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (!_searchingYt && _ytResults.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 128),
            sliver: SliverToBoxAdapter(
              child: CleanCard(
                child: Column(
                  children: [
                    Icon(CupertinoIcons.play_rectangle,
                        size: 36, color: accent),
                    const SizedBox(height: 8),
                    const Text(
                      'جرب البحث عن أي درس برمجي بالأعلى',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openUrl('https://www.youtube.com'),
                      icon: const Icon(CupertinoIcons.globe, size: 16),
                      label: const Text('فتح يوتيوب خارجياً'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 128),
            sliver: SliverList.builder(
              itemCount: _ytResults.length + ((_session?.hasMore ?? false) ? 1 : 0),
              itemBuilder: (_, idx) {
                if (idx >= _ytResults.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: _loadingMore
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'جاري تحميل المزيد من فيديوهات يوتيوب...',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                              ],
                            )
                          : OutlinedButton.icon(
                              onPressed: _loadNextPage,
                              icon: const Icon(CupertinoIcons.arrow_down_circle,
                                  size: 16),
                              label: const Text('تحميل المزيد من الفيديوهات'),
                            ),
                    ),
                  );
                }

                final v = _ytResults[idx];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CleanCard(
                    padding: const EdgeInsets.all(10),
                    onTap: () => _openVideo(v),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            width: 126,
                            height: 74,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(
                                  v.thumbnailUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: Colors.black26,
                                    child: const Icon(
                                      CupertinoIcons.play_fill,
                                      color: Colors.white54,
                                    ),
                                  ),
                                ),
                                if (v.episodeNumber != null)
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.92),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '#${v.episodeNumber}',
                                        textDirection: TextDirection.ltr,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  bottom: 4,
                                  left: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.78),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      v.durationLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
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
                                bidiSafe(v.title),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.38,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                bidiSafe(v.author),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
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
