import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/mountain_report.dart';

class MountainReportService {
  MountainReportService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const mountainReportUrl = 'https://www.glencoemountain.co.uk/snow-report/';

  Future<MountainReport> fetchLatest() async {
    // Avoid hanging indefinitely on poor connectivity.
    //
    // NOTE (Flutter Web):
    // Browsers block cross-origin HTML fetch unless the response includes CORS
    // headers. The Cairngorm site does not, so we must use a proxy on web.
    // Public proxies can be flaky; controller has a debug fixture fallback.
    if (kIsWeb) {
      final proxyUrl = 'https://cors.eu.org/$mountainReportUrl';
      final resp = await _client.get(Uri.parse(proxyUrl)).timeout(const Duration(seconds: 10));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('Mountain report proxy HTTP ${resp.statusCode}');
      }
      return parseFromHtml(resp.body);
    } else {
      final resp = await _client.get(Uri.parse(mountainReportUrl)).timeout(const Duration(seconds: 10));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('Mountain report HTTP ${resp.statusCode}');
      }
      return parseFromHtml(resp.body);
    }
  }

  MountainReport parseFromHtml(String html) {
    final doc = html_parser.parse(html);

    final isGlencoe = doc.querySelector('table.snow-lift') != null ||
        doc.querySelector('table[class*="snow-lift"]') != null ||
        doc.querySelector('span')?.text.toLowerCase().contains('lift status') == true;

    final List<LiftStatus> lifts;
    final List<RunStatus> runs;

    if (isGlencoe) {
      lifts = _parseGlencoeLifts(doc);
      runs = _parseGlencoeRuns(doc);
    } else {
      lifts = _parseCairngormLifts(doc);
      runs = _parseCairngormRuns(doc);
    }

    return MountainReport(
      fetchedAtUtc: DateTime.now().toUtc(),
      runs: runs,
      lifts: lifts,
    );
  }

  List<LiftStatus> _parseCairngormLifts(dynamic doc) {
    List<LiftStatus> lifts = const [];
    final tables = doc.querySelectorAll('table.report-table');
    for (final table in tables) {
      final headerRow = table.querySelector('tr');
      final headers = headerRow
              ?.querySelectorAll('th')
              .map((e) => e.text.trim().toLowerCase())
              .where((t) => t.isNotEmpty)
              .toList() ??
          const [];

      if (headers.isEmpty) continue;
      if (headers.first != 'lift') continue;
      lifts = _parseCairngormLiftsTable(table);
    }
    return lifts;
  }

  List<RunStatus> _parseCairngormRuns(dynamic doc) {
    List<RunStatus> runs = const [];
    final tables = doc.querySelectorAll('table.report-table');
    for (final table in tables) {
      final headerRow = table.querySelector('tr');
      final headers = headerRow
              ?.querySelectorAll('th')
              .map((e) => e.text.trim().toLowerCase())
              .where((t) => t.isNotEmpty)
              .toList() ??
          const [];

      if (headers.isEmpty) continue;
      if (headers.first != 'run') continue;
      runs = _parseCairngormRunsTable(table);
    }
    return runs;
  }

  List<LiftStatus> _parseCairngormLiftsTable(dynamic table) {
    final rows = table.querySelectorAll('tr').skip(1);
    final out = <LiftStatus>[];
    for (final row in rows) {
      final tds = row.querySelectorAll('td');
      if (tds.length < 2) continue;

      final name = (tds[0].querySelector('b')?.text ?? tds[0].text).trim();
      final statusSpan = tds[1].querySelector('span');
      final statusText = (statusSpan?.text ?? tds[1].text).trim().toLowerCase();
      final statusClass = (statusSpan?.attributes['class'] ?? '').toLowerCase();

      if (name.isEmpty) continue;

      // Normalize to a 3-state lift status: open / expected / closed.
      final classTokens = statusClass.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
      final text = statusText;

      final LiftOperatingStatus status;
      if (classTokens.contains('open') || text.contains('open')) {
        status = LiftOperatingStatus.open;
      } else if (classTokens.contains('expected') || text.contains('expected')) {
        status = LiftOperatingStatus.expected;
      } else {
        status = LiftOperatingStatus.closed;
      }

      out.add(LiftStatus(name: name, status: status));
    }
    return out;
  }

  List<RunStatus> _parseCairngormRunsTable(dynamic table) {
    final rows = table.querySelectorAll('tr').skip(1);
    final out = <RunStatus>[];
    for (final row in rows) {
      final tds = row.querySelectorAll('td');
      if (tds.length < 2) continue;

      final name = (tds[0].querySelector('b')?.text ?? tds[0].text).trim();
      final statusSpan = tds[1].querySelector('span');
      final statusText = (statusSpan?.text ?? tds[1].text).trim().toLowerCase();
      final statusClass = (statusSpan?.attributes['class'] ?? '').toLowerCase();
      final isOpen = statusClass.contains('open') || statusText.contains('open');
      final status = isOpen ? RunOpenStatus.open : RunOpenStatus.closed;

      // Difficulty appears either in a separate column or via an icon class
      // like: <i class="... intermediate"></i>.
      var difficultyRaw = tds.length >= 3 ? tds[2].text : '';
      final iconClass = (tds[0].querySelector('i')?.attributes['class'] ?? '').toLowerCase();
      // IMPORTANT: class="icon-difficulty ..." contains "difficult" as a substring,
      // so we must match whole class tokens, not substring contains().
      final Set<String> iconTokens =
          iconClass.split(RegExp(r'\s+')).where((String t) => t.isNotEmpty).toSet();
      if (iconTokens.contains('easy')) difficultyRaw = 'easy';
      if (iconTokens.contains('intermediate')) difficultyRaw = 'intermediate';
      if (iconTokens.contains('difficult') || iconTokens.contains('very-difficult')) difficultyRaw = 'difficult';
      if (iconTokens.contains('expert')) difficultyRaw = 'expert';
      final difficulty = parseDifficulty(difficultyRaw);

      if (name.isEmpty) continue;
      out.add(RunStatus(name: name, status: status, difficulty: difficulty));
    }
    return out;
  }

  LiftOperatingStatus _liftStatusFromGlencoeImageSrc(String src) {
    final s = src.trim().toLowerCase();
    if (s.endsWith('/1.jpg') || s.endsWith('1.jpg')) return LiftOperatingStatus.open;
    if (s.endsWith('/2.jpg') || s.endsWith('2.jpg')) return LiftOperatingStatus.expected;
    return LiftOperatingStatus.closed;
  }

  RunOpenStatus _runStatusFromGlencoeImageSrc(String src) {
    final s = src.trim().toLowerCase();
    if (s.endsWith('/1.jpg') || s.endsWith('1.jpg')) return RunOpenStatus.open;
    if (s.endsWith('/2.jpg') || s.endsWith('2.jpg')) return RunOpenStatus.expected;
    return RunOpenStatus.closed;
  }

  RunDifficulty _difficultyFromGlencoeColorName(String raw) {
    final v = raw.trim().toLowerCase();
    return switch (v) {
      'green' => RunDifficulty.easy,
      'blue' => RunDifficulty.intermediate,
      'red' => RunDifficulty.difficult,
      'black' => RunDifficulty.expert,
      _ => RunDifficulty.unknown,
    };
  }

  List<LiftStatus> _parseGlencoeLifts(dynamic doc) {
    final table = doc.querySelector('table.snow-lift');
    if (table == null) return const [];

    final out = <LiftStatus>[];
    final rows = table.querySelectorAll('tbody tr');
    for (final row in rows) {
      final tds = row.querySelectorAll('td');
      if (tds.length < 2) continue;

      final name = tds[0].text.trim();
      if (name.isEmpty) continue;

      final imgSrc = (tds[1].querySelector('img')?.attributes['src'] ?? '').trim();
      final status = imgSrc.isEmpty ? LiftOperatingStatus.closed : _liftStatusFromGlencoeImageSrc(imgSrc);

      out.add(LiftStatus(name: name, status: status));
    }
    return out;
  }

  List<RunStatus> _parseGlencoeRuns(dynamic doc) {
    // Glencoe renders runs in 2 side-by-side <table>s; each row has:
    // - name in first <td>
    // - difficulty + status image in second <td>
    final tables = doc.querySelectorAll('div.col-xs-12.col-sm-6.col-md-6 > table');
    final out = <RunStatus>[];

    for (final table in tables) {
      for (final row in table.querySelectorAll('tr')) {
        final tds = row.querySelectorAll('td');
        if (tds.length < 2) continue;

        final name = tds[0].text.trim();
        if (name.isEmpty) continue;

        final diffText = (tds[1].querySelector('span')?.text ?? '').trim();
        final difficulty = _difficultyFromGlencoeColorName(diffText);

        final imgSrc = (tds[1].querySelector('img')?.attributes['src'] ?? '').trim();
        final status = imgSrc.isEmpty ? RunOpenStatus.closed : _runStatusFromGlencoeImageSrc(imgSrc);

        out.add(RunStatus(name: name, status: status, difficulty: difficulty));
      }
    }

    return out;
  }
}

