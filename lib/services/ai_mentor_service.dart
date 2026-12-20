import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/track_models.dart';

class AiMentorService {
  Future<String> askMentor({
    required AiProviderSettings settings,
    required LearningTrack activeTrack,
    required String userPrompt,
    required List<ChatMessage> history,
    TrackLesson? focusedLesson,
  }) async {
    if (settings.apiKey.trim().isEmpty) {
      return _offlineBeginnerGuidance(activeTrack, userPrompt, focusedLesson);
    }

    final systemInstruction = _buildSystemPrompt(activeTrack, focusedLesson);

    try {
      if (settings.providerType == 'gemini') {
        return await _callGemini(
          settings: settings,
          systemInstruction: systemInstruction,
          history: history,
          userPrompt: userPrompt,
        );
      } else {
        return await _callOpenAiCompatible(
          settings: settings,
          systemInstruction: systemInstruction,
          history: history,
          userPrompt: userPrompt,
        );
      }
    } catch (e) {
      return 'حصل خطأ في الاتصال بالـ AI: $e\n\nتأكد من الإنترنت ومفتاح API في الإعدادات.';
    }
  }

  String _buildSystemPrompt(LearningTrack track, TrackLesson? lesson) {
    final lessonContext = lesson == null
        ? ''
        : 'الدرس الحالي الذي يدرسه المستخدم: "${lesson.title}" (${lesson.summary}).';
    return '''
أنت المدرب الشخصي الذكي داخل تطبيق "مسار كود" (Masar Code).
المسار النشط الآن: ${track.name} (${track.level}).
دورك المخصص: ${track.aiRole}
$lessonContext
قواعد الرد:
1. تحدث باللهجة المصرية البسيطة الواضحة للمبتدئ من الصفر.
2. اعطِ خطوات صغيرة واضحة ومثال كود قصير قابل للتشغيل عند الحاجة.
3. في مسائل المسابقات (ECPC/ACPC/ICPC)، ابدأ بتلميح تدريجي (Hint) ولا تعطِ الحل النهائي إلا إذا طلب المستخدم ذلك صراحة.
''';
  }

  Future<String> _callGemini({
    required AiProviderSettings settings,
    required String systemInstruction,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async {
    final base = settings.baseUrl.replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse(
      '$base/models/${settings.model}:generateContent?key=${settings.apiKey}',
    );

    final contents = <Map<String, dynamic>>[];
    for (final msg in history.take(10)) {
      contents.add({
        'role': msg.isUser ? 'user' : 'model',
        'parts': [
          {'text': msg.text}
        ],
      });
    }
    contents.add({
      'role': 'user',
      'parts': [
        {'text': userPrompt}
      ],
    });

    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'systemInstruction': {
              'parts': [
                {'text': systemInstruction}
              ]
            },
            'contents': contents,
          }),
        )
        .timeout(const Duration(seconds: 35));

    if (response.statusCode != 200) {
      return 'فشل طلب Gemini (كود ${response.statusCode}): تأكد من مفتاح API واسم الموديل.';
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) return 'لم يرجع الموديل ردًا، جرّب مرة أخرى.';
    final parts = ((candidates.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?)?['parts'] as List<dynamic>? ??
        const [];
    return parts
        .map((p) => (p as Map<String, dynamic>)['text']?.toString() ?? '')
        .join('\n')
        .trim();
  }

  Future<String> _callOpenAiCompatible({
    required AiProviderSettings settings,
    required String systemInstruction,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async {
    final base = settings.baseUrl.replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse('$base/chat/completions');

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemInstruction},
      for (final msg in history.take(10))
        {'role': msg.isUser ? 'user' : 'assistant', 'content': msg.text},
      {'role': 'user', 'content': userPrompt},
    ];

    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${settings.apiKey}',
          },
          body: jsonEncode({
            'model': settings.model,
            'messages': messages,
          }),
        )
        .timeout(const Duration(seconds: 35));

    if (response.statusCode != 200) {
      return 'فشل الاتصال بالمزود (كود ${response.statusCode}): راجع Base URL ومفتاح API في الإعدادات.';
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>? ?? const [];
    if (choices.isEmpty) return 'لم يرجع الموديل ردًا.';
    final message = (choices.first as Map<String, dynamic>)['message']
        as Map<String, dynamic>?;
    return message?['content']?.toString().trim() ?? 'رد فارغ.';
  }

  String _offlineBeginnerGuidance(
    LearningTrack track,
    String prompt,
    TrackLesson? lesson,
  ) {
    final focus = lesson != null ? 'الدرس الحالي: ${lesson.title}\n' : '';
    return '''
أنا جاهز أساعدك في مسار **${track.name}**!
$focus
عشان أرد عليك بذكاء كامل وأراجع أكوادك لحظيًا، افتح تبويب **الإعدادات** وأضف مفتاح **Gemini API** (مجاني من Google AI Studio) أو أي OpenAI-compatible API.

لحد ما تضيف المفتاح، دي نصيحة سريعة لسؤالك ("$prompt"):
• قسّم المشكلة لمدخلات (Input) ومعالجة (Logic) ومخرجات (Output).
• جرّب تكتب أصغر نسخة شغالة من الكود الأول وتختبرها على مثال بسيط.
• في مسارات المسابقات، استخدم long long للأرقام الكبيرة و "\n" بدل endl.
''';
  }
}
