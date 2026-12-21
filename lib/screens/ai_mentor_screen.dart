import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/track_models.dart';
import '../services/ai_history_service.dart';
import '../services/ai_mentor_service.dart';
import '../services/haptics_service.dart';
import '../theme/app_theme.dart';
import '../widgets/generative_ai_view.dart';

/// Completely redesigned iOS 27 Optical Liquid Glass AI Mentor Studio:
/// - 4 intelligent mentor modes (Explain, ECPC Solve, Code Review, Quick Quiz)
/// - Instant auto-send when the user taps "شرح" on any roadmap lesson
/// - Persistent multi-session chat history & New Chat
/// - Follow-up smart action chips under the latest mentor response
class AiMentorScreen extends StatefulWidget {
  final ScrollController? scrollController;
  final LearningTrack activeTrack;
  final AiProviderSettings aiSettings;
  final TrackLesson? focusedLesson;
  final int autoSendNonce;
  final VoidCallback onClearFocusedLesson;

  const AiMentorScreen({
    super.key,
    this.scrollController,
    required this.activeTrack,
    required this.aiSettings,
    required this.focusedLesson,
    this.autoSendNonce = 0,
    required this.onClearFocusedLesson,
  });

  @override
  State<AiMentorScreen> createState() => _AiMentorScreenState();
}

class _AiMentorScreenState extends State<AiMentorScreen> {
  final AiMentorService _aiService = AiMentorService();
  final AiHistoryService _historyService = AiHistoryService.instance;
  final TextEditingController _inputCtrl = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final ScrollController _localScrollCtrl = ScrollController();

  List<AiChatSession> _sessions = [];
  String _currentSessionId = '';
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  String _mentorMode = 'explain'; // explain | solve | review | quiz
  DateTime _lastAutoScroll = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastHandledNonce = 0;

  ScrollController get _activeScroll =>
      widget.scrollController ?? _localScrollCtrl;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void didUpdateWidget(covariant AiMentorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoSendNonce != _lastHandledNonce &&
        widget.focusedLesson != null) {
      _lastHandledNonce = widget.autoSendNonce;
      final lesson = widget.focusedLesson!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _triggerAutoLessonExplain(lesson);
      });
    }
  }

  Future<void> _triggerAutoLessonExplain(TrackLesson lesson) async {
    // Wait briefly if currently sending so the message never drops
    if (_sending) {
      await Future.delayed(const Duration(milliseconds: 350));
    }
    if (!mounted) return;
    setState(() => _mentorMode = 'explain');
    final prompt =
        'اشرح لي درس "${lesson.title}" من مسار "${widget.activeTrack.name}" من الصفر بأسلوب مبسط مع مثال كود عملي وأهم النقاط وتمرين تطبيقي سريع.';
    await _send(prompt);
  }

  Future<void> _loadHistory() async {
    final loaded = await _historyService.loadSessions();
    if (!mounted) return;
    setState(() {
      _sessions = loaded;
      if (_sessions.isNotEmpty) {
        final latest = _sessions.first;
        _currentSessionId = latest.id;
        _messages
          ..clear()
          ..addAll(latest.messages);
      } else {
        _currentSessionId = 's_${DateTime.now().millisecondsSinceEpoch}';
      }
    });
  }

  Future<void> _persistCurrentSession() async {
    if (_messages.isEmpty) return;
    final firstUser = _messages.firstWhere(
      (m) => m.isUser,
      orElse: () => _messages.first,
    );
    final rawTitle = firstUser.text.trim().replaceAll('\n', ' ');
    final title =
        rawTitle.length > 42 ? '${rawTitle.substring(0, 42)}...' : rawTitle;
    final session = AiChatSession(
      id: _currentSessionId,
      trackId: widget.activeTrack.id,
      title: title.isEmpty ? 'محادثة جديدة' : title,
      trackName: widget.activeTrack.name,
      updatedAt: DateTime.now(),
      messages: List<ChatMessage>.from(_messages),
    );
    await _historyService.saveSession(session);
    final refreshed = await _historyService.loadSessions();
    if (mounted) {
      setState(() => _sessions = refreshed);
    }
  }

  void _startNewChat() {
    Haptics.light();
    setState(() {
      _currentSessionId = 's_${DateTime.now().millisecondsSinceEpoch}';
      _messages.clear();
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _inputFocus.dispose();
    _localScrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_activeScroll.hasClients) {
        _activeScroll.animateTo(
          _activeScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    Haptics.medium();
    final userMsg = ChatMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: text,
      timestamp: DateTime.now(),
    );
    final aiMsgId = 'a_${DateTime.now().microsecondsSinceEpoch + 1}';

    setState(() {
      _messages.add(userMsg);
      _messages.add(
        ChatMessage(
          id: aiMsgId,
          isUser: false,
          text: '',
          timestamp: DateTime.now(),
        ),
      );
      _sending = true;
      if (preset == null) _inputCtrl.clear();
    });
    _scrollToBottom();

    final buffer = StringBuffer();
    try {
      await for (final chunk in _aiService.askMentorStream(
        settings: widget.aiSettings,
        activeTrack: widget.activeTrack,
        userPrompt: text,
        history: _messages.where((m) => m.id != aiMsgId).toList(),
        focusedLesson: widget.focusedLesson,
        mentorMode: _mentorMode,
      )) {
        if (!mounted) return;
        buffer.write(chunk);
        final idx = _messages.indexWhere((m) => m.id == aiMsgId);
        if (idx != -1) {
          setState(() {
            _messages[idx] = ChatMessage(
              id: aiMsgId,
              isUser: false,
              text: buffer.toString(),
              timestamp: DateTime.now(),
            );
          });
          final now = DateTime.now();
          if (now.difference(_lastAutoScroll).inMilliseconds > 160) {
            _lastAutoScroll = now;
            _scrollToBottom();
          }
        }
      }
    } catch (e) {
      if (mounted && buffer.isEmpty) {
        buffer.write('حدث خطأ أثناء الاتصال بالمدرس الذكي: $e');
      }
    } finally {
      if (mounted) {
        if (buffer.toString().trim().isEmpty) {
          final idx = _messages.indexWhere((m) => m.id == aiMsgId);
          if (idx != -1) {
            setState(() {
              _messages[idx] = ChatMessage(
                id: aiMsgId,
                isUser: false,
                text:
                    'تعذر الحصول على رد من الموديل حالياً — جرّب اختيار موديل آخر شغال من الإعدادات أو أعد الإرسال.',
                timestamp: DateTime.now(),
              );
            });
          }
        }
        Haptics.light();
        setState(() => _sending = false);
        _scrollToBottom();
        await _persistCurrentSession();
      }
    }
  }

  void _openHistorySheet() {
    Haptics.tap();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F8FB),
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
              child: Row(
                children: [
                  Icon(CupertinoIcons.clock_fill, color: accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'سجل محادثات المدرس الذكي (${_sessions.length})',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _startNewChat();
                    },
                    icon: const Icon(CupertinoIcons.add_circled_solid, size: 17),
                    label: const Text('جديدة'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _sessions.isEmpty
                  ? Center(
                      child: Text(
                        'لا يوجد سجل محادثات بعد — ابدأ أول سؤال!',
                        style: TextStyle(color: muted),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: _sessions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final s = _sessions[idx];
                        final active = s.id == _currentSessionId;
                        return GestureDetector(
                          onTap: () {
                            Haptics.tap();
                            setState(() {
                              _currentSessionId = s.id;
                              _messages
                                ..clear()
                                ..addAll(s.messages);
                            });
                            Navigator.of(ctx).pop();
                            _scrollToBottom();
                          },
                          child: GlassSurface(
                            padding: const EdgeInsets.all(13),
                            borderRadius: 18,
                            tint: active
                                ? accent.withValues(alpha: 0.14)
                                : null,
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.chat_bubble_text_fill,
                                  color: active ? accent : muted,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bidiSafe(s.title),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: fg,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        bidiSafe(
                                            '${s.trackName} • ${s.messages.length} رسالة'),
                                        style: TextStyle(
                                            fontSize: 11.5, color: muted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () async {
                                    await _historyService.deleteSession(s.id);
                                    final updated =
                                        await _historyService.loadSessions();
                                    if (!mounted) return;
                                    setState(() => _sessions = updated);
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  },
                                  icon: Icon(
                                    CupertinoIcons.trash,
                                    size: 17,
                                    color: Colors.redAccent
                                        .withValues(alpha: 0.8),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final hasKey = widget.aiSettings.apiKey.trim().isNotEmpty;

    final modes = const [
      ('explain', 'شرح مبسط', CupertinoIcons.lightbulb_fill),
      ('solve', 'حل ECPC', CupertinoIcons.bolt_fill),
      ('review', 'مراجعة كود', CupertinoIcons.chevron_left_slash_chevron_right),
      ('quiz', 'اختبار سريع', CupertinoIcons.checkmark_seal_fill),
    ];

    final starterCards = [
      (
        'خطة التأهل لنهائيات ${widget.activeTrack.name}',
        'اعمل لي خطة عملية مرتبة من الصفر للوصول لنهائيات ${widget.activeTrack.name} بأهم المواضيع والتمارين.',
        CupertinoIcons.map_fill,
        accent,
      ),
      (
        'اشرح لي C++ STL مع أمثلة',
        'اشرح لي أهم حاويات C++ STL المستخدمة في ECPC مع أمثلة كود قصيرة وتعقيد Big-O لكل واحدة.',
        CupertinoIcons.layers_alt_fill,
        const Color(0xFF0284C7),
      ),
      (
        'مسألة تدريبية + تلميح',
        'اديني مسألة تدريبية بمستوى 1100-1300 على Codeforces مع تلميح ذكي بدون حرق الحل.',
        CupertinoIcons.flame_fill,
        const Color(0xFFD97706),
      ),
      (
        'راجع كودي واكتشف الأخطاء',
        'أريد مراجعة كود C++ واكتشاف سبب الـ WA أو الـ TLE — قل لي كيف أرسله لك.',
        CupertinoIcons.wrench_fill,
        const Color(0xFF4F46E5),
      ),
    ];

    final followUps = const [
      'اديني مثال كود C++ عملي',
      'بسّطها أكتر بمثال من الواقع',
      'اختبرني بسؤال سريع',
      'ايه أشهر الأخطاء هنا؟',
    ];

    return Column(
      children: [
        // Top Studio Header Card
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 102, 16, 8),
          child: GlassSurface(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            borderRadius: 22,
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [accent, const Color(0xFF0284C7)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.32),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        CupertinoIcons.sparkles,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bidiSafe('استوديو المدرس الذكي'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: hasKey
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFF59E0B),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  bidiSafe(hasKey
                                      ? widget.aiSettings.model
                                      : 'الوضع السريع بدون API Key'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: muted),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _HeaderPillBtn(
                      icon: CupertinoIcons.clock,
                      label: 'السجل',
                      onTap: _openHistorySheet,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 6),
                    _HeaderPillBtn(
                      icon: CupertinoIcons.square_pencil,
                      label: 'جديد',
                      onTap: _startNewChat,
                      isDark: isDark,
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                // 4 Intelligent Mentor Modes
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: AppTheme.smoothPhysics,
                    itemCount: modes.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final (id, label, icon) = modes[idx];
                      final selected = _mentorMode == id;
                      return GestureDetector(
                        onTap: () {
                          Haptics.tap();
                          setState(() => _mentorMode = id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            color: selected
                                ? accent
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : accent.withValues(alpha: 0.09)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? accent
                                  : accent.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 13,
                                color: selected ? Colors.white : accent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                bidiSafe(label),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : fg,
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
          ),
        ),

        // Focused lesson banner if any
        if (widget.focusedLesson != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.32)),
              ),
              child: Row(
                children: [
                  Icon(CupertinoIcons.book_fill, size: 15, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bidiSafe('درس نشط: ${widget.focusedLesson!.title}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: widget.onClearFocusedLesson,
                    child: Icon(
                      CupertinoIcons.xmark_circle_fill,
                      size: 17,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Chat Body / Hero Studio Welcome
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  controller: _activeScroll,
                  physics: AppTheme.smoothPhysics,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            accent.withValues(alpha: isDark ? 0.28 : 0.15),
                            const Color(0xFF0284C7)
                                .withValues(alpha: isDark ? 0.22 : 0.10),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bidiSafe(
                                'أهلاً بك يا بطل في مسار ${widget.activeTrack.name}'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            bidiSafe(
                                'اسألني عن أي درس أو كود أو مسألة ECPC — أو اضغط زر "شرح AI" على أي درس في الرودماب وسأشرحه لك فوراً من الصفر!'),
                            style: TextStyle(
                              fontSize: 13,
                              color: muted,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: starterCards.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.32,
                      ),
                      itemBuilder: (_, idx) {
                        final (title, prompt, icon, color) = starterCards[idx];
                        return GestureDetector(
                          onTap: () => _send(prompt),
                          child: GlassSurface(
                            padding: const EdgeInsets.all(13),
                            borderRadius: 20,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(icon, size: 17, color: color),
                                ),
                                Text(
                                  bidiSafe(title),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: fg,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                )
              : ListView.builder(
                  controller: _activeScroll,
                  physics: AppTheme.smoothPhysics,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  itemCount: _messages.length,
                  itemBuilder: (_, idx) {
                    final msg = _messages[idx];
                    final isLast = idx == _messages.length - 1;
                    if (msg.isUser) {
                      return Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12, left: 36),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 11),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [accent, const Color(0xFF0284C7)],
                            ),
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(20),
                              topLeft: Radius.circular(20),
                              bottomLeft: Radius.circular(20),
                              bottomRight: Radius.circular(6),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.22),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            bidiSafe(msg.text),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                          ),
                        ),
                      );
                    }

                    // AI Mentor Glass Bubble
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14, right: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GlassSurface(
                            padding: const EdgeInsets.all(14),
                            borderRadius: 22,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(CupertinoIcons.sparkles,
                                        size: 14, color: accent),
                                    const SizedBox(width: 6),
                                    Text(
                                      'المدرس الذكي',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (msg.text.isNotEmpty)
                                      GestureDetector(
                                        onTap: () {
                                          Haptics.tap();
                                          Clipboard.setData(
                                              ClipboardData(text: msg.text));
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text('تم نسخ الرد'),
                                              duration: Duration(seconds: 1),
                                            ),
                                          );
                                        },
                                        child: Icon(
                                          CupertinoIcons.doc_on_doc,
                                          size: 15,
                                          color: muted,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (msg.text.isEmpty && _sending)
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'المدرس الذكي يحضّر الشرح...',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: muted,
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  GenerativeAiView(
                                    text: msg.text,
                                    accent: accent,
                                    isDark: isDark,
                                  ),
                              ],
                            ),
                          ),
                          // Smart Follow-up Chips under latest AI reply
                          if (isLast && !_sending && msg.text.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 32,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: followUps.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 7),
                                itemBuilder: (_, fIdx) {
                                  final q = followUps[fIdx];
                                  return GestureDetector(
                                    onTap: () => _send(q),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 11),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.09)
                                            : Colors.white
                                                .withValues(alpha: 0.85),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: accent.withValues(alpha: 0.28),
                                        ),
                                      ),
                                      child: Text(
                                        bidiSafe(q),
                                        style: TextStyle(
                                          fontSize: 11.5,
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
                        ],
                      ),
                    );
                  },
                ),
        ),

        // Floating iOS 27 Glass Input Bar
        Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            6,
            14,
            MediaQuery.viewInsetsOf(context).bottom > 40 ? 12 : 96,
          ),
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            borderRadius: 26,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    focusNode: _inputFocus,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: TextStyle(fontSize: 14, color: fg),
                    decoration: InputDecoration(
                      hintText: 'اسأل المدرس الذكي عن أي درس أو كود...',
                      hintStyle: TextStyle(color: muted, fontSize: 13.5),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _sending ? null : () => _send(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _sending
                            ? [muted, muted]
                            : [accent, const Color(0xFF0284C7)],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _sending
                          ? CupertinoIcons.hourglass
                          : CupertinoIcons.arrow_up,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderPillBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDark;

  const _HeaderPillBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.09)
              : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
