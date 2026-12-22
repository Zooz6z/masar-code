class EcpcPlanData {
  final String version;
  final String targetDate;
  final int targetWpm;
  final List<EcpcPhase> phases;
  final List<EcpcPlanUnit> units;

  const EcpcPlanData({
    required this.version,
    required this.targetDate,
    required this.targetWpm,
    required this.phases,
    required this.units,
  });

  factory EcpcPlanData.fromJson(Map<String, dynamic> json) {
    return EcpcPlanData(
      version: (json['version'] ?? '1.0').toString(),
      targetDate: (json['targetDate'] ?? '2027-07-01').toString(),
      targetWpm: (json['targetWpm'] as num?)?.toInt() ?? 65,
      phases: (json['phases'] as List<dynamic>? ?? const [])
          .map((e) => EcpcPhase.fromJson(e as Map<String, dynamic>))
          .toList(),
      units: (json['units'] as List<dynamic>? ?? const [])
          .map((e) => EcpcPlanUnit.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  int get totalItems => units.fold(0, (sum, u) => sum + u.items.length);
}

class EcpcPhase {
  final int id;
  final String title;
  final String subtitle;

  const EcpcPhase({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  factory EcpcPhase.fromJson(Map<String, dynamic> json) {
    return EcpcPhase(
      id: (json['id'] as num?)?.toInt() ?? 1,
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
    );
  }
}

class EcpcPlanUnit {
  final String id;
  final int phase;
  final String label;
  final String baseDate;
  final String pace;
  final String title;
  final String typingGoal;
  final List<EcpcPlanTask> items;

  const EcpcPlanUnit({
    required this.id,
    required this.phase,
    required this.label,
    required this.baseDate,
    required this.pace,
    required this.title,
    required this.typingGoal,
    required this.items,
  });

  factory EcpcPlanUnit.fromJson(Map<String, dynamic> json) {
    return EcpcPlanUnit(
      id: (json['id'] ?? '').toString(),
      phase: (json['phase'] as num?)?.toInt() ?? 1,
      label: (json['label'] ?? '').toString(),
      baseDate: (json['baseDate'] ?? '2026-12-23').toString(),
      pace: (json['pace'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      typingGoal: (json['typingGoal'] ?? '').toString(),
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => EcpcPlanTask.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class EcpcPlanTask {
  final String id;
  final String badge;
  final String type; // yt | solve | cf | guide
  final String title;
  final String url;

  const EcpcPlanTask({
    required this.id,
    required this.badge,
    required this.type,
    required this.title,
    required this.url,
  });

  factory EcpcPlanTask.fromJson(Map<String, dynamic> json) {
    return EcpcPlanTask(
      id: (json['id'] ?? '').toString(),
      badge: (json['badge'] ?? '').toString(),
      type: (json['type'] ?? 'yt').toString(),
      title: (json['title'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
    );
  }

  /// Extracts YouTube 11-char video ID if [url] is a direct watch/youtu.be link.
  String? get youtubeVideoId {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
      final id = uri.pathSegments.first;
      return id.length == 11 ? id : null;
    }
    if (host.contains('youtube.com')) {
      final v = uri.queryParameters['v'];
      if (v != null && v.length == 11) return v;
    }
    return null;
  }

  bool get isPlayableInApp => youtubeVideoId != null;
}

class EcpcPostponeEntry {
  final String id;
  final String unitId;
  final String unitLabel;
  final int days;
  final String reason;
  final String createdAtIso;

  const EcpcPostponeEntry({
    required this.id,
    required this.unitId,
    required this.unitLabel,
    required this.days,
    required this.reason,
    required this.createdAtIso,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'unitId': unitId,
        'unitLabel': unitLabel,
        'days': days,
        'reason': reason,
        'createdAtIso': createdAtIso,
      };

  factory EcpcPostponeEntry.fromJson(Map<String, dynamic> json) {
    return EcpcPostponeEntry(
      id: (json['id'] ?? '').toString(),
      unitId: (json['unitId'] ?? '').toString(),
      unitLabel: (json['unitLabel'] ?? '').toString(),
      days: (json['days'] as num?)?.toInt() ?? 1,
      reason: (json['reason'] ?? '').toString(),
      createdAtIso: (json['createdAtIso'] ?? '').toString(),
    );
  }
}

class EcpcWpmEntry {
  final String id;
  final int wpm;
  final int accuracy;
  final String dateLabel;

  const EcpcWpmEntry({
    required this.id,
    required this.wpm,
    required this.accuracy,
    required this.dateLabel,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'wpm': wpm,
        'accuracy': accuracy,
        'dateLabel': dateLabel,
      };

  factory EcpcWpmEntry.fromJson(Map<String, dynamic> json) {
    return EcpcWpmEntry(
      id: (json['id'] ?? '').toString(),
      wpm: (json['wpm'] as num?)?.toInt() ?? 0,
      accuracy: (json['accuracy'] as num?)?.toInt() ?? 95,
      dateLabel: (json['dateLabel'] ?? '').toString(),
    );
  }
}

class EcpcUserProgress {
  final Set<String> completedTaskIds;
  final List<EcpcPostponeEntry> postponements;
  final List<EcpcWpmEntry> wpmHistory;

  const EcpcUserProgress({
    this.completedTaskIds = const {},
    this.postponements = const [],
    this.wpmHistory = const [],
  });

  int get latestWpm => wpmHistory.isEmpty ? 0 : wpmHistory.first.wpm;

  int get totalPostponedDays =>
      postponements.fold(0, (sum, p) => sum + p.days);

  /// Computes cumulative day shift for a unit at [unitIndex] in [units].
  int shiftForUnitIndex(int unitIndex, List<EcpcPlanUnit> units) {
    int shift = 0;
    for (final p in postponements) {
      final idx = units.indexWhere((u) => u.id == p.unitId);
      if (idx != -1 && unitIndex >= idx) {
        shift += p.days;
      }
    }
    return shift;
  }

  /// Formats a unit's shifted date in concise Arabic (e.g. `23 ديسمبر`).
  String formatShiftedDate(String baseDateIso, int shiftDays) {
    final parsed = DateTime.tryParse(baseDateIso);
    if (parsed == null) return baseDateIso;
    final shifted = parsed.add(Duration(days: shiftDays));
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${shifted.day} ${months[shifted.month - 1]}';
  }
}
