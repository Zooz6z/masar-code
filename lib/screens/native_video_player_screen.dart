import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/haptics_service.dart';
import '../services/youtube_engine_service.dart';
import '../theme/app_theme.dart';

/// Full Native YouTube Player powered by youtube_explode_dart + Android ExoPlayer.
/// Includes Error-153-proof Referer-compliant HTML embed fallback when a direct stream is throttled.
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

  VideoPlayerController? _videoCtrl;
  WebViewController? _embedCtrl;
  bool _useEmbedFallback = false;

  List<YtVideoItem> _queue = const [];
  YtVideoItem? _currentVideo;
  String _qualityLabel = 'HD';
  double _speed = 1.0;
  bool _muted = false;
  bool _isFullscreen = false;
  bool _loadingVideo = true;
  bool _loadingQueue = true;
  bool _showControls = true;
  String? _statusNote;
  Timer? _hideControlsTimer;

  @override
  void initState() {
    super.initState();
    _bootstrapPlayer();
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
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
    if (widget.initialVideo != null) {
      setState(() {
        _currentVideo = widget.initialVideo;
        _queue = widget.initialQueue;
        _loadingQueue = widget.initialQueue.isEmpty;
      });
      unawaited(_playVideo(widget.initialVideo!));
      if (widget.initialQueue.isEmpty) {
        final q = _yt.extractSearchQuery(widget.urlOrQuery, widget.title);
        final related = await _yt.searchVideos(q, limit: 12);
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

    final query = _yt.extractSearchQuery(widget.urlOrQuery, widget.title);
    final results = await _yt.searchVideos(query, limit: 14);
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
        _statusNote = 'لم يتم العثور على فيديوهات، تأكد من اتصال الإنترنت.';
      });
    }
  }

  Future<void> _playVideo(YtVideoItem video) async {
    _hideControlsTimer?.cancel();
    final oldCtrl = _videoCtrl;
    _videoCtrl = null;
    if (oldCtrl != null) {
      await oldCtrl.pause();
      await oldCtrl.dispose();
    }

    if (!mounted) return;
    setState(() {
      _currentVideo = video;
      _loadingVideo = true;
      _useEmbedFallback = false;
      _statusNote = null;
      _showControls = true;
    });

    final stream = await _yt.resolvePlayableStream(video.videoId);
    if (!mounted) return;

    if (stream.directUrl != null && stream.directUrl!.isNotEmpty) {
      try {
        final ctrl = VideoPlayerController.networkUrl(
          Uri.parse(stream.directUrl!),
          httpHeaders: const {
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
          },
        );
        await ctrl.initialize().timeout(const Duration(seconds: 7));
        if (!mounted) {
          await ctrl.dispose();
          return;
        }
        await ctrl.setPlaybackSpeed(_speed);
        await ctrl.setVolume(_muted ? 0.0 : 1.0);
        await ctrl.play();
        ctrl.addListener(_onVideoTick);
        setState(() {
          _videoCtrl = ctrl;
          _qualityLabel = stream.qualityLabel;
          _loadingVideo = false;
        });
        _scheduleAutoHide();
        return;
      } catch (_) {
        // Fall through cleanly to Error-153-proof HD player
      }
    }

    _activateEmbedFallback(video.videoId);
  }

  /// Error-153-proof YouTube embed player using loadHtmlString with a valid HTTPS baseUrl
  /// and strict-origin-when-cross-origin referrer policy.
  void _activateEmbedFallback(String videoId) {
    final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <meta name="referrer" content="origin">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
    iframe { width: 100%; height: 100%; border: 0; }
  </style>
</head>
<body>
  <iframe
    src="https://www.youtube-nocookie.com/embed/$videoId?autoplay=1&rel=0&playsinline=1&modestbranding=1&fs=1"
    referrerpolicy="strict-origin-when-cross-origin"
    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen"
    allowfullscreen>
  </iframe>
</body>
</html>
''';

    final webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            if (req.url.startsWith('intent://') ||
                req.url.startsWith('vnd.youtube://') ||
                req.url.startsWith('youtube://')) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(html, baseUrl: 'https://masarcode.app');

    if (!mounted) return;
    setState(() {
      _embedCtrl = webCtrl;
      _useEmbedFallback = true;
      _loadingVideo = false;
      _qualityLabel = 'HD';
    });
  }

  void _onVideoTick() {
    if (!mounted) return;
    setState(() {});
  }

  void _scheduleAutoHide() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_videoCtrl?.value.isPlaying ?? false)) {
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

  Future<void> _seekRelative(int seconds) async {
    final c = _videoCtrl;
    if (c == null || !c.value.isInitialized) return;
    Haptics.light();
    final target = c.value.position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > c.value.duration ? c.value.duration : target);
    await c.seekTo(clamped);
    _scheduleAutoHide();
  }

  Future<void> _cycleSpeed() async {
    const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(_speed) + 1) % speeds.length;
    final next = speeds[nextIdx];
    Haptics.tap();
    setState(() => _speed = next);
    await _videoCtrl?.setPlaybackSpeed(next);
    _scheduleAutoHide();
  }

  Future<void> _toggleMute() async {
    Haptics.tap();
    setState(() => _muted = !_muted);
    await _videoCtrl?.setVolume(_muted ? 0.0 : 1.0);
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

  Widget _buildPlayerSurface() {
    if (_loadingVideo) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: widget.accent),
            const SizedBox(height: 12),
            const Text(
              'جاري تجهيز المشغل الأصلي...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_useEmbedFallback && _embedCtrl != null) {
      return Stack(
        children: [
          Positioned.fill(child: WebViewWidget(controller: _embedCtrl!)),
          Positioned(
            top: 8,
            left: 8,
            child: GestureDetector(
              onTap: _toggleFullscreen,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isFullscreen
                      ? CupertinoIcons.fullscreen_exit
                      : CupertinoIcons.fullscreen,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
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
            const Icon(CupertinoIcons.exclamationmark_triangle,
                color: Colors.amber, size: 32),
            const SizedBox(height: 10),
            Text(
              _statusNote ?? 'تعذر تشغيل البث المباشر.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            if (_currentVideo != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    _activateEmbedFallback(_currentVideo!.videoId),
                child: const Text('تشغيل بالمشغّل البديل'),
              ),
            ],
          ],
        ),
      );
    }

    final val = ctrl.value;
    final durMs = val.duration.inMilliseconds.clamp(1, 999999999);
    final posMs = val.position.inMilliseconds.clamp(0, durMs);

    return GestureDetector(
      onTap: _toggleControls,
      child: Container(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: val.aspectRatio > 0 ? val.aspectRatio : 16 / 9,
                child: VideoPlayer(ctrl),
              ),
            ),
            if (val.isBuffering)
              CircularProgressIndicator(color: widget.accent),
            AnimatedOpacity(
              opacity: _showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 180),
              child: IgnorePointer(
                ignoring: !_showControls,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.65),
                        Colors.black.withValues(alpha: 0.12),
                        Colors.black.withValues(alpha: 0.80),
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Row(
                          children: [
                            if (_isFullscreen)
                              IconButton(
                                onPressed: _toggleFullscreen,
                                icon: const Icon(CupertinoIcons.chevron_right,
                                    color: Colors.white, size: 20),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: widget.accent.withValues(alpha: 0.88),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _qualityLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: _cycleSpeed,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${_speed}x',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              onPressed: _toggleMute,
                              icon: Icon(
                                _muted
                                    ? CupertinoIcons.volume_off
                                    : CupertinoIcons.volume_up,
                                color: Colors.white,
                                size: 19,
                              ),
                            ),
                            if (_currentVideo != null)
                              IconButton(
                                tooltip: 'مشغل HD البديل',
                                onPressed: () => _activateEmbedFallback(
                                    _currentVideo!.videoId),
                                icon: const Icon(CupertinoIcons.tv,
                                    color: Colors.white70, size: 18),
                              ),
                          ],
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: () => _seekRelative(-10),
                              icon: const Icon(CupertinoIcons.gobackward_10,
                                  color: Colors.white, size: 28),
                            ),
                            const SizedBox(width: 22),
                            GestureDetector(
                              onTap: _togglePlayPause,
                              child: Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: widget.accent.withValues(alpha: 0.92),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  val.isPlaying
                                      ? CupertinoIcons.pause_fill
                                      : CupertinoIcons.play_fill,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                            ),
                            const SizedBox(width: 22),
                            IconButton(
                              onPressed: () => _seekRelative(10),
                              icon: const Icon(CupertinoIcons.goforward_10,
                                  color: Colors.white, size: 28),
                            ),
                          ],
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 8, 6),
                          child: Row(
                            children: [
                              Text(
                                _fmt(val.position),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 3.2,
                                    thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6),
                                  ),
                                  child: Slider(
                                    value: posMs.toDouble(),
                                    min: 0,
                                    max: durMs.toDouble(),
                                    activeColor: widget.accent,
                                    inactiveColor:
                                        Colors.white.withValues(alpha: 0.28),
                                    onChanged: (v) {
                                      ctrl.seekTo(
                                          Duration(milliseconds: v.round()));
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                _fmt(val.duration),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                              IconButton(
                                onPressed: _toggleFullscreen,
                                icon: Icon(
                                  _isFullscreen
                                      ? CupertinoIcons.fullscreen_exit
                                      : CupertinoIcons.fullscreen,
                                  color: Colors.white,
                                  size: 19,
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
            ),
          ],
        ),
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
            tooltip: 'فتح في يوتيوب',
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
                  'فيديوهات الشرح (${_queue.length})',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (_loadingQueue)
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
              physics: AppTheme.smoothPhysics,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              itemCount: _queue.length,
              itemBuilder: (_, idx) {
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
