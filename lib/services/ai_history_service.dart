import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/track_models.dart';

class AiChatSession {
  final String id;
  final String trackId;
  final String trackName;
  final String title;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  const AiChatSession({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.title,
    required this.updatedAt,
    required this.messages,
  });

  AiChatSession copyWith({
    String? title,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
  }) =>
      AiChatSession(
        id: id,
        trackId: trackId,
        trackName: trackName,
        title: title ?? this.title,
        updatedAt: updatedAt ?? this.updatedAt,
        messages: messages ?? this.messages,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'trackId': trackId,
        'trackName': trackName,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages
            .map(
              (m) => {
                'id': m.id,
                'isUser': m.isUser,
                'text': m.text,
                'timestamp': m.timestamp.toIso8601String(),
              },
            )
            .toList(),
      };

  factory AiChatSession.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'] as List<dynamic>? ?? const [];
    final msgs = rawMsgs.whereType<Map<String, dynamic>>().map((m) {
      return ChatMessage(
        id: m['id'] as String? ?? '',
        isUser: m['isUser'] as bool? ?? false,
        text: m['text'] as String? ?? '',
        timestamp: DateTime.tryParse(m['timestamp'] as String? ?? '') ??
            DateTime.now(),
      );
    }).toList();

    return AiChatSession(
      id: json['id'] as String? ?? '',
      trackId: json['trackId'] as String? ?? '',
      trackName: json['trackName'] as String? ?? '',
      title: json['title'] as String? ?? 'محادثة جديدة',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      messages: msgs,
    );
  }
}

/// Persistent local chat history storage for the AI Mentor.
class AiHistoryService {
  AiHistoryService._();
  static final AiHistoryService instance = AiHistoryService._();

  static const _storageKey = 'masar_code_ai_chat_sessions_v1';

  Future<List<AiChatSession>> loadSessions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map<String, dynamic>>()
          .map(AiChatSession.fromJson)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSession(AiChatSession session) async {
    try {
      final list = await loadSessions();
      list.removeWhere((s) => s.id == session.id);
      list.insert(0, session);
      // Keep the most recent 30 conversations
      final trimmed = list.take(30).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(trimmed.map((s) => s.toJson()).toList()),
      );
    } catch (_) {
      // Ignore storage write error
    }
  }

  Future<void> deleteSession(String sessionId) async {
    try {
      final list = await loadSessions();
      list.removeWhere((s) => s.id == sessionId);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(list.map((s) => s.toJson()).toList()),
      );
    } catch (_) {
      // Ignore storage write error
    }
  }
}
