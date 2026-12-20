import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/track_models.dart';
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
  final TextEditingController _inputCtrl = TextEditingController();
  late final ScrollController _scrollCtrl =
      widget.scrollController ?? ScrollController();
  final List<ChatMessage> _messages = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages.add(
      ChatMessage(
        id: 'welcome',
        isUser: false,
        text:
            '### أهلاً بك يا بطل في مسار ${widget.activeTrack.name}\n'
            'أنا مدربك الشخصي الذكي. اسألني عن أي مفهوم، كود، أو مسألة وهشرحهالك خطوة بخطوة.\n'
            '> 💡 يمكنك الضغط على أي اقتراح سريع بالأسفل للبدء فوراً.',
        timestamp: DateTime.now(),
      ),
    );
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

    setState(() {
      _messages.add(
        ChatMessage(
          id: 'u_${DateTime.now().millisecondsSinceEpoch}',
          isUser: true,
          text: text,
          timestamp: DateTime.now(),
        ),
      );
      _sending = true;
    });
    _scrollToBottom();

    final reply = await _aiService.askMentor(
      settings: widget.aiSettings,
      activeTrack: widget.activeTrack,
      userPrompt: text,
      history: _messages,
      focusedLesson: widget.focusedLesson,
    );

    if (!mounted) return;
    Haptics.light();
    setState(() {
      _messages.add(
        ChatMessage(
          id: 'a_${DateTime.now().millisecondsSinceEpoch}',
          isUser: false,
          text: reply,
          timestamp: DateTime.now(),
        ),
      );
      _sending = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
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
      'إيه أكتر أخطاء المبتدئين في ${widget.activeTrack.shortName}؟',
    ];

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      child: Column(
        children: [
          const SizedBox(height: 112),

          if (widget.focusedLesson != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        'تركيز على: ${widget.focusedLesson!.title}',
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
                      child: const Icon(CupertinoIcons.xmark_circle_fill,
                          size: 18),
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
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (_sending && index == _messages.length) {
                  return Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppTheme.darkSurface.withValues(alpha: 0.90)
                            : Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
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
                          const Text(
                            'المدرب الذكي يجهز الشرح...',
                            style: TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[index];
                return Align(
                  alignment: msg.isUser
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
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
                              : Colors.white.withValues(alpha: 0.92)),
                      borderRadius: BorderRadius.circular(20),
                      border: msg.isUser
                          ? null
                          : Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.06),
                            ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.20 : 0.05),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: msg.isUser
                        ? Text(
                            msg.text,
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
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: quickPrompts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) => ActionChip(
                  label: Text(
                    quickPrompts[idx],
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: isDark
                      ? AppTheme.darkSurface.withValues(alpha: 0.88)
                      : Colors.white.withValues(alpha: 0.88),
                  side: BorderSide(
                    color: accent.withValues(alpha: 0.28),
                  ),
                  onPressed: () => _send(quickPrompts[idx]),
                ),
              ),
            ),

          AnimatedPadding(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              keyboardOpen ? keyboardInset + 10 : 110,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.darkSurfaceElevated.withValues(alpha: 0.94)
                    : Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : Colors.black.withValues(alpha: 0.08),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'اسأل المدرب الذكي عن أي كود أو مسألة...',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: _sending ? null : () => _send(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _sending
                            ? accent.withValues(alpha: 0.45)
                            : accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.arrow_up,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
