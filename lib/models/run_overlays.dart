import 'dart:convert';

import 'mountain_report.dart';

class RunOverlaySet {
  const RunOverlaySet({required this.imageWidth, required this.imageHeight, required this.runs});

  final double imageWidth;
  final double imageHeight;
  final List<RunOverlay> runs;

  static RunOverlaySet fromJson(Map<String, Object?> json) {
    final img = (json['imageSize'] as Map?) ?? const {};
    final w = (img['w'] as num?)?.toDouble() ?? 1;
    final h = (img['h'] as num?)?.toDouble() ?? 1;
    final runs = ((json['runs'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => RunOverlay.fromJson(Map<String, Object?>.from(e)))
        .toList();
    return RunOverlaySet(imageWidth: w, imageHeight: h, runs: runs);
  }

  static RunOverlaySet fromRaw(String raw) {
    final decoded = jsonDecode(raw);
    return fromJson(Map<String, Object?>.from(decoded as Map));
  }
}

class RunOverlay {
  const RunOverlay({
    required this.name,
    required this.difficulty,
    required this.paths,
  });

  final String name;
  final RunDifficulty difficulty;

  /// Normalized points (0..1), grouped into multiple polylines.
  final List<List<RunPoint>> paths;

  static RunOverlay fromJson(Map<String, Object?> json) {
    final name = (json['name'] as String?) ?? '';
    final difficulty = parseDifficulty((json['difficulty'] as String?) ?? '');

    final paths = <List<RunPoint>>[];
    final rawPaths = (json['paths'] as List?) ?? const [];
    for (final p in rawPaths) {
      if (p is! List) continue;
      final points = <RunPoint>[];
      for (final pt in p) {
        if (pt is! List || pt.length < 2) continue;
        final x = (pt[0] as num?)?.toDouble();
        final y = (pt[1] as num?)?.toDouble();
        if (x == null || y == null) continue;
        points.add(RunPoint(x: x, y: y));
      }
      if (points.isNotEmpty) paths.add(points);
    }

    return RunOverlay(name: name, difficulty: difficulty, paths: paths);
  }
}

class RunPoint {
  const RunPoint({required this.x, required this.y});
  final double x;
  final double y;
}

String normalizeRunName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

