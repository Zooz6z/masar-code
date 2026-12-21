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
                'generationConfig': {'maxOutputTokens': 8},
              }),
            )
            .timeout(const Duration(seconds: 15));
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
          message:
              'فشل الاتصال (كود ${res.statusCode}) — راجع اسم الموديل والمفتاح.',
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
            .timeout(const Duration(seconds: 15));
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
          message:
              'فشل الاتصال (كود ${res.statusCode}) — راجع Base URL والموديل.',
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

  /// Real-time SSE token streaming with automatic non-streaming fallback so AI NEVER stays silent.
  Stream<String> askMentorStream({
    required AiProviderSettings settings,
    required LearningTrack activeTrack,
    required String userPrompt,
    required List<ChatMessage> history,
    TrackLesson? focusedLesson,
    String mentorMode = 'explain',
  }) async* {
    if (settings.apiKey.trim().isEmpty) {
      yield _offlineBeginnerGuidance(activeTrack, userPrompt, focusedLesson);
      return;
    }

    final systemInstruction = _buildSystemPrompt(activeTrack, focusedLesson, mentorMode);

    try {
      if (settings.providerType == 'gemini') {
        yield* _streamGeminiWithFallback(
          settings: settings,
          systemInstruction: systemInstruction,
          history: history,
          userPrompt: userPrompt,
        );
      } else {
        yield* _streamOpenAiWithFallback(
          settings: settings,
          systemInstruction: systemInstruction,
          history: history,
          userPrompt: userPrompt,
        );
      }
    } catch (e) {
      yield 'حصل خطأ في الاتصال بالـ AI: $e\n\nتأكد من الإنترنت ومفتاح API في الإعدادات.';
    }
  }

  Stream<String> _streamGeminiWithFallback({
    required AiProviderSettings settings,
    required String systemInstruction,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async* {
    final base = settings.baseUrl.trim().replaceAll(RegExp(r'/$'), '');
    final model = settings.model.trim();
    final key = settings.apiKey.trim();

    final recent = history.length > 8
        ? history.sublist(history.length - 8)
        : history;
    final contents = <Map<String, dynamic>>[];
    for (final msg in recent) {
      if (msg.id == 'welcome' || msg.text.trim().isEmpty) continue;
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

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction}
        ]
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.55,
        'maxOutputTokens': 4096,
      },
    });

    var emittedAny = false;
    final client = http.Client();
    try {
      final sseUri = Uri.parse(
        '$base/models/$model:streamGenerateContent?alt=sse&key=$key',
      );
      final req = http.Request('POST', sseUri)
        ..headers['Content-Type'] = 'application/json'
        ..body = body;
      final streamed = await client.send(req).timeout(
            const Duration(seconds: 18),
          );

      if (streamed.statusCode == 200) {
        final lines = streamed.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());
        await for (final line in lines) {
          if (!line.startsWith('data:')) continue;
          final payload = line.substring(5).trim();
          if (payload.isEmpty || payload == '[DONE]') continue;
          try {
            final json = jsonDecode(payload) as Map<String, dynamic>;
            final candidates = json['candidates'] as List<dynamic>? ?? const [];
            if (candidates.isEmpty) continue;
            final parts = ((candidates.first as Map<String, dynamic>)['content']
                    as Map<String, dynamic>?)?['parts'] as List<dynamic>? ??
                const [];
            final chunk = parts
                .map((p) =>
                    (p as Map<String, dynamic>)['text']?.toString() ?? '')
                .join();
            if (chunk.isNotEmpty) {
              emittedAny = true;
              yield chunk;
            }
          } catch (_) {}
        }
      }
    } catch (_) {
      // Fall through cleanly to standard generateContent
    } finally {
      client.close();
    }

    if (emittedAny) return;

    // Reliable non-streaming fallback
    final fallbackUri = Uri.parse('$base/models/$model:generateContent?key=$key');
    final res = await http
        .post(
          fallbackUri,
          headers: const {'Content-Type': 'application/json'},
          body: body,
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode != 200) {
      yield 'فشل طلب Gemini (كود ${res.statusCode}): افتح الإعدادات -> اضغط "جلب الموديلات" واختر موديل معلّم بالأخضر.';
      return;
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) {
      yield 'لم يرجع الموديل ردًا، جرّب إعادة الإرسال.';
      return;
    }
    final parts = ((candidates.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?)?['parts'] as List<dynamic>? ??
        const [];
    final full = parts
        .map((p) => (p as Map<String, dynamic>)['text']?.toString() ?? '')
        .join('\n')
        .trim();
    yield full.isNotEmpty ? full : 'لم يرجع الموديل ردًا، جرّب مرة أخرى.';
  }

  Stream<String> _streamOpenAiWithFallback({
    required AiProviderSettings settings,
    required String systemInstruction,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async* {
    final base = settings.baseUrl.trim().replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse('$base/chat/completions');
    final key = settings.apiKey.trim();

    final recent = history.length > 8
        ? history.sublist(history.length - 8)
        : history;
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemInstruction},
      for (final msg in recent)
        if (msg.id != 'welcome' && msg.text.trim().isEmpty == false)
          {'role': msg.isUser ? 'user' : 'assistant', 'content': msg.text},
      {'role': 'user', 'content': userPrompt},
    ];

    var emittedAny = false;
    final client = http.Client();
    try {
      final request = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..headers['Authorization'] = 'Bearer $key'
        ..body = jsonEncode({
          'model': settings.model.trim(),
          'messages': messages,
          'stream': true,
          'temperature': 0.55,
          'max_tokens': 4096,
        });

      final streamed = await client.send(request).timeout(
            const Duration(seconds: 18),
          );

      if (streamed.statusCode == 200) {
        final lines = streamed.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());
        await for (final line in lines) {
          if (!line.startsWith('data:')) continue;
          final payload = line.substring(5).trim();
          if (payload.isEmpty || payload == '[DONE]') continue;
          try {
            final json = jsonDecode(payload) as Map<String, dynamic>;
            final choices = json['choices'] as List<dynamic>? ?? const [];
            if (choices.isEmpty) continue;
            final delta = (choices.first as Map<String, dynamic>)['delta']
                as Map<String, dynamic>?;
            final chunk = delta?['content']?.toString() ?? '';
            if (chunk.isNotEmpty) {
              emittedAny = true;
              yield chunk;
            }
          } catch (_) {}
        }
      }
    } catch (_) {
      // Fall through cleanly to non-streaming request
    } finally {
      client.close();
    }

    if (emittedAny) return;

    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $key',
          },
          body: jsonEncode({
            'model': settings.model.trim(),
            'messages': messages,
            'temperature': 0.55,
            'max_tokens': 4096,
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode != 200) {
      yield 'فشل الاتصال بالمزود (كود ${res.statusCode}): راجع Base URL والموديل في الإعدادات.';
      return;
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>? ?? const [];
    if (choices.isEmpty) {
      yield 'لم يرجع الموديل ردًا.';
      return;
    }
    final message =
        (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>?;
    yield message?['content']?.toString().trim() ?? 'رد فارغ.';
  }

  String _buildSystemPrompt(
      LearningTrack track, TrackLesson? lesson, String mentorMode) {
    final lessonContext = lesson == null
        ? ''
        : 'الدرس المختار حالياً: "${lesson.title}" — الملخص: ${lesson.summary}.';
    final modeInstruction = switch (mentorMode) {
      'solve' =>
        'الوضع النشط: حل مسائل ECPC/Codeforces — حلّل الفكرة تدريجياً، اذكر التعقيد الزمني Big-O والحالات الحدية (Edge Cases) ثم اعرض كود C++20 نظيف ومختصر.',
      'review' =>
        'الوضع النشط: مراجعة وتصحيح الكود — اكتشف الأخطاء المنطقية والـ TLE/WA بدقة واعرض النسخة المحسنة مع شرح سبب كل تعديل.',
      'quiz' =>
        'الوضع النشط: اختبار تفاعلي سريع — اعرض سؤالاً عملياً أو مسألة قصيرة بمستوى الطالب وانتظر إجابته أو أعطه 3 اختيارات مع تلميح.',
      _ =>
        'الوضع النشط: شرح مبسط من الصفر — ابدأ بفكرة واضحة من الواقع، ثم مثال كود جاهز للتنفيذ، ثم 3 نقاط ذهبية وتمرين تطبيقي صغير.',
    };
    return '''
أنت المدرس والمدرب الذكي الأعلى كفاءة داخل تطبيق "مسار كود" (إعداد م. زياد صابر).
المسار النشط: ${track.name} (${track.level}).
دورك المتخصص: ${track.aiRole}
$lessonContext
$modeInstruction
قواعد الرد الذهبية:
1. اشرح بلهجة مصرية تقنية راقية وواضحة ومباشرة بدون حشو، واحتفظ بالمصطلحات البرمجية والأكواد بالإنجليزية السليمة.
2. نظّم إجابتك بعناوين واضحة (###) وخطوات مرقمة وكروت كود (```cpp أو اللغة المناسبة) وتلميحات (> 💡).
3. عند شرح أي درس جديد، تأكد أن الطالب يفهمه من الصفر تماماً مع مثال عملي وأهم خطأ شائع يتجنبه.
''';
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
> 💡 افتح تبويب **الإعدادات** وأضف مفتاح API ثم اضغط **جلب الموديلات** لاختيار موديل شغال وتفعيل المدرب الذكي بالكامل.

لحد ما تضيف المفتاح، دي خطوات سريعة لسؤالك ("$prompt"):
1. قسّم المشكلة لمدخلات (`Input`) ومعالجة (`Logic`) ومخرجات (`Output`).
2. اكتب أصغر نسخة شغالة من الكود الأول وجرّبها على مثال بسيط.
3. في المسابقات، استخدم `long long` للأرقام الكبيرة و `\\n` بدل `endl`.
''';
  }
}
