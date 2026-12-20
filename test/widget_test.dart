import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:masar_code/models/track_models.dart';

void main() {
  test('tracks.json contains all 12 competitive and language tracks', () {
    final file = File('assets/data/tracks.json');
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final tracks = (decoded['tracks'] as List<dynamic>)
        .map((e) => LearningTrack.fromJson(e as Map<String, dynamic>))
        .toList();

    expect(tracks.length, 12);
    expect(tracks.any((t) => t.id == 'ecpc_2027'), isTrue);
    expect(tracks.any((t) => t.id == 'acpc_track'), isTrue);
    expect(tracks.any((t) => t.id == 'icpc_world'), isTrue);
    expect(tracks.any((t) => t.id == 'cpp_lang'), isTrue);
    expect(tracks.any((t) => t.id == 'react_lang'), isTrue);
  });
}
