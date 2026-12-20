import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/track_models.dart';
import '../services/haptics_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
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
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _baseUrlCtrl;
  late TextEditingController _modelCtrl;
  late String _providerType;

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
    widget.onUpdateAiSettings(
      AiProviderSettings(
        providerType: _providerType,
        apiKey: _apiKeyCtrl.text.trim(),
        baseUrl: _baseUrlCtrl.text.trim(),
        model: _modelCtrl.text.trim(),
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم حفظ إعدادات المدرب الذكي بنجاح'),
        behavior: SnackBarBehavior.floating,
      ),
    );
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

          // AI Provider Card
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
                      if (next == 'gemini') {
                        _baseUrlCtrl.text =
                            'https://generativelanguage.googleapis.com/v1beta';
                        _modelCtrl.text = 'gemini-2.5-flash';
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
                  decoration: const InputDecoration(
                    labelText: 'Model Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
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
                            'مسار كود • الإصدار v3.0.0',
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
                  'تطبيق "مسار كود" منصة عربية متكاملة لتعلم البرمجة والمسابقات البرمجية (ECPC / ACPC / ICPC / Codeforces / LeetCode) بتصميم زجاجي انسيابي ومدرب ذكاء اصطناعي تفاعلي.',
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
