import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../models/track_models.dart';
import '../services/notification_service.dart';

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
      padding: const EdgeInsets.fromLTRB(16, 108, 16, 110),
      children: [
        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 8),
          child: Text(
            'الإشعارات الذكية المتكيفة',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
        GlassGroupedSection(
          surfaceStyle: GlassSurfaceStyle.solid,
          children: [
            GlassListTile(
              title: const Text('تفعيل التذكير اليومي الذكي'),
              subtitle: Text('مربوط بمسار ${widget.activeTrack.name}'),
              trailing: GlassSwitch(
                value: widget.notifSettings.enabled,
                onChanged: (v) => widget.onUpdateNotifSettings(
                  widget.notifSettings.copyWith(enabled: v),
                ),
              ),
            ),
            GlassListTile(
              title: const Text('وضع الامتحانات (20 دقيقة خفيفة)'),
              subtitle: const Text('يخفف التذكير تلقائيًا أثناء فترة الفاينل'),
              trailing: GlassSwitch(
                value: widget.notifSettings.examMode,
                onChanged: (v) => widget.onUpdateNotifSettings(
                  widget.notifSettings.copyWith(examMode: v),
                ),
              ),
            ),
            GlassListTile(
              title: const Text('وقت الإشعار اليومي'),
              subtitle: Text('الساعة $formattedTime'),
              trailing: const Icon(CupertinoIcons.clock),
              onTap: _pickTime,
            ),
            GlassListTile(
              title: const Text('تجربة إشعار ذكي الآن'),
              subtitle: const Text('يعرض معاينة فورية للإشعار على موبايلك'),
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
        const SizedBox(height: 18),

        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 8),
          child: Text(
            'إعدادات المدرب الذكي (AI Provider)',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
        GlassContainer.card(
          surfaceStyle: GlassSurfaceStyle.solid,
          child: Padding(
            padding: const EdgeInsets.all(16),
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
                const SizedBox(height: 12),
                TextField(
                  controller: _apiKeyCtrl,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'API Key',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _baseUrlCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'Base URL',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _modelCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'Model Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saveAi,
                  icon: const Icon(CupertinoIcons.checkmark_alt),
                  label: const Text('حفظ إعدادات الـ AI'),
                  style: FilledButton.styleFrom(backgroundColor: accent),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        const Padding(
          padding: EdgeInsets.only(right: 6, bottom: 8),
          child: Text(
            'المظهر',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
        GlassGroupedSection(
          surfaceStyle: GlassSurfaceStyle.solid,
          children: [
            GlassListTile(
              title: const Text('الوضع الداكن (Optical Dark Glass)'),
              trailing: GlassSwitch(
                value: widget.isDark,
                onChanged: widget.onToggleDarkMode,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
