import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/track_models.dart';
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

  TrackLesson? get _nextLesson {
    for (final l in widget.activeTrack.allLessons) {
      if (!widget.completedLessons.contains(l.id)) return l;
    }
    return null;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: widget.notifSettings.hour,
        minute: widget.notifSettings.minute,
      ),
    );
    if (picked != null) {
      widget.onUpdateNotifSettings(
        widget.notifSettings.copyWith(hour: picked.hour, minute: picked.minute),
      );
    }
  }

  void _saveAi() {
    widget.onUpdateAiSettings(
      AiProviderSettings(
        providerType: _providerType,
        apiKey: _apiKeyCtrl.text.trim(),
        baseUrl: _baseUrlCtrl.text.trim(),
        model: _modelCtrl.text.trim(),
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ إعدادات الـ AI بنجاح')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.activeTrack.accentColor;
    final formattedTime =
        '${widget.notifSettings.hour.toString().padLeft(2, '0')}:${widget.notifSettings.minute.toString().padLeft(2, '0')}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 122, 16, 122),
      children: [
        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 10),
          child: Text(
            'الإشعارات الذكية المتكيفة',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
        ),
        CleanCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              _switchRow(
                title: 'تفعيل التذكير اليومي الذكي',
                subtitle: 'مربوط بمسار ${widget.activeTrack.name}',
                value: widget.notifSettings.enabled,
                accent: accent,
                onChanged: (v) => widget.onUpdateNotifSettings(
                  widget.notifSettings.copyWith(enabled: v),
                ),
              ),
              const Divider(height: 1),
              _switchRow(
                title: 'وضع الامتحانات (20 دقيقة خفيفة)',
                subtitle: 'يخفف التذكير تلقائيًا أثناء فترة الفاينل',
                value: widget.notifSettings.examMode,
                accent: accent,
                onChanged: (v) => widget.onUpdateNotifSettings(
                  widget.notifSettings.copyWith(examMode: v),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('وقت الإشعار اليومي',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('الساعة $formattedTime',
                    style: const TextStyle(fontSize: 12.5)),
                trailing: Icon(CupertinoIcons.clock, color: accent),
                onTap: _pickTime,
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تجربة إشعار ذكي الآن',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('يعرض معاينة فورية للإشعار على موبايلك',
                    style: TextStyle(fontSize: 12.5)),
                trailing: Icon(CupertinoIcons.bell_fill, color: accent),
                onTap: () async {
                  await SmartNotificationService.instance.showInstantPreview(
                    settings: widget.notifSettings,
                    activeTrack: widget.activeTrack,
                    nextLesson: _nextLesson,
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 10),
          child: Text(
            'إعدادات المدرب الذكي (AI Provider)',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
        ),
        CleanCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'gemini', label: Text('Gemini API')),
                  ButtonSegment(
                    value: 'openai_compatible',
                    label: Text('OpenAI-Compatible'),
                  ),
                ],
                selected: {_providerType},
                onSelectionChanged: (s) {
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
              const SizedBox(height: 14),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: true,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'API Key',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _baseUrlCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'Base URL',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _modelCtrl,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'Model Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _saveAi,
                icon: const Icon(CupertinoIcons.checkmark_alt),
                label: const Text('حفظ إعدادات الـ AI'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 10),
          child: Text(
            'المظهر',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
          ),
        ),
        CleanCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: _switchRow(
            title: 'الوضع الداكن (Optical Dark Glass)',
            subtitle: 'تبديل فوري بين الوضع الليلي والنهاري',
            value: widget.isDark,
            accent: accent,
            onChanged: widget.onToggleDarkMode,
          ),
        ),
      ],
    );
  }

  Widget _switchRow({
    required String title,
    required String subtitle,
    required bool value,
    required Color accent,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.color
                        ?.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CupertinoSwitch(
            value: value,
            activeTrackColor: accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
