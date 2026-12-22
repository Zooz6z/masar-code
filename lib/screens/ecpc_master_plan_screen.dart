import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/ecpc_plan_models.dart';
import '../services/ecpc_plan_service.dart';
import '../services/haptics_service.dart';
import '../services/youtube_engine_service.dart';
import '../theme/app_theme.dart';
import 'native_video_player_screen.dart';

class EcpcMasterPlanScreen extends StatefulWidget {
  final ScrollController scrollController;
  final Color accent;
  final bool isDark;

  const EcpcMasterPlanScreen({
    super.key,
    required this.scrollController,
    required this.accent,
    required this.isDark,
  });

  @override
  State<EcpcMasterPlanScreen> createState() => _EcpcMasterPlanScreenState();
}

class _EcpcMasterPlanScreenState extends State<EcpcMasterPlanScreen> {
  final EcpcPlanService _service = EcpcPlanService.instance;
  final TextEditingController _searchCtrl = TextEditingController();

  EcpcPlanData? _plan;
  EcpcUserProgress _progress = const EcpcUserProgress();
  bool _loading = true;
  int _selectedPhase = 0; // 0 = All
  bool _onlyIncomplete = false;
  String _searchQuery = '';

  static const Color _emerald = Color(0xFF059669);
  static const Color _cyan = Color(0xFF0891B2);
  static const Color _amber = Color(0xFFD97706);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final plan = await _service.loadPlan();
    final progress = await _service.loadProgress();
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _progress = progress;
      _loading = false;
    });
  }

  Future<void> _saveProgress(EcpcUserProgress updated) async {
    setState(() => _progress = updated);
    await _service.saveProgress(updated);
  }

  void _toggleTask(String taskId) {
    Haptics.tap();
    final next = Set<String>.from(_progress.completedTaskIds);
    if (next.contains(taskId)) {
      next.remove(taskId);
    } else {
      next.add(taskId);
    }
    _saveProgress(
      EcpcUserProgress(
        completedTaskIds: next,
        postponements: _progress.postponements,
        wpmHistory: _progress.wpmHistory,
      ),
    );
  }

  Future<void> _openTask(EcpcPlanTask task, EcpcPlanUnit unit) async {
    Haptics.tap();
    final vid = task.youtubeVideoId;
    if (vid != null) {
      final queue = unit.items
          .where((item) => item.youtubeVideoId != null)
          .map(
            (item) => YtVideoItem(
              videoId: item.youtubeVideoId!,
              title: '${item.badge} • ${item.title}',
              author: item.type == 'solve'
                  ? 'حل وتطبيق عملي • ECPC 2027'
                  : 'مسار كود • ECPC 2027',
              duration: null,
              thumbnailUrl:
                  'https://i.ytimg.com/vi/${item.youtubeVideoId}/hqdefault.jpg',
            ),
          )
          .toList();

      final initialVideo = queue.firstWhere(
        (v) => v.videoId == vid,
        orElse: () => YtVideoItem(
          videoId: vid,
          title: '${task.badge} • ${task.title}',
          author: 'مسار كود • ECPC 2027',
          duration: null,
          thumbnailUrl: 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
        ),
      );

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NativeVideoPlayerScreen(
            title: '${task.badge} • ${task.title}',
            urlOrQuery: task.url,
            accent: task.type == 'solve' ? _amber : _emerald,
            isDark: widget.isDark,
            initialVideo: initialVideo,
            initialQueue: queue,
          ),
        ),
      );
      return;
    }

    await _launchExternal(task.url);
  }

  Future<void> _launchExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح الرابط الخارجي')),
      );
    }
  }

  Future<void> _showPostponeSheet(EcpcPlanUnit unit) async {
    Haptics.tap();
    int selectedDays = 1;
    final reasonCtrl = TextEditingController();
    const quickReasons = [
      'امتحان مادة في الكلية',
      'تعب أو سفر',
      'مراجعة شيت أسيوط',
      'ضغط مذاكرة أو ظرف طارئ',
    ];

    final result = await showModalBottomSheet<EcpcPostponeEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
        final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
        final muted =
            isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: muted.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      bidiSafe('تأجيل ${unit.label} وتعديل باقي الجدول'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'هيتم ترحيل هذا اليوم وكل الأيام اللي بعده تلقائياً مع حفظ السبب.',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [1, 2, 3, 7].map((d) {
                        final active = selectedDays == d;
                        return ChoiceChip(
                          label: Text(
                            d == 1 ? '+1 يوم' : '+$d أيام',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : fg,
                            ),
                          ),
                          selected: active,
                          selectedColor: _emerald,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.05),
                          onSelected: (_) =>
                              setModalState(() => selectedDays = d),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickReasons.map((r) {
                        return ActionChip(
                          label: Text(r, style: const TextStyle(fontSize: 12)),
                          onPressed: () {
                            reasonCtrl.text = r;
                            setModalState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      style: TextStyle(color: fg, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'اكتب سبب التأجيل (مثال: امتحان ديسكريت)...',
                        hintStyle: TextStyle(color: muted, fontSize: 13),
                        filled: true,
                        fillColor: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: muted.withValues(alpha: 0.25),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _emerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        final reason = reasonCtrl.text.trim().isEmpty
                            ? 'ظرف شخصي'
                            : reasonCtrl.text.trim();
                        final entry = EcpcPostponeEntry(
                          id: DateTime.now().millisecondsSinceEpoch.toString(),
                          unitId: unit.id,
                          unitLabel: unit.label,
                          days: selectedDays,
                          reason: reason,
                          createdAtIso: DateTime.now().toIso8601String(),
                        );
                        Navigator.of(ctx).pop(entry);
                      },
                      icon: const Icon(CupertinoIcons.calendar_badge_plus),
                      label: const Text(
                        'تأكيد التأجيل وترحيل الجدول',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    reasonCtrl.dispose();
    if (result == null) return;
    Haptics.medium();
    final updated = [result, ..._progress.postponements];
    await _saveProgress(
      EcpcUserProgress(
        completedTaskIds: _progress.completedTaskIds,
        postponements: updated,
        wpmHistory: _progress.wpmHistory,
      ),
    );
  }

  Future<void> _showPostponeHistorySheet() async {
    Haptics.tap();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
        final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
        final muted =
            isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final list = _progress.postponements;
            return Container(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: muted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'سجل الأيام المؤجلة والأسباب (${list.length})',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'مفيش أي أيام مؤجلة لحد دلوقتي — ماشي على الجدول تمام!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 13.5),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: list.length,
                        separatorBuilder: (_, index) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final p = list[i];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _amber.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bidiSafe(
                                          '${p.unitLabel} • تأجيل +${p.days} يوم',
                                        ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: fg,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'السبب: ${p.reason}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'تراجع عن التأجيل',
                                  onPressed: () async {
                                    Haptics.tap();
                                    final next = _progress.postponements
                                        .where((e) => e.id != p.id)
                                        .toList();
                                    await _saveProgress(
                                      EcpcUserProgress(
                                        completedTaskIds:
                                            _progress.completedTaskIds,
                                        postponements: next,
                                        wpmHistory: _progress.wpmHistory,
                                      ),
                                    );
                                    setModalState(() {});
                                  },
                                  icon: const Icon(
                                    CupertinoIcons.arrow_uturn_left_circle_fill,
                                    color: _amber,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showLogWpmSheet() async {
    Haptics.tap();
    final wpmCtrl = TextEditingController(
      text: _progress.latestWpm > 0 ? '${_progress.latestWpm}' : '',
    );
    final accCtrl = TextEditingController(text: '96');

    final entry = await showModalBottomSheet<EcpcWpmEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
        final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
        final muted =
            isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  bidiSafe('تسجيل سرعة الكتابة على الكيبورد (WPM)'),
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: wpmCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: fg),
                        decoration: InputDecoration(
                          labelText: 'السرعة (WPM)',
                          hintText: 'مثال: 42',
                          filled: true,
                          fillColor: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: accCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: fg),
                        decoration: InputDecoration(
                          labelText: 'الدقة (%)',
                          hintText: '96',
                          filled: true,
                          fillColor: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _cyan,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    final wpm = int.tryParse(wpmCtrl.text.trim()) ?? 0;
                    if (wpm <= 0 || wpm > 250) return;
                    final acc =
                        (int.tryParse(accCtrl.text.trim()) ?? 95).clamp(50, 100);
                    final now = DateTime.now();
                    Navigator.of(ctx).pop(
                      EcpcWpmEntry(
                        id: now.millisecondsSinceEpoch.toString(),
                        wpm: wpm,
                        accuracy: acc,
                        dateLabel: '${now.day}/${now.month}',
                      ),
                    );
                  },
                  icon: const Icon(CupertinoIcons.keyboard),
                  label: const Text(
                    'حفظ السرعة',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    wpmCtrl.dispose();
    accCtrl.dispose();
    if (entry == null) return;
    Haptics.medium();
    final updated = [entry, ..._progress.wpmHistory].take(12).toList();
    await _saveProgress(
      EcpcUserProgress(
        completedTaskIds: _progress.completedTaskIds,
        postponements: _progress.postponements,
        wpmHistory: updated,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _plan == null) {
      return const Center(child: CupertinoActivityIndicator(radius: 14));
    }

    final plan = _plan!;
    final isDark = widget.isDark;
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final totalTasks = plan.totalItems;
    final completedCount = _progress.completedTaskIds.length;
    final pct = totalTasks == 0 ? 0.0 : completedCount / totalTasks;

    final targetDt = DateTime.tryParse(plan.targetDate) ?? DateTime(2027, 7, 1);
    final daysLeft = targetDt.difference(DateTime.now()).inDays.clamp(0, 999);

    final query = _searchQuery.trim().toLowerCase();
    final filteredUnits = <({int originalIndex, EcpcPlanUnit unit})>[];
    for (int i = 0; i < plan.units.length; i++) {
      final u = plan.units[i];
      if (_selectedPhase != 0 && u.phase != _selectedPhase) continue;
      if (_onlyIncomplete) {
        final allDone = u.items.every(
          (it) => _progress.completedTaskIds.contains(it.id),
        );
        if (allDone) continue;
      }
      if (query.isNotEmpty) {
        final matchUnit = u.title.toLowerCase().contains(query) ||
            u.label.toLowerCase().contains(query) ||
            u.items.any(
              (it) =>
                  it.title.toLowerCase().contains(query) ||
                  it.badge.toLowerCase().contains(query),
            );
        if (!matchUnit) continue;
      }
      filteredUnits.add((originalIndex: i, unit: u));
    }

    return ListView(
      controller: widget.scrollController,
      physics: AppTheme.smoothPhysics,
      padding: const EdgeInsets.fromLTRB(16, 108, 16, 118),
      children: [
        // 1. Hero Countdown & Mastery Progress Card
        CleanCard(
          borderColor: _emerald.withValues(alpha: isDark ? 0.42 : 0.32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _emerald.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      bidiSafe('خطة ECPC 2027 الشاملة'),
                      style: const TextStyle(
                        color: _emerald,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _showPostponeHistorySheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            CupertinoIcons.clock_fill,
                            size: 13,
                            color: _amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'المؤجل: ${_progress.totalPostponedDays} ي',
                            style: const TextStyle(
                              color: _amber,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                bidiSafe('من الصفر في C++ للاحتراف وحل مسابقات ECPC'),
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w900,
                  color: fg,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'كل فيديو شرح أو حل وتطبيق يفتح مباشرة جوه مشغل مسار كود بدون شعار يوتيوب.',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _StatMiniTile(
                      label: 'متبقي للمسابقة',
                      value: '$daysLeft يوم',
                      color: _emerald,
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatMiniTile(
                      label: 'الإنجاز الكلي',
                      value: '$completedCount / $totalTasks',
                      color: _cyan,
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatMiniTile(
                      label: 'سرعة الكيبورد',
                      value: _progress.latestWpm > 0
                          ? '${_progress.latestWpm} WPM'
                          : 'هدف ${plan.targetWpm}',
                      color: _amber,
                      isDark: isDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.1)
                      : const Color(0xFFE2E8F0),
                  valueColor: const AlwaysStoppedAnimation<Color>(_emerald),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Typing Speed Studio Card
        CleanCard(
          borderColor: _cyan.withValues(alpha: isDark ? 0.35 : 0.28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(CupertinoIcons.keyboard, color: _cyan, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bidiSafe('تطوير سرعة الكتابة للكود (الهدف 65+ WPM)'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: fg,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _showLogWpmSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _cyan,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        '+ سجّل سرعتك',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _QuickLinkPill(
                    label: 'TypingClub (أساسيات)',
                    color: _cyan,
                    isDark: isDark,
                    onTap: () => _launchExternal('https://www.typingclub.com/'),
                  ),
                  _QuickLinkPill(
                    label: 'SpeedCoder (رموز C++)',
                    color: _emerald,
                    isDark: isDark,
                    onTap: () =>
                        _launchExternal('https://www.speedcoder.net/'),
                  ),
                  _QuickLinkPill(
                    label: 'Monkeytype (اختبار)',
                    color: _amber,
                    isDark: isDark,
                    onTap: () => _launchExternal('https://monkeytype.com/'),
                  ),
                ],
              ),
              if (_progress.wpmHistory.isNotEmpty) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _progress.wpmHistory.take(6).map((w) {
                      return Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _cyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          bidiSafe('${w.wpm} WPM • ${w.accuracy}% (${w.dateLabel})'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Search & Filter Bar
        GlassSearchField(
          controller: _searchCtrl,
          hintText: 'ابحث عن درس، شيت، أو مسألة (مثال: #010، STL، BFS)...',
          showClear: _searchQuery.isNotEmpty,
          onChanged: (v) => setState(() => _searchQuery = v),
          onClear: () {
            _searchCtrl.clear();
            setState(() => _searchQuery = '');
          },
        ),
        const SizedBox(height: 10),

        // 4. Phase Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _PhaseChip(
                label: 'الكل (${plan.units.length})',
                selected: _selectedPhase == 0,
                color: _emerald,
                isDark: isDark,
                onTap: () => setState(() => _selectedPhase = 0),
              ),
              const SizedBox(width: 8),
              ...plan.phases.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _PhaseChip(
                    label: 'م${p.id}: ${p.title}',
                    selected: _selectedPhase == p.id,
                    color: _emerald,
                    isDark: isDark,
                    onTap: () => setState(() => _selectedPhase = p.id),
                  ),
                ),
              ),
              _PhaseChip(
                label: _onlyIncomplete ? 'غير المكتمل ✓' : 'غير المكتمل فقط',
                selected: _onlyIncomplete,
                color: _amber,
                isDark: isDark,
                onTap: () =>
                    setState(() => _onlyIncomplete = !_onlyIncomplete),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 5. Plan Units List
        if (filteredUnits.isEmpty)
          CleanCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'لا توجد دروس مطابقة للفلتر الحالي.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontWeight: FontWeight.w700),
              ),
            ),
          )
        else
          ...filteredUnits.map((entry) {
            final unit = entry.unit;
            final shift = _progress.shiftForUnitIndex(
              entry.originalIndex,
              plan.units,
            );
            final dateText = _progress.formatShiftedDate(unit.baseDate, shift);
            final doneInUnit = unit.items
                .where((it) => _progress.completedTaskIds.contains(it.id))
                .length;
            final allDone = doneInUnit == unit.items.length &&
                unit.items.isNotEmpty;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CleanCard(
                borderColor: allDone
                    ? _emerald.withValues(alpha: 0.55)
                    : (shift > 0 ? _amber.withValues(alpha: 0.4) : null),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Unit Header
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (allDone ? _emerald : _cyan)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${unit.label} • $dateText${shift > 0 ? ' (+$shiftي)' : ''}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: allDone ? _emerald : _cyan,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '$doneInUnit/${unit.items.length} مكتمل',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: allDone ? _emerald : muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => _showPostponeSheet(unit),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _amber.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'أجّل',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: _amber,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      bidiSafe(unit.title),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      bidiSafe('${unit.pace}  •  كيبورد: ${unit.typingGoal}'),
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                    const SizedBox(height: 10),

                    // Individual Task Rows
                    ...unit.items.map((task) {
                      final checked =
                          _progress.completedTaskIds.contains(task.id);
                      final (actionLabel, actionColor) = switch (task.type) {
                        'yt' => ('شرح ▶', _emerald),
                        'solve' => ('حل وتطبيق ▶', _amber),
                        'cf' => ('حل المسألة ↗', _cyan),
                        _ => ('افتح ↗', const Color(0xFF2563EB)),
                      };

                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(
                                  alpha: checked ? 0.03 : 0.055,
                                )
                              : (checked
                                  ? const Color(0xFFF1F5F9)
                                  : Colors.white.withValues(alpha: 0.72)),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: task.type == 'solve'
                                ? _amber.withValues(alpha: 0.28)
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => _toggleTask(task.id),
                              child: Icon(
                                checked
                                    ? CupertinoIcons.checkmark_circle_fill
                                    : CupertinoIcons.circle,
                                color: checked ? _emerald : muted,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _openTask(task, unit),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bidiSafe(task.badge),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: actionColor,
                                      ),
                                    ),
                                    Text(
                                      bidiSafe(task.title),
                                      style: TextStyle(
                                        fontSize: 12.8,
                                        fontWeight: FontWeight.w600,
                                        color: checked ? muted : fg,
                                        decoration: checked
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _openTask(task, unit),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: actionColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  actionLabel,
                                  style: TextStyle(
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w800,
                                    color: actionColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _StatMiniTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool isDark;

  const _StatMiniTile({
    required this.label,
    required this.value,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.15 : 0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            bidiSafe(value),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF475569),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickLinkPill extends StatelessWidget {
  final String label;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _QuickLinkPill({
    required this.label,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.18 : 0.11),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Text(
          bidiSafe('$label ↗'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _PhaseChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _PhaseChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.85)),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? color
                : (isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : const Color(0xFFD2DCE8)),
          ),
        ),
        child: Text(
          bidiSafe(label),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected
                ? Colors.white
                : (isDark
                    ? const Color(0xFFE2E8F0)
                    : const Color(0xFF1E293B)),
          ),
        ),
      ),
    );
  }
}
