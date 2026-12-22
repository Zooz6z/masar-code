import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ecpc_plan_models.dart';

class EcpcPlanService {
  EcpcPlanService._();
  static final EcpcPlanService instance = EcpcPlanService._();

  static const String _assetPath = 'assets/data/ecpc_2027_plan.json';
  static const String _prefsKey = 'masar_ecpc_2027_progress_v1';

  EcpcPlanData? _cachedPlan;

  Future<EcpcPlanData> loadPlan() async {
    if (_cachedPlan != null) return _cachedPlan!;
    final raw = await rootBundle.loadString(_assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _cachedPlan = EcpcPlanData.fromJson(decoded);
    return _cachedPlan!;
  }

  Future<EcpcUserProgress> loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      return const EcpcUserProgress();
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final completed = (decoded['completedTaskIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toSet();
      final postponements = (decoded['postponements'] as List<dynamic>? ?? const [])
          .map((e) => EcpcPostponeEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      final wpmHistory = (decoded['wpmHistory'] as List<dynamic>? ?? const [])
          .map((e) => EcpcWpmEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      return EcpcUserProgress(
        completedTaskIds: completed,
        postponements: postponements,
        wpmHistory: wpmHistory,
      );
    } catch (_) {
      return const EcpcUserProgress();
    }
  }

  Future<void> saveProgress(EcpcUserProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'completedTaskIds': progress.completedTaskIds.toList(),
      'postponements': progress.postponements.map((e) => e.toJson()).toList(),
      'wpmHistory': progress.wpmHistory.map((e) => e.toJson()).toList(),
    });
    await prefs.setString(_prefsKey, payload);
  }
}
