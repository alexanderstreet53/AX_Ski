import 'dart:convert';

enum RunDifficulty { easy, intermediate, difficult, expert, unknown }

enum RunOpenStatus { open, expected, closed }

enum LiftOperatingStatus { open, expected, closed }

RunDifficulty parseDifficulty(String raw) {
  final v = raw.trim().toLowerCase();
  if (v == 'easy') return RunDifficulty.easy;
  if (v == 'intermediate') return RunDifficulty.intermediate;
  if (v == 'difficult') return RunDifficulty.difficult;
  if (v == 'expert' || v == 'very difficult') return RunDifficulty.expert;
  return RunDifficulty.unknown;
}

class RunStatus {
  const RunStatus({required this.name, required this.status, required this.difficulty});
  final String name;
  final RunOpenStatus status;
  final RunDifficulty difficulty;

  bool get isOpen => status == RunOpenStatus.open;
  bool get isExpected => status == RunOpenStatus.expected;

  Map<String, Object?> toJson() => {
        'name': name,
        'status': status.name,
        'difficulty': difficulty.name,
        // Keep for backward compatibility with older cached payloads.
        'isOpen': isOpen,
      };

  static RunStatus fromJson(Map<String, Object?> json) {
    final name = (json['name'] as String?) ?? '';

    final rawStatus = (json['status'] as String?)?.toLowerCase().trim();
    RunOpenStatus? status;
    if (rawStatus == 'open') status = RunOpenStatus.open;
    if (rawStatus == 'expected') status = RunOpenStatus.expected;
    if (rawStatus == 'closed') status = RunOpenStatus.closed;

    // Backward compat (older payloads only had isOpen).
    status ??= ((json['isOpen'] as bool?) ?? false) ? RunOpenStatus.open : RunOpenStatus.closed;

    final difficulty = RunDifficulty.values.firstWhere(
      (d) => d.name == (json['difficulty'] as String?),
      orElse: () => RunDifficulty.unknown,
    );

    return RunStatus(name: name, status: status, difficulty: difficulty);
  }
}

class LiftStatus {
  const LiftStatus({required this.name, required this.status});
  final String name;
  final LiftOperatingStatus status;

  bool get isOpen => status == LiftOperatingStatus.open;
  bool get isExpected => status == LiftOperatingStatus.expected;

  Map<String, Object?> toJson() => {
        'name': name,
        'status': status.name,
        // Keep for backward compatibility with older cached payloads.
        'isOpen': isOpen,
      };

  static LiftStatus fromJson(Map<String, Object?> json) {
    final name = (json['name'] as String?) ?? '';
    final rawStatus = (json['status'] as String?)?.toLowerCase().trim();
    if (rawStatus == 'open') return LiftStatus(name: name, status: LiftOperatingStatus.open);
    if (rawStatus == 'expected') return LiftStatus(name: name, status: LiftOperatingStatus.expected);
    if (rawStatus == 'closed') return LiftStatus(name: name, status: LiftOperatingStatus.closed);

    // Backward compat
    final isOpen = (json['isOpen'] as bool?) ?? false;
    return LiftStatus(
      name: name,
      status: isOpen ? LiftOperatingStatus.open : LiftOperatingStatus.closed,
    );
  }
}

class MountainReport {
  const MountainReport({
    required this.fetchedAtUtc,
    required this.runs,
    required this.lifts,
  });

  final DateTime fetchedAtUtc;
  final List<RunStatus> runs;
  final List<LiftStatus> lifts;

  int get openRunsCount => runs.where((r) => r.isOpen).length;
  int get openLiftsCount => lifts.where((l) => l.status == LiftOperatingStatus.open).length;
  int get expectedLiftsCount => lifts.where((l) => l.status == LiftOperatingStatus.expected).length;

  Map<String, Object?> toJson() => {
        'fetchedAtUtc': fetchedAtUtc.toIso8601String(),
        'runs': runs.map((r) => r.toJson()).toList(),
        'lifts': lifts.map((l) => l.toJson()).toList(),
      };

  static MountainReport fromJson(Map<String, Object?> json) => MountainReport(
        fetchedAtUtc: DateTime.tryParse((json['fetchedAtUtc'] as String?) ?? '')?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        runs: ((json['runs'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => RunStatus.fromJson(Map<String, Object?>.from(e)))
            .toList(),
        lifts: ((json['lifts'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => LiftStatus.fromJson(Map<String, Object?>.from(e)))
            .toList(),
      );

  static String encode(MountainReport report) => jsonEncode(report.toJson());

  static MountainReport? decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      return fromJson(Map<String, Object?>.from(map));
    } catch (_) {
      return null;
    }
  }
}

