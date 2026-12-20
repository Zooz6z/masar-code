import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../services/ai_mentor_service.dart';
import '../services/haptics_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  final ScrollController? scrollController;
  final LearningTrack activeTrack;
  final Set<String> completedLessons;
  final bool isDark;
  final AiProviderSettings aiSettings;
  final SmartNotificationSettings notifSettings;
  final ValueChanged<bool> onToggleDarkMode;
  final ValueChanged<AiProviderSettings> onUpdateAiSettings;
  final ValueChanged<SmartNotificationSettings> onUpdateNotifSettings;

  const SettingsScreen({
    super.key,
    this.scrollController,
    required this.activeTrack,
    required this.completedLessons,
    required this.isDark,
    required this.aiSettings,
    required this.notifSettings,
    required this.onToggleDarkMode,
    required this.onUpdateAiSettings,
    required this.onUpdateNotifSettings,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AiMentorService _aiService = AiMentorService();
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _baseUrlCtrl;
  late TextEditingController _modelCtrl;
  late String _providerType;

  bool _fetchingModels = false;
  bool _testingModel = false;
  List<VerifiedModelInfo> _fetchedModels = const [];
  ModelTestResult? _lastTest;

  @override
  void initState() {
    super.initState();
    _providerType = widget.aiSettings.providerType;
    _apiKeyCtrl = TextEditingController(text: widget.aiSettings.apiKey);
    _baseUrlCtrl = TextEditingController(text: widget.aiSettings.baseUrl);
    _modelCtrl = TextEditingController(text: widget.aiSettings.model);
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _baseUrlCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  AiProviderSettings _currentDraftSettings() => AiProviderSettings(
        providerType: _providerType,
        apiKey: _apiKeyCtrl.text.trim(),
        baseUrl: _baseUrlCtrl.text.trim(),
        model: _modelCtrl.text.trim(),
      );

  Future<void> _openUrl(String url) async {
    Haptics.light();
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _saveAi() {
    Haptics.medium();
    FocusScope.of(context).unfocus();
    widget.onUpdateAiSettings(_currentDraftSettings());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ إعدادات المدرب الذكي بنجاح'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _fetchModels() async {
    Haptics.light();
    FocusScope.of(context).unfocus();
    setState(() {
      _fetchingModels = true;
      _lastTest = null;
    });
    try {
      final models =
          await _aiService.fetchAndVerifyModels(_currentDraftSettings());
      if (!mounted) return;
      setState(() {
        _fetchedModels = models;
        _fetchingModels = false;
      });
      if (models.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لم يتم العثور على موديلات لهذا المفتاح.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      _showModelPickerSheet(models);
    } catch (e) {
      if (!mounted) return;
      setState(() => _fetchingModels = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showModelPickerSheet(List<VerifiedModelInfo> models) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    String search = '';
    final localModels = List<VerifiedModelInfo>.from(models);
    final workingCount =
        localModels.where((m) => m.status == ModelProbeStatus.working).length;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final visible = search.trim().isEmpty
              ? localModels
              : localModels
                  .where(
                    (m) => m.id.toLowerCase().contains(search.toLowerCase()),
                  )
                  .toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.94,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        workingCount > 0
                            ? 'الموديلات المتوافقة مع مفتاحك ($workingCount شغال الآن)'
                            : 'الموديلات المتاحة (${localModels.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'الموديلات المعلّمة بالأخضر تم اختبارها فعلياً وشغالة على مفتاح الـ API بتاعك.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        onChanged: (v) => setSheetState(() => search = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم الموديل...',
                          prefixIcon:
                              const Icon(CupertinoIcons.search, size: 18),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    physics: AppTheme.smoothPhysics,
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                    itemCount: visible.length,
                    itemBuilder: (_, idx) {
                      final item = visible[idx];
                      final isSelected = item.id == _modelCtrl.text.trim();
                      final isWorking =
                          item.status == ModelProbeStatus.working;
                      final isFailed = item.status == ModelProbeStatus.failed;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(
                          isWorking
                              ? CupertinoIcons.check_mark_circled_solid
                              : (isFailed
                                  ? CupertinoIcons.xmark_circle_fill
                                  : CupertinoIcons.sparkles),
                          color: isWorking
                              ? const Color(0xFF10B981)
                              : (isFailed
                                  ? const Color(0xFFEF4444)
                                  : (isSelected ? accent : null)),
                          size: 20,
                        ),
                        title: Text(
                          item.id,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight:
                                isWorking || isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                          ),
                        ),
                        subtitle: isWorking
                            ? Text(
                                '✓ شغال مع مفتاحك • ${item.latencyMs}ms',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF10B981),
                                ),
                              )
                            : (isFailed
                                ? const Text(
                                    'غير متاح أو تجاوز الحد على مفتاحك',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFFEF4444),
                                    ),
                                  )
                                : null),
                        trailing: item.status == ModelProbeStatus.untested
                            ? TextButton(
                                onPressed: () async {
                                  Haptics.tap();
                                  final r = await _aiService.testConnection(
                                    AiProviderSettings(
                                      providerType: _providerType,
                                      apiKey: _apiKeyCtrl.text.trim(),
                                      baseUrl: _baseUrlCtrl.text.trim(),
                                      model: item.id,
                                    ),
                                  );
                                  final origIdx = localModels
                                      .indexWhere((e) => e.id == item.id);
                                  if (origIdx != -1) {
                                    setSheetState(() {
                                      localModels[origIdx] = VerifiedModelInfo(
                                        id: item.id,
                                        status: r.success
                                            ? ModelProbeStatus.working
                                            : ModelProbeStatus.failed,
                                        latencyMs: r.latencyMs,
                                      );
                                    });
                                  }
                                },
                                child: const Text('فحص'),
                              )
                            : null,
                        onTap: () {
                          Haptics.medium();
                          setState(() => _modelCtrl.text = item.id);
                          widget.onUpdateAiSettings(_currentDraftSettings());
                          Navigator.of(ctx).pop();
                        },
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

  Future<void> _testModel() async {
    Haptics.medium();
    FocusScope.of(context).unfocus();
    setState(() {
      _testingModel = true;
      _lastTest = null;
    });
    final draft = _currentDraftSettings();
    final result = await _aiService.testConnection(draft);
    if (!mounted) return;
    setState(() {
      _testingModel = false;
      _lastTest = result;
    });
    if (result.success) {
      Haptics.heavy();
      widget.onUpdateAiSettings(draft);
    }
  }

  Future<void> _pickTime() async {
    Haptics.tap();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: widget.notifSettings.hour,
        minute: widget.notifSettings.minute,
      ),
    );
    if (picked == null) return;
    Haptics.medium();
    widget.onUpdateNotifSettings(
      widget.notifSettings.copyWith(hour: picked.hour, minute: picked.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.activeTrack.accentColor;
    final timeStr =
        '${widget.notifSettings.hour.toString().padLeft(2, '0')}:${widget.notifSettings.minute.toString().padLeft(2, '0')}';

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.translucent,
      child: ListView(
        controller: widget.scrollController,
        physics: AppTheme.smoothPhysics,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16,
          122,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 128,
        ),
        children: [
          // Theme Card
          CleanCard(
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    widget.isDark
                        ? CupertinoIcons.moon_stars_fill
                        : CupertinoIcons.sun_max_fill,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الوضع الليلي (Dark Mode)',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.isDark
                            ? 'الوضع الداكن مُفعّل الآن'
                            : 'الوضع الفاتح الزجاجي مُفعّل (الأساسي)',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: widget.isDark,
                  activeTrackColor: accent,
                  onChanged: (v) {
                    Haptics.tap();
                    widget.onToggleDarkMode(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // AI Provider Card (with Fetch Models + Live Test)
          CleanCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'إعدادات المدرب الذكي (AI API)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'gemini', label: Text('Gemini')),
                    ButtonSegment(
                        value: 'openai', label: Text('OpenAI / Custom')),
                  ],
                  selected: {_providerType},
                  onSelectionChanged: (s) {
                    Haptics.tap();
                    final next = s.first;
                    setState(() {
                      _providerType = next;
                      _lastTest = null;
                      if (next == 'gemini') {
                        _baseUrlCtrl.text =
                            'https://generativelanguage.googleapis.com/v1beta';
                        _modelCtrl.text = 'gemini-3.5-flash-lite';
                      } else {
                        _baseUrlCtrl.text = 'https://api.openai.com/v1';
                        _modelCtrl.text = 'gpt-4o-mini';
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _apiKeyCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'API Key',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _baseUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Base URL',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _modelCtrl,
                  decoration: InputDecoration(
                    labelText: 'Model Name',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    suffixIcon: _fetchedModels.isNotEmpty
                        ? IconButton(
                            onPressed: () =>
                                _showModelPickerSheet(_fetchedModels),
                            icon: const Icon(CupertinoIcons.chevron_down),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _fetchingModels ? null : _fetchModels,
                        icon: _fetchingModels
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(CupertinoIcons.cloud_download,
                                size: 16),
                        label: const Text(
                          'جلب الموديلات',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _testingModel ? null : _testModel,
                        icon: _testingModel
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(CupertinoIcons.bolt_circle, size: 16),
                        label: const Text(
                          'تجربة الموديل',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_lastTest != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: (_lastTest!.success
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444))
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (_lastTest!.success
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444))
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _lastTest!.success
                              ? CupertinoIcons.check_mark_circled_solid
                              : CupertinoIcons.xmark_circle_fill,
                          size: 18,
                          color: _lastTest!.success
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _lastTest!.success
                                ? '${_lastTest!.message} (${_lastTest!.latencyMs}ms)'
                                : _lastTest!.message,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _saveAi,
                    icon: const Icon(CupertinoIcons.checkmark_alt, size: 17),
                    label: const Text(
                      'حفظ إعدادات الـ AI',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Smart Notifications Card
          CleanCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'الإشعارات الذكية للمذاكرة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تفعيل التذكير اليومي',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'تذكير ذكي باسم الدرس القادم في مسارك',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: widget.notifSettings.enabled,
                      activeTrackColor: accent,
                      onChanged: (v) {
                        Haptics.tap();
                        widget.onUpdateNotifSettings(
                          widget.notifSettings.copyWith(enabled: v),
                        );
                      },
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'وضع الامتحانات (20 دقيقة يومياً)',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'تخفيف الحمل اليومي مع الحفاظ على الـ Streak',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: widget.notifSettings.examMode,
                      activeTrackColor: accent,
                      onChanged: (v) {
                        Haptics.tap();
                        widget.onUpdateNotifSettings(
                          widget.notifSettings.copyWith(examMode: v),
                        );
                      },
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(CupertinoIcons.clock, size: 16),
                        label: Text('الوقت: $timeStr'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Haptics.heavy();
                          final nextLesson = widget.activeTrack.allLessons
                              .cast<TrackLesson?>()
                              .firstWhere(
                                (l) =>
                                    l != null &&
                                    !widget.completedLessons.contains(l.id),
                                orElse: () => null,
                              );
                          SmartNotificationService.instance.showInstantPreview(
                            settings: widget.notifSettings,
                            activeTrack: widget.activeTrack,
                            nextLesson: nextLesson,
                          );
                        },
                        icon: const Icon(CupertinoIcons.bell_fill, size: 15),
                        label: const Text('تجربة إشعار'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // About Developer Card
          CleanCard(
            borderColor: accent.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accent,
                            widget.activeTrack.secondaryColor,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        CupertinoIcons.person_crop_circle_badge_checkmark,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'حول المطور',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey,
                            ),
                          ),
                          const Text(
                            'م. زياد صابر (Eng. Zeyad Saber)',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'مسار كود • الإصدار v3.5.0',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'تطبيق "مسار كود" منصة عربية متكاملة لتعلم البرمجة والمسابقات البرمجية بتصميم Liquid Glass انسيابي، ومشغّل فيديو داخلي، وربط مباشر بـ roadmap.sh و Codeforces API، ومدرب ذكاء اصطناعي تفاعلي.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.55,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _openUrl('https://github.com/ZeyadSaberDev'),
                    icon: const Icon(
                      CupertinoIcons.chevron_left_slash_chevron_right,
                      size: 16,
                    ),
                    label: const Text(
                      'حساب المطور على GitHub (ZeyadSaberDev)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
