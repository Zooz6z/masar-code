import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/track_models.dart';
import '../services/ai_history_service.dart';
import '../services/ai_mentor_service.dart';
import '../services/haptics_service.dart';
import '../theme/app_theme.dart';
import '../widgets/generative_ai_view.dart';

class AiMentorScreen extends StatefulWidget {
  final ScrollController? scrollController;
  final LearningTrack activeTrack;
  final AiProviderSettings aiSettings;
  final TrackLesson? focusedLesson;
  final VoidCallback onClearFocusedLesson;

  const AiMentorScreen({
    super.key,
    this.scrollController,
    required this.activeTrack,
    required this.aiSettings,
    required this.focusedLesson,
    required this.onClearFocusedLesson,
  });

  @override
  State<AiMentorScreen> createState() => _AiMentorScreenState();
}

class _AiMentorScreenState extends State<AiMentorScreen> {
  final AiMentorService _aiService = AiMentorService();
  final AiHistoryService _historyService = AiHistoryService.instance;
  final TextEditingController _inputCtrl = TextEditingController();
  late final ScrollController _scrollCtrl =
      widget.scrollController ?? ScrollController();

  List<AiChatSession> _sessions = [];
  late String _currentSessionId;
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  DateTime _lastScrollBump = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _startFreshSession(notify: false);
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final loaded = await _historyService.loadSessions();
    if (!mounted) return;
    setState(() => _sessions = loaded);
  }

  void _startFreshSession({bool notify = true}) {
    _currentSessionId = 'chat_${DateTime.now().millisecondsSinceEpoch}';
    _messages
      ..clear()
      ..add(
        ChatMessage(
          id: 'welcome',
          isUser: false,
          text:
              '### أهلاً بك يا بطل في مسار ${bidiSafe(widget.activeTrack.name)}\n'
              'أنا مدربك الشخصي الذكي. اسألني عن أي مفهوم، كود، أو مسألة وهشرحهالك خطوة بخطوة.\n'
              '> 💡 اضغط على أي اقتراح سريع بالأسفل أو اكتب سؤالك فوراً.',
          timestamp: DateTime.now(),
        ),
      );
    if (notify && mounted) setState(() {});
  }

  void _openSession(AiChatSession session) {
    Haptics.light();
    setState(() {
      _currentSessionId = session.id;
      _messages
        ..clear()
        ..addAll(session.messages);
    });
    _scrollToBottom();
  }

  Future<void> _persistCurrentSession() async {
    final userMsgs = _messages.where((m) => m.isUser).toList();
    if (userMsgs.isEmpty) return;
    final firstPrompt = userMsgs.first.text.trim();
    final title = firstPrompt.length > 42
        ? '${firstPrompt.substring(0, 42)}...'
        : firstPrompt;

    final session = AiChatSession(
      id: _currentSessionId,
      trackId: widget.activeTrack.id,
      trackName: widget.activeTrack.name,
      title: title,
      updatedAt: DateTime.now(),
      messages: List<ChatMessage>.from(_messages),
    );
    await _historyService.saveSession(session);
    final updated = await _historyService.loadSessions();
    if (mounted) setState(() => _sessions = updated);
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    if (widget.scrollController == null) _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    Haptics.medium();
    FocusScope.of(context).unfocus();
    _inputCtrl.clear();

    final historySnapshot = List<ChatMessage>.from(_messages);
    final aiMsgId = 'a_${DateTime.now().millisecondsSinceEpoch}';

    setState(() {
      _messages.add(
        ChatMessage(
          id: 'u_${DateTime.now().millisecondsSinceEpoch}',
          isUser: true,
          text: text,
          timestamp: DateTime.now(),
        ),
      );
      _messages.add(
        ChatMessage(
          id: aiMsgId,
          isUser: false,
          text: '',
          timestamp: DateTime.now(),
        ),
      );
      _sending = true;
    });
    _scrollToBottom();

    final buffer = StringBuffer();
    try {
      await for (final chunk in _aiService.askMentorStream(
        settings: widget.aiSettings,
        activeTrack: widget.activeTrack,
        userPrompt: text,
        history: historySnapshot,
        focusedLesson: widget.focusedLesson,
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
          if (now.difference(_lastScrollBump).inMilliseconds > 220) {
            _lastScrollBump = now;
            _scrollToBottom();
          }
        }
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
        unawaited(_persistCurrentSession());
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _showHistorySheet() {
    Haptics.light();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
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
                  child: Row(
                    children: [
                      const Text(
                        'سجل محادثات المدرب الذكي',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _startFreshSession();
                        },
                        icon: const Icon(CupertinoIcons.add, size: 15),
                        label: const Text(
                          'جديدة',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _sessions.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.chat_bubble_2,
                                  size: 38, color: accent.withValues(alpha: 0.6)),
                              const SizedBox(height: 10),
                              Text(
                                'لا توجد محادثات محفوظة بعد',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: scrollCtrl,
                          physics: AppTheme.smoothPhysics,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          itemCount: _sessions.length,
                          itemBuilder: (_, idx) {
                            final s = _sessions[idx];
                            final isCurrent = s.id == _currentSessionId;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: CleanCard(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                borderColor: isCurrent
                                    ? accent.withValues(alpha: 0.55)
                                    : null,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  _openSession(s);
                                },
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        CupertinoIcons.chat_bubble_text_fill,
                                        size: 18,
                                        color: accent,
                                      ),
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
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            bidiSafe(
                                              '${s.trackName} • ${s.messages.length} رسالة',
                                            ),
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
                                      onPressed: () async {
                                        Haptics.tap();
                                        await _historyService
                                            .deleteSession(s.id);
                                        final refreshed = await _historyService
                                            .loadSessions();
                                        if (mounted) {
                                          setState(() => _sessions = refreshed);
                                        }
                                        setSheetState(() {});
                                      },
                                      icon: const Icon(
                                        CupertinoIcons.trash,
                                        size: 17,
                                        color: Colors.redAccent,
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
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardOpen = keyboardInset > 40;

    final quickPrompts = [
      'اشرحلي الدرس الحالي ببساطة مع مثال كود',
      'اديني مسألة تدريب سهلة وحلها خطوة بخطوة',
      bidiSafe('إيه أكتر أخطاء المبتدئين في ${widget.activeTrack.shortName}؟'),
    ];

    return Column(
      children: [
        const SizedBox(height: 112),

        // Top Control Strip: History + New Chat + Active Model
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              GestureDetector(
                onTap: _showHistorySheet,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppTheme.darkSurfaceElevated.withValues(alpha: 0.90)
                        : Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.clock_fill, size: 14, color: accent),
                      const SizedBox(width: 5),
                      Text(
                        'السجل (${_sessions.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  Haptics.tap();
                  _startFreshSession();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.30)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.plus_bubble_fill,
                          size: 14, color: accent),
                      const SizedBox(width: 5),
                      Text(
                        'محادثة جديدة',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    widget.aiSettings.model,
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (widget.focusedLesson != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withValues(alpha: 0.30)),
              ),
              child: Row(
                children: [
                  Icon(CupertinoIcons.book_fill, size: 15, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bidiSafe('تركيز على: ${widget.focusedLesson!.title}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Haptics.tap();
                      widget.onClearFocusedLesson();
                    },
                    child:
                        const Icon(CupertinoIcons.xmark_circle_fill, size: 18),
                  ),
                ],
              ),
            ),
          ),

        Expanded(
          child: ListView.builder(
            controller: _scrollCtrl,
            physics: AppTheme.smoothPhysics,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final msg = _messages[index];
              final isStreamingPlaceholder =
                  !msg.isUser && msg.text.isEmpty && _sending;

              if (isStreamingPlaceholder) {
                return Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppTheme.darkSurface.withValues(alpha: 0.90)
                          : Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'جاري الكتابة الفورية...',
                          style: TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Align(
                alignment:
                    msg.isUser ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.88,
                  ),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: msg.isUser
                        ? accent
                        : (isDark
                            ? AppTheme.darkSurface.withValues(alpha: 0.92)
                            : Colors.white.withValues(alpha: 0.94)),
                    borderRadius: BorderRadius.circular(20),
                    border: msg.isUser
                        ? null
                        : Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.06),
                          ),
                  ),
                  child: msg.isUser
                      ? Text(
                          bidiSafe(msg.text),
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : GenerativeAiView(
                          text: msg.text,
                          accent: accent,
                          isDark: isDark,
                        ),
                ),
              );
            },
          ),
        ),

        if (!keyboardOpen)
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: quickPrompts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) => GestureDetector(
                onTap: () => _send(quickPrompts[idx]),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppTheme.darkSurfaceElevated.withValues(alpha: 0.90)
                        : Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: accent.withValues(alpha: 0.28)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    quickPrompts[idx],
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),

        AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            keyboardOpen ? keyboardInset + 10 : 108,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? AppTheme.darkSurfaceElevated.withValues(alpha: 0.95)
                  : Colors.white.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(25),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      hintText: 'اسأل المدرب الذكي عن أي كود أو مسألة...',
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _sending ? null : () => _send(),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color:
                          _sending ? accent.withValues(alpha: 0.45) : accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      CupertinoIcons.arrow_up,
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
