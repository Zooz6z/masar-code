import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:masar_code/models/track_models.dart';

void main() {
  test('tracks.json contains all 18 competitive, language, web & AI tracks', () {
    final file = File('assets/data/tracks.json');
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final tracks = (decoded['tracks'] as List<dynamic>)
        .map((e) => LearningTrack.fromJson(e as Map<String, dynamic>))
        .toList();

    expect(tracks.length, 18);
    expect(tracks.any((t) => t.id == 'ecpc_2027'), isTrue);
    expect(tracks.any((t) => t.id == 'acpc_track'), isTrue);
    expect(tracks.any((t) => t.id == 'icpc_world'), isTrue);
    expect(tracks.any((t) => t.id == 'codeforces_ladder'), isTrue);
    expect(tracks.any((t) => t.id == 'leetcode_faang'), isTrue);
    expect(tracks.any((t) => t.id == 'eoi_ioi'), isTrue);
    expect(tracks.any((t) => t.id == 'flutter_dart'), isTrue);
    expect(tracks.any((t) => t.id == 'sql_databases'), isTrue);
    expect(tracks.any((t) => t.id == 'ai_ml_track'), isTrue);

    final cpp = tracks.firstWhere((t) => t.id == 'cpp_lang');
    expect(cpp.roadmapSlug, 'cpp');
  });
}
