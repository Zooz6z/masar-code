import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/haptics_service.dart';
import '../theme/app_theme.dart';

/// In-app YouTube & Video Player built on official webview_flutter.
/// Supports direct videos, playlists, and course search pages inside Masar Code
/// with fullscreen landscape mode, progress indicator, and external-redirect blocking.
class InAppPlayerScreen extends StatefulWidget {
  final String title;
  final String url;
  final Color accent;
  final bool isDark;

  const InAppPlayerScreen({
    super.key,
    required this.title,
    required this.url,
    required this.accent,
    required this.isDark,
  });

  @override
  State<InAppPlayerScreen> createState() => _InAppPlayerScreenState();
}

class _InAppPlayerScreenState extends State<InAppPlayerScreen> {
  late final WebViewController _controller;
  double _progress = 0.08;
  bool _isLoading = true;
  bool _isFullscreen = false;
  bool _canGoBack = false;

  String _normalizeVideoUrl(String raw) {
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return trimmed;

    // Convert short youtu.be/<id> links into mobile YouTube watch URL
    if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      final videoId = uri.pathSegments.first;
      return 'https://m.youtube.com/watch?v=$videoId';
    }

    // Prefer mobile YouTube for smooth touch playback inside WebView
    if (uri.host == 'www.youtube.com' || uri.host == 'youtube.com') {
      return uri.replace(host: 'm.youtube.com').toString();
    }

    return trimmed;
  }

  @override
  void initState() {
    super.initState();
    final initialUrl = _normalizeVideoUrl(widget.url);

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(
        widget.isDark ? AppTheme.darkCanvas : AppTheme.lightCanvas,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            setState(() {
              _progress = (p / 100.0).clamp(0.05, 1.0);
              _isLoading = p < 100;
            });
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() => _isLoading = true);
          },
          onPageFinished: (_) async {
            final canBack = await _controller.canGoBack();
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _canGoBack = canBack;
            });
          },
          onNavigationRequest: (request) {
            final u = request.url;
            // Prevent YouTube mobile web from hijacking out to external apps
            if (u.startsWith('intent://') ||
                u.startsWith('vnd.youtube://') ||
                u.startsWith('youtube://') ||
                u.startsWith('market://')) {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(initialUrl));
  }

  @override
  void dispose() {
    if (_isFullscreen) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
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

  Future<void> _handleBackPress() async {
    Haptics.light();
    if (_isFullscreen) {
      await _toggleFullscreen();
      return;
    }
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      final canBack = await _controller.canGoBack();
      if (mounted) setState(() => _canGoBack = canBack);
      return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _openExternally() async {
    Haptics.light();
    final current = await _controller.currentUrl() ?? widget.url;
    final uri = Uri.tryParse(current);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDark ? AppTheme.darkCanvas : AppTheme.lightCanvas;

    if (_isFullscreen) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _toggleFullscreen();
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: WebViewWidget(controller: _controller),
              ),
              Positioned(
                top: 14,
                left: 16,
                child: SafeArea(
                  child: GestureDetector(
                    onTap: _toggleFullscreen,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.fullscreen_exit,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'خروج من ملء الشاشة',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackPress();
      },
      child: GlassScaffold(
        background: AmbientTrackBackdrop(
          accent: widget.accent,
          secondary: widget.accent,
          isDark: widget.isDark,
        ),
        statusBarStyle: widget.isDark
            ? GlassStatusBarStyle.light
            : GlassStatusBarStyle.dark,
        appBar: GlassAppBar(
          leading: GlassIconButton(
            onPressed: () {
              Haptics.light();
              Navigator.of(context).maybePop();
            },
            icon: const Icon(CupertinoIcons.chevron_right, size: 19),
          ),
          title: Text(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
          actions: [
            if (_canGoBack)
              GlassIconButton(
                onPressed: _handleBackPress,
                icon: const Icon(CupertinoIcons.arrow_uturn_right, size: 17),
              ),
            GlassIconButton(
              onPressed: _toggleFullscreen,
              icon: const Icon(CupertinoIcons.fullscreen, size: 17),
            ),
            GlassIconButton(
              onPressed: () {
                Haptics.tap();
                _controller.reload();
              },
              icon: const Icon(CupertinoIcons.refresh, size: 17),
            ),
            GlassIconButton(
              onPressed: _openExternally,
              icon: const Icon(CupertinoIcons.arrow_up_right_square, size: 17),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.only(top: 108),
          child: Column(
            children: [
              if (_isLoading)
                LinearProgressIndicator(
                  value: _progress,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation(widget.accent),
                ),
              Expanded(
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(22)),
                  child: Container(
                    color: bg,
                    child: WebViewWidget(controller: _controller),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
