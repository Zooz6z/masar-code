import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../services/haptics_service.dart';
import '../services/youtube_engine_service.dart';
import '../theme/app_theme.dart';

/// 100% Native Android ExoPlayer with Custom iPhone iOS 27 Liquid Glass HUD.
/// - ZERO YouTube WebView, ZERO YouTube Logo, ZERO YouTube UI
/// - Direct multi-quality streams (Auto HD, 1080p, 720p, 480p, 360p)
/// - Live Quality Switcher (resumes at exact timestamp), Speed Picker (0.5x - 2.0x),
///   Double-tap -10s/+10s, Mute, Fullscreen Landscape, and Infinite-Scroll Up Next Queue.
class NativeVideoPlayerScreen extends StatefulWidget {
  final String title;
  final String urlOrQuery;
  final Color accent;
  final bool isDark;
  final YtVideoItem? initialVideo;
  final List<YtVideoItem> initialQueue;

  const NativeVideoPlayerScreen({
    super.key,
    required this.title,
    required this.urlOrQuery,
    required this.accent,
    required this.isDark,
    this.initialVideo,
    this.initialQueue = const [],
  });

  @override
  State<NativeVideoPlayerScreen> createState() =>
      _NativeVideoPlayerScreenState();
}

class _NativeVideoPlayerScreenState extends State<NativeVideoPlayerScreen> {
  final YoutubeEngineService _yt = YoutubeEngineService.instance;
  final ScrollController _queueScrollCtrl = ScrollController();

  VideoPlayerController? _videoCtrl;
  List<YtQualityOption> _qualities = const [];
  YtQualityOption? _activeQuality;

  bool _isPlaying = false;
  bool _isBuffering = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isDraggingSlider = false;
  double _dragSliderMs = 0;

  YtSearchSession? _searchSession;
  List<YtVideoItem> _queue = const [];
  YtVideoItem? _currentVideo;
  double _speed = 1.0;
  bool _muted = false;
  bool _isFullscreen = false;
  bool _loadingVideo = true;
  bool _loadingQueue = true;
  bool _loadingMoreQueue = false;
  bool _showControls = true;
  String? _errorMsg;
  String? _seekFlashLabel;
  Timer? _hideControlsTimer;
  Timer? _seekFlashTimer;

  @override
  void initState() {
    super.initState();
    _queueScrollCtrl.addListener(_onQueueScroll);
    _bootstrapPlayer();
  }

  void _onQueueScroll() {
    if (!_queueScrollCtrl.hasClients || _loadingMoreQueue) return;
    final pos = _queueScrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 260 &&
        (_searchSession?.hasMore ?? false)) {
      _loadMoreQueue();
    }
  }

  Future<void> _loadMoreQueue() async {
    final session = _searchSession;
    if (session == null || !session.hasMore || _loadingMoreQueue) return;
    setState(() => _loadingMoreQueue = true);
    final updated = await session.loadMore();
    if (!mounted) return;
    setState(() {
      _queue = updated;
      _loadingMoreQueue = false;
    });
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _seekFlashTimer?.cancel();
    _queueScrollCtrl.dispose();
    _searchSession?.dispose();
    _videoCtrl?.removeListener(_onExoTick);
    _videoCtrl?.dispose();
    if (_isFullscreen) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  Future<void> _bootstrapPlayer() async {
    final q = _yt.extractSearchQuery(widget.urlOrQuery, widget.title);
    _searchSession = _yt.createSearchSession(q, beginnerOrder: true);

    if (widget.initialVideo != null) {
      setState(() {
        _currentVideo = widget.initialVideo;
        _queue = widget.initialQueue;
        _loadingQueue = widget.initialQueue.isEmpty;
      });
      unawaited(_playVideo(widget.initialVideo!));
      if (widget.initialQueue.isEmpty) {
        final related = await _searchSession!.loadInitial();
        if (mounted) {
          setState(() {
            _queue = related;
            _loadingQueue = false;
          });
        }
      }
      return;
    }

    final directId = _yt.extractVideoId(widget.urlOrQuery);
    if (directId != null) {
      final info = await _yt.getVideoDetails(directId);
      final item = info ??
          YtVideoItem(
            videoId: directId,
            title: widget.title,
            author: 'YouTube',
            duration: null,
            thumbnailUrl: 'https://img.youtube.com/vi/$directId/hqdefault.jpg',
          );
      if (!mounted) return;
      setState(() {
        _currentVideo = item;
        _loadingQueue = false;
      });
      await _playVideo(item);
      return;
    }

    final results = await _searchSession!.loadInitial();
    if (!mounted) return;
    setState(() {
      _queue = results;
      _loadingQueue = false;
    });

    if (results.isNotEmpty) {
      await _playVideo(results.first);
    } else {
      setState(() {
        _loadingVideo = false;
        _errorMsg = 'لم يتم العثور على فيديوهات، تأكد من اتصال الإنترنت.';
      });
    }
  }

  Future<void> _playVideo(YtVideoItem video) async {
    _hideControlsTimer?.cancel();
    await _disposeCurrentController();

    if (!mounted) return;
    setState(() {
      _currentVideo = video;
      _qualities = const [];
      _activeQuality = null;
      _loadingVideo = true;
      _errorMsg = null;
      _isPlaying = false;
      _isBuffering = true;
      _position = Duration.zero;
      _duration = video.duration ?? Duration.zero;
      _showControls = true;
    });

    final resolved = await _yt.resolveAllStreams(video.videoId);
    if (!mounted) return;

    if (resolved.isEmpty) {
      setState(() {
        _loadingVideo = false;
        _isBuffering = false;
        _errorMsg = 'تعذر استخراج البث المباشر لهذا الفيديو، اضغط إعادة المحاولة.';
      });
      return;
    }

    setState(() => _qualities = resolved.qualities);

    // Try qualities in order (Auto HD / 720p / 480p / 360p) until ExoPlayer initializes cleanly!
    for (final q in resolved.qualities) {
      final ok = await _initExoWithQuality(q, startAt: Duration.zero);
      if (ok) return;
    }

    if (mounted) {
      setState(() {
        _loadingVideo = false;
        _isBuffering = false;
        _errorMsg = 'تعذر تشغيل البث، اضغط إعادة المحاولة أو اختر فيديو آخر.';
      });
    }
  }

  Future<void> _disposeCurrentController() async {
    final oldCtrl = _videoCtrl;
    _videoCtrl = null;
    if (oldCtrl != null) {
      oldCtrl.removeListener(_onExoTick);
      try {
        await oldCtrl.pause();
        await oldCtrl.dispose();
      } catch (_) {}
    }
  }

  Future<bool> _initExoWithQuality(
    YtQualityOption quality, {
    required Duration startAt,
  }) async {
    await _disposeCurrentController();
    if (!mounted) return false;

    try {
      final ctrl = VideoPlayerController.networkUrl(
        Uri.parse(quality.url),
        httpHeaders: quality.headers,
      );
      await ctrl.initialize().timeout(const Duration(seconds: 7));
      if (!mounted) {
        await ctrl.dispose();
        return false;
      }
      if (startAt > Duration.zero) {
        await ctrl.seekTo(startAt);
      }
      await ctrl.setPlaybackSpeed(_speed);
      await ctrl.setVolume(_muted ? 0.0 : 1.0);
      await ctrl.play();
      ctrl.addListener(_onExoTick);
      setState(() {
        _videoCtrl = ctrl;
        _activeQuality = quality;
        _loadingVideo = false;
        _isBuffering = false;
        _isPlaying = true;
        _errorMsg = null;
        _duration = ctrl.value.duration;
      });
      _scheduleAutoHide();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _switchQuality(YtQualityOption q) async {
    if (_activeQuality?.url == q.url) return;
    Haptics.medium();
    final resumePos = _position;
    setState(() {
      _isBuffering = true;
      _activeQuality = q;
    });
    final ok = await _initExoWithQuality(q, startAt: resumePos);
    if (!ok && mounted) {
      setState(() => _isBuffering = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر التبديل إلى جودة ${q.label}، جرّب جودة أخرى.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showQualitySheet() {
    if (_qualities.isEmpty) return;
    Haptics.tap();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'اختر جودة الفيديو',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ..._qualities.map((q) {
                final selected = _activeQuality?.label == q.label;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(
                    selected
                        ? CupertinoIcons.check_mark_circled_solid
                        : CupertinoIcons.film,
                    color: selected ? widget.accent : null,
                  ),
                  title: Text(
                    q.label,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? widget.accent : null,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _switchQuality(q);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _showSpeedSheet() {
    Haptics.tap();
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'سرعة التشغيل',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: speeds.map((sp) {
                  final selected = _speed == sp;
                  return ChoiceChip(
                    label: Text('${sp}x', textDirection: TextDirection.ltr),
                    selected: selected,
                    selectedColor: widget.accent.withValues(alpha: 0.22),
                    onSelected: (_) async {
                      Navigator.of(ctx).pop();
                      Haptics.tap();
                      setState(() => _speed = sp);
                      await _videoCtrl?.setPlaybackSpeed(sp);
                      _scheduleAutoHide();
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onExoTick() {
    final c = _videoCtrl;
    if (!mounted || c == null) return;
    final val = c.value;
    setState(() {
      if (!_isDraggingSlider) _position = val.position;
      _duration = val.duration;
      _isPlaying = val.isPlaying;
      _isBuffering = val.isBuffering;
    });
  }

  void _scheduleAutoHide() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _isPlaying && !_isDraggingSlider) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleAutoHide();
  }

  Future<void> _togglePlayPause() async {
    final c = _videoCtrl;
    if (c == null || !c.value.isInitialized) return;
    Haptics.tap();
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      await c.play();
      _scheduleAutoHide();
    }
    if (mounted) setState(() {});
  }

  Future<void> _seekTo(Duration target) async {
    final maxDur = _duration.inMilliseconds > 0
        ? _duration
        : const Duration(hours: 10);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > maxDur ? maxDur : target);
    setState(() => _position = clamped);
    await _videoCtrl?.seekTo(clamped);
    _scheduleAutoHide();
  }

  Future<void> _seekRelative(int seconds) async {
    Haptics.light();
    _seekFlashTimer?.cancel();
    setState(() {
      _seekFlashLabel = seconds > 0 ? '+${seconds}s' : '${seconds}s';
    });
    _seekFlashTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekFlashLabel = null);
    });
    await _seekTo(_position + Duration(seconds: seconds));
  }

  Future<void> _toggleMute() async {
    Haptics.tap();
    setState(() => _muted = !_muted);
    await _videoCtrl?.setVolume(_muted ? 0.0 : 1.0);
    _scheduleAutoHide();
  }

  Future<void> _toggleFullscreen() async {
    Haptics.medium();
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _openInYoutubeApp() async {
    final id = _currentVideo?.videoId;
    final url = id != null
        ? 'https://www.youtube.com/watch?v=$id'
        : widget.urlOrQuery;
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _glassPill({
    required Widget child,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    double radius = 999,
    VoidCallback? onTap,
  }) {
    final body = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.44),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 0.9,
            ),
          ),
          child: child,
        ),
      ),
    );
    return onTap == null ? body : GestureDetector(onTap: onTap, child: body);
  }

  Widget _glassCircle({
    required Widget child,
    required double size,
    required VoidCallback onTap,
    Color? tint,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (tint ?? Colors.black)
                  .withValues(alpha: tint != null ? 0.65 : 0.44),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.28),
                width: 1.0,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerSurface() {
    if (_loadingVideo) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: widget.accent),
            const SizedBox(height: 10),
            const Text(
              'جاري تشغيل البث المباشر...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final ctrl = _videoCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.wifi_exclamationmark,
                color: Colors.amber, size: 30),
            const SizedBox(height: 8),
            Text(
              _errorMsg ?? 'تعذر تشغيل الفيديو.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            if (_currentVideo != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: widget.accent),
                onPressed: () => _playVideo(_currentVideo!),
                icon: const Icon(CupertinoIcons.refresh, size: 16),
                label: const Text('إعادة المحاولة'),
              ),
          ],
        ),
      );
    }

    final durMs = _duration.inMilliseconds.clamp(1, 999999999);
    final posMs = _isDraggingSlider
        ? _dragSliderMs.round().clamp(0, durMs)
        : _position.inMilliseconds.clamp(0, durMs);
    final ar = ctrl.value.aspectRatio;

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: ar > 0 ? ar : 16 / 9,
              child: VideoPlayer(ctrl),
            ),
          ),

          // iPhone-style tap & double-tap gesture zones
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _toggleControls,
                  onDoubleTap: () => _seekRelative(-10),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _toggleControls,
                  onDoubleTap: () => _seekRelative(10),
                ),
              ),
            ],
          ),

          if (_isBuffering)
            Center(
              child: _glassCircle(
                size: 52,
                onTap: () {},
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: widget.accent,
                  ),
                ),
              ),
            ),

          if (_seekFlashLabel != null)
            Center(
              child: _glassPill(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  _seekFlashLabel!,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

          // Custom iPhone iOS 27 Liquid Glass HUD (Zero YouTube Logo!)
          AnimatedOpacity(
            opacity: _showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.52),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.68),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top Floating Glass Pills: Quality Picker + Speed Picker + Mute
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: Row(
                        children: [
                          if (_isFullscreen) ...[
                            _glassCircle(
                              size: 36,
                              onTap: _toggleFullscreen,
                              child: const Icon(CupertinoIcons.chevron_right,
                                  color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 8),
                          ],
                          _glassPill(
                            onTap: _showQualitySheet,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: widget.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _activeQuality?.label ?? 'HD',
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(CupertinoIcons.chevron_down,
                                    color: Colors.white70, size: 12),
                              ],
                            ),
                          ),
                          const Spacer(),
                          _glassPill(
                            onTap: _showSpeedSheet,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5),
                            child: Text(
                              '${_speed}x',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _glassCircle(
                            size: 34,
                            onTap: _toggleMute,
                            child: Icon(
                              _muted
                                  ? CupertinoIcons.volume_off
                                  : CupertinoIcons.volume_up,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Center Frosted Glass Orbs
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _glassCircle(
                            size: 44,
                            onTap: () => _seekRelative(-10),
                            child: const Icon(CupertinoIcons.gobackward_10,
                                color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 24),
                          _glassCircle(
                            size: 58,
                            tint: widget.accent,
                            onTap: _togglePlayPause,
                            child: Icon(
                              _isPlaying
                                  ? CupertinoIcons.pause_fill
                                  : CupertinoIcons.play_fill,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 24),
                          _glassCircle(
                            size: 44,
                            onTap: () => _seekRelative(10),
                            child: const Icon(CupertinoIcons.goforward_10,
                                color: Colors.white, size: 22),
                          ),
                        ],
                      ),
                    ),

                    // Bottom Floating Liquid Glass Scrubber Capsule
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: _glassPill(
                          radius: 22,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 3),
                          child: Row(
                            children: [
                              Text(
                                _fmt(Duration(milliseconds: posMs)),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3.5,
                                    overlayShape: const RoundSliderOverlayShape(
                                        overlayRadius: 12),
                                    thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6),
                                  ),
                                  child: Slider(
                                    value: posMs.toDouble(),
                                    min: 0,
                                    max: durMs.toDouble(),
                                    activeColor: Colors.white,
                                    inactiveColor:
                                        Colors.white.withValues(alpha: 0.28),
                                    onChangeStart: (v) {
                                      _hideControlsTimer?.cancel();
                                      setState(() {
                                        _isDraggingSlider = true;
                                        _dragSliderMs = v;
                                      });
                                    },
                                    onChanged: (v) {
                                      setState(() => _dragSliderMs = v);
                                    },
                                    onChangeEnd: (v) {
                                      setState(() => _isDraggingSlider = false);
                                      _seekTo(Duration(milliseconds: v.round()));
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                _fmt(_duration),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: _toggleFullscreen,
                                child: Icon(
                                  _isFullscreen
                                      ? CupertinoIcons.fullscreen_exit
                                      : CupertinoIcons.fullscreen,
                                  color: Colors.white,
                                  size: 18,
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
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.darkCanvas : AppTheme.lightCanvas;

    if (_isFullscreen) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _toggleFullscreen();
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            left: false,
            right: false,
            child: _buildPlayerSurface(),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () {
            Haptics.light();
            Navigator.of(context).maybePop();
          },
          icon: const Icon(CupertinoIcons.chevron_right, size: 20),
        ),
        title: Text(
          bidiSafe(_currentVideo?.title ?? widget.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        actions: [
          IconButton(
            tooltip: 'فتح خارجياً',
            onPressed: _openInYoutubeApp,
            icon: const Icon(CupertinoIcons.arrow_up_right_square, size: 19),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _buildPlayerSurface(),
          ),
          if (_currentVideo != null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              color: isDark ? AppTheme.darkSurface : Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bidiSafe(_currentVideo!.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(CupertinoIcons.person_circle_fill,
                          size: 16, color: widget.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          bidiSafe(
                              '${_currentVideo!.author} • ${_currentVideo!.durationLabel}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                Text(
                  'فيديوهات الشرح بالترتيب (${_queue.length})',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (_loadingQueue || _loadingMoreQueue)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: widget.accent,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _queueScrollCtrl,
              physics: AppTheme.smoothPhysics,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              itemCount: _queue.length + (_loadingMoreQueue ? 1 : 0),
              itemBuilder: (_, idx) {
                if (idx >= _queue.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: widget.accent,
                      ),
                    ),
                  );
                }
                final v = _queue[idx];
                final isPlayingNow = _currentVideo?.videoId == v.videoId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CleanCard(
                    padding: const EdgeInsets.all(10),
                    borderColor: isPlayingNow
                        ? widget.accent.withValues(alpha: 0.65)
                        : null,
                    onTap: () {
                      Haptics.light();
                      _playVideo(v);
                    },
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 112,
                            height: 64,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(
                                  v.thumbnailUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: Colors.black26,
                                    child: const Icon(
                                      CupertinoIcons.play_rectangle_fill,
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
                                          horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: widget.accent
                                            .withValues(alpha: 0.90),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        '#${v.episodeNumber}',
                                        textDirection: TextDirection.ltr,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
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
                                        horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.78),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      v.durationLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bidiSafe(v.title),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: isPlayingNow ? widget.accent : null,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                bidiSafe(v.author),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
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
      ),
    );
  }
}
