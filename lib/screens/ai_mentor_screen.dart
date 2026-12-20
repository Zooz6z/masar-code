import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/track_models.dart';
import '../services/ai_mentor_service.dart';
import '../theme/app_theme.dart';

class AiMentorScreen extends StatefulWidget {
  final LearningTrack activeTrack;
  final AiProviderSettings aiSettings;
  final TrackLesson? focusedLesson;
  final VoidCallback onClearFocusedLesson;

  const AiMentorScreen({
    super.key,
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
  final ScrollController _scrollCtrl = ScrollController();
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
            'أهلاً بيك في المدرب الذكي! أنا دلوقتي متظبط على مسار **${widget.activeTrack.name}**. ابعتلي أي سؤال أو كود عايز نراجعه سوا كأنك أول مرة تكتب كود.',
        timestamp: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _sending) return;

    final userMsg = ChatMessage(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      isUser: true,
      text: trimmed,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMsg);
      _sending = true;
      _inputCtrl.clear();
    });
    _scrollToBottom();

    final reply = await _aiService.askMentor(
      settings: widget.aiSettings,
      activeTrack: widget.activeTrack,
      userPrompt: trimmed,
      history: _messages,
      focusedLesson: widget.focusedLesson,
    );

    if (!mounted) return;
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
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  List<TextSpan> _parseBoldSpans(String input, TextStyle base) {
    final parts = input.split('**');
    final spans = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(
        TextSpan(
          text: parts[i],
          style: i.isOdd ? base.copyWith(fontWeight: FontWeight.w800) : base,
        ),
      );
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = widget.activeTrack.accentColor;

    final quickPrompts = [
      'اشرحلي الدرس ده كأني أول مرة أكتب كود',
      'اديني تمرين خفيف دلوقتي',
      'اديني تلميح من غير الحل',
      'راجع الكود بتاعي وقولي فيه Overflow ولا لأ',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 112, 16, 110),
      child: Column(
        children: [
          if (widget.focusedLesson != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CleanCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                borderColor: accent.withValues(alpha: 0.4),
                child: Row(
                  children: [
                    Icon(CupertinoIcons.book_fill, size: 16, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'سياق الدرس: ${widget.focusedLesson!.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(CupertinoIcons.xmark_circle_fill,
                          size: 18),
                      onPressed: widget.onClearFocusedLesson,
                    ),
                  ],
                ),
              ),
            ),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: quickPrompts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) => ActionChip(
                label: Text(
                  quickPrompts[idx],
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: () => _send(quickPrompts[idx]),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (_sending && index == _messages.length) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  );
                }

                final msg = _messages[index];
                final textStyle = TextStyle(
                  height: 1.55,
                  fontSize: 13.8,
                  color: msg.isUser
                      ? Colors.white
                      : theme.textTheme.bodyMedium?.color,
                );

                return Align(
                  alignment: msg.isUser
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.84,
                    ),
                    decoration: BoxDecoration(
                      color: msg.isUser
                          ? accent
                          : theme.cardColor.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                      border: msg.isUser
                          ? null
                          : Border.all(
                              color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText.rich(
                          TextSpan(
                            children: _parseBoldSpans(msg.text, textStyle),
                          ),
                        ),
                        if (!msg.isUser) ...[
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InkWell(
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: msg.text),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم نسخ الرد'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                              child: Icon(
                                CupertinoIcons.doc_on_doc,
                                size: 15,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          CleanCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText:
                          'اسأل مدرب ${widget.activeTrack.shortName} أو الصق كودك...',
                      border: InputBorder.none,
                    ),
                    onSubmitted: _send,
                  ),
                ),
                FilledButton(
                  onPressed: _sending ? null : () => _send(_inputCtrl.text),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(11),
                  ),
                  child: const Icon(CupertinoIcons.arrow_up,
                      color: Colors.white, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
