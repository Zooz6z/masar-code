import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/track_models.dart';

enum ModelProbeStatus { working, failed, untested }

class VerifiedModelInfo {
  final String id;
  final ModelProbeStatus status;
  final int latencyMs;
  final String note;

  const VerifiedModelInfo({
    required this.id,
    required this.status,
    this.latencyMs = 0,
    this.note = '',
  });
}

class ModelTestResult {
  final bool success;
  final String message;
  final int latencyMs;

  const ModelTestResult({
    required this.success,
    required this.message,
    required this.latencyMs,
  });
}

class AiMentorService {
  /// Fetches real available models from Gemini API or OpenAI-compatible API.
  Future<List<String>> fetchAvailableModels(AiProviderSettings settings) async {
    final key = settings.apiKey.trim();
    if (key.isEmpty) {
      throw Exception('أدخل مفتاح API أولاً لجلب الموديلات المتاحة.');
    }
    final base = settings.baseUrl.trim().replaceAll(RegExp(r'/$'), '');

    if (settings.providerType == 'gemini') {
      final uri = Uri.parse('$base/models?key=$key');
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw Exception('فشل جلب الموديلات من Gemini (كود ${res.statusCode}).');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawModels = data['models'] as List<dynamic>? ?? const [];
      final ids = <String>[];
      for (final item in rawModels) {
        if (item is! Map<String, dynamic>) continue;
        final methods = (item['supportedGenerationMethods'] as List<dynamic>? ??
                const [])
            .map((e) => e.toString())
            .toList();
        if (methods.isNotEmpty && !methods.contains('generateContent')) {
          continue;
        }
        final rawName = (item['name'] as String? ?? '').trim();
        final clean = rawName.replaceFirst('models/', '');
        if (clean.isNotEmpty && !clean.contains('embedding')) {
          ids.add(clean);
        }
      }
      ids.sort();
      return ids;
    } else {
      final uri = Uri.parse('$base/models');
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $key'},
      ).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw Exception('فشل جلب الموديلات (كود ${res.statusCode}).');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawModels = data['data'] as List<dynamic>? ?? const [];
      final ids = rawModels
          .whereType<Map<String, dynamic>>()
          .map((m) => (m['id'] as String? ?? '').trim())
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();
      return ids;
    }
  }

  /// Fetches all models from the provider AND probes top candidates against
  /// the user's real API key so working models are clearly marked at the top!
  Future<List<VerifiedModelInfo>> fetchAndVerifyModels(
    AiProviderSettings settings,
  ) async {
    final allIds = await fetchAvailableModels(settings);
    if (allIds.isEmpty) return const [];

    final preferred = settings.providerType == 'gemini'
        ? const [
            'gemini-3.5-flash-lite',
            'gemini-3.6-flash',
            'gemini-3.8-flash',
            'gemini-3-flash-preview',
            'gemini-2.5-flash-lite',
            'gemini-2.5-flash',
          ]
        : const [
            'gpt-4o-mini',
            'gpt-4.1-mini',
            'llama-3.3-70b-versatile',
            'deepseek-chat',
          ];

    final toProbe = <String>[];
    for (final p in preferred) {
      if (allIds.contains(p)) toProbe.add(p);
      if (toProbe.length >= 7) break;
    }
    for (final id in allIds) {
      if (toProbe.length >= 7) break;
      if (!toProbe.contains(id) &&
          id.contains('flash') &&
          !id.contains('tts') &&
          !id.contains('image') &&
          !id.contains('audio')) {
        toProbe.add(id);
      }
    }
    if (toProbe.isEmpty) {
      toProbe.addAll(allIds.take(5));
    }

    final probeResults = await Future.wait(
      toProbe.map((modelId) async {
        final res = await testConnection(
          AiProviderSettings(
            providerType: settings.providerType,
            apiKey: settings.apiKey,
            baseUrl: settings.baseUrl,
            model: modelId,
          ),
        );
        return VerifiedModelInfo(
          id: modelId,
          status:
              res.success ? ModelProbeStatus.working : ModelProbeStatus.failed,
          latencyMs: res.latencyMs,
          note: res.success ? 'شغال مع مفتاحك' : 'غير متاح على مفتاحك',
        );
      }),
    );

    final byId = {for (final p in probeResults) p.id: p};
    final working = probeResults
        .where((p) => p.status == ModelProbeStatus.working)
        .toList()
      ..sort((a, b) => a.latencyMs.compareTo(b.latencyMs));
    final failed = probeResults
        .where((p) => p.status == ModelProbeStatus.failed)
        .toList();
    final untested = allIds
        .where((id) => !byId.containsKey(id))
        .map(
          (id) => VerifiedModelInfo(
            id: id,
            status: ModelProbeStatus.untested,
          ),
        )
        .toList();

    return [...working, ...untested, ...failed];
  }

  /// Sends a live test prompt to verify API key, Base URL, and Model Name.
  Future<ModelTestResult> testConnection(AiProviderSettings settings) async {
    final key = settings.apiKey.trim();
    if (key.isEmpty) {
      return const ModelTestResult(
        success: false,
        message: 'أدخل مفتاح API أولاً قبل الاختبار.',
        latencyMs: 0,
      );
    }

    final sw = Stopwatch()..start();
    try {
      final base = settings.baseUrl.trim().replaceAll(RegExp(r'/$'), '');
      if (settings.providerType == 'gemini') {
        final uri = Uri.parse(
          '$base/models/${settings.model.trim()}:generateContent?key=$key',
        );
        final res = await http
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'contents': [
                  {
                    'role': 'user',
                    'parts': [
                      {'text': 'Reply with OK only.'}
                    ],
                  }
                ],
              }),
            )
            .timeout(const Duration(seconds: 20));
        sw.stop();
        if (res.statusCode == 200) {
          return ModelTestResult(
            success: true,
            message: 'متصل بنجاح مع ${settings.model}',
            latencyMs: sw.elapsedMilliseconds,
          );
        }
        return ModelTestResult(
          success: false,
          message: 'فشل الاتصال (كود ${res.statusCode}) — راجع اسم الموديل والمفتاح.',
          latencyMs: sw.elapsedMilliseconds,
        );
      } else {
        final uri = Uri.parse('$base/chat/completions');
        final res = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $key',
              },
              body: jsonEncode({
                'model': settings.model.trim(),
                'messages': const [
                  {'role': 'user', 'content': 'Reply with OK only.'}
                ],
                'max_tokens': 8,
              }),
            )
            .timeout(const Duration(seconds: 20));
        sw.stop();
        if (res.statusCode == 200) {
          return ModelTestResult(
            success: true,
            message: 'متصل بنجاح مع ${settings.model}',
            latencyMs: sw.elapsedMilliseconds,
          );
        }
        return ModelTestResult(
          success: false,
          message: 'فشل الاتصال (كود ${res.statusCode}) — راجع Base URL والموديل.',
          latencyMs: sw.elapsedMilliseconds,
        );
      }
    } catch (e) {
      sw.stop();
      return ModelTestResult(
        success: false,
        message: 'تعذر الاتصال: $e',
        latencyMs: sw.elapsedMilliseconds,
      );
    }
  }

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
2. نظّم إجابتك بعناوين قصيرة (###) وخطوات مرقمة وكروت كود (```) وتلميحات (> 💡).
3. في مسائل المسابقات (ECPC/ACPC/ICPC)، ابدأ بتلميح تدريجي ولا تعطِ الحل النهائي إلا إذا طلب المستخدم ذلك صراحة.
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
          headers: const {'Content-Type': 'application/json'},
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
      return 'فشل طلب Gemini (كود ${response.statusCode}): جرّب "اختبار الموديل" أو "جلب الموديلات" من الإعدادات.';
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
      return 'فشل الاتصال بالمزود (كود ${response.statusCode}): راجع Base URL وجرّب "اختبار الموديل" في الإعدادات.';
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
    final focus = lesson != null ? 'الدرس الحالي: **${lesson.title}**\n' : '';
    return '''
### جاهز أساعدك في مسار ${track.name}
$focus
> 💡 افتح تبويب **الإعدادات** وأضف مفتاح API ثم اضغط **جلب الموديلات** و**اختبار الموديل** لتفعيل المدرب الذكي بالكامل.

لحد ما تضيف المفتاح، دي خطوات سريعة لسؤالك ("$prompt"):
1. قسّم المشكلة لمدخلات (`Input`) ومعالجة (`Logic`) ومخرجات (`Output`).
2. اكتب أصغر نسخة شغالة من الكود الأول وجرّبها على مثال بسيط.
3. في المسابقات، استخدم `long long` للأرقام الكبيرة و `\\n` بدل `endl`.
''';
  }
}
