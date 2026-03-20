import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/mountain_report.dart';

class MountainReportService {
  MountainReportService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const mountainReportUrl = 'https://www.ax.ski/fr/ouverture-pistes';
  static const _mountainReportUrlEn = 'https://www.ax.ski/en/ouverture-pistes';
  static const _requestHeaders = <String, String>{
    // Prefer browser-like headers because some providers gate plain HTTP clients.
    'User-Agent':
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'fr-FR,fr;q=0.9,en-US;q=0.8,en;q=0.7',
    'Cache-Control': 'no-cache',
  };

  Future<MountainReport> fetchLatest() async {
    // Avoid hanging indefinitely on poor connectivity.
    //
    // NOTE (Flutter Web):
    // Browsers block cross-origin HTML fetch unless the response includes CORS
    // headers. The Ax Ski site does not, so we must use a proxy on web.
    // Public proxies can be flaky; controller has a debug fixture fallback.
    // Proxy-first for consistency with web and better compatibility with
    // bot-protected origin pages on mobile app requests.
    final urls = <String>[
      'https://cors.eu.org/$mountainReportUrl',
      'https://cors.eu.org/$_mountainReportUrlEn',
      mountainReportUrl,
      _mountainReportUrlEn,
    ];

    Exception? lastError;
    for (final url in urls) {
      try {
        final resp = await _client
            .get(Uri.parse(url), headers: _requestHeaders)
            .timeout(const Duration(seconds: 12));
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          lastError = Exception('Mountain report HTTP ${resp.statusCode} ($url)');
          continue;
        }
        final report = parseFromHtml(resp.body);
        if (report.runs.isNotEmpty || report.lifts.isNotEmpty) return report;
        lastError = Exception('Mountain report parsed empty ($url)');
      } catch (e) {
        lastError = Exception('Mountain report fetch failed ($url): $e');
      }
    }

    throw lastError ?? Exception('Mountain report unavailable');
  }

  MountainReport parseFromHtml(String html) {
    final doc = html_parser.parse(html);

    final (runs, lifts) = _parseAxStatus(doc);

    return MountainReport(
      fetchedAtUtc: DateTime.now().toUtc(),
      runs: runs,
      lifts: lifts,
    );
  }

  (List<RunStatus>, List<LiftStatus>) _parseAxStatus(dynamic doc) {
    final entriesByKey = <String, _AxEntry>{};

    final candidates = [
      ...doc.querySelectorAll('tr'),
      ...doc.querySelectorAll('li'),
    ];

    for (final row in candidates) {
      final status = _statusFromElement(row);
      if (status == null) continue;

      final name = _rowName(row);
      if (name.isEmpty) continue;
      if (_isLegendLabel(name)) continue;

      final section = _sectionTypeForRow(row);
      final isLift = section == _AxSectionType.lift || (section == null && _looksLikeLiftName(name));

      final key = '${isLift ? 'lift' : 'run'}:${_normalize(name)}';
      final existing = entriesByKey[key];
      if (existing == null || _preferAxStatus(status, existing.status)) {
        entriesByKey[key] = _AxEntry(name: name, status: status, isLift: isLift);
      }
    }

    final runs = <RunStatus>[];
    final lifts = <LiftStatus>[];

    for (final e in entriesByKey.values) {
      if (e.isLift) {
        lifts.add(LiftStatus(name: e.name, status: _liftStatusFor(e.status)));
      } else {
        runs.add(
          RunStatus(
            name: e.name,
            status: _runStatusFor(e.status),
            difficulty: RunDifficulty.unknown,
          ),
        );
      }
    }

    return (runs, lifts);
  }

  bool _preferAxStatus(_AxStatus next, _AxStatus prev) {
    int rank(_AxStatus s) => switch (s) {
          _AxStatus.open => 2,
          _AxStatus.expected => 1,
          _AxStatus.closed => 0,
        };
    return rank(next) > rank(prev);
  }

  RunOpenStatus _runStatusFor(_AxStatus status) {
    return switch (status) {
      _AxStatus.open => RunOpenStatus.open,
      _AxStatus.expected => RunOpenStatus.expected,
      _AxStatus.closed => RunOpenStatus.closed,
    };
  }

  LiftOperatingStatus _liftStatusFor(_AxStatus status) {
    return switch (status) {
      _AxStatus.open => LiftOperatingStatus.open,
      _AxStatus.expected => LiftOperatingStatus.expected,
      _AxStatus.closed => LiftOperatingStatus.closed,
    };
  }

  _AxStatus? _statusFromElement(dynamic element) {
    for (final img in element.querySelectorAll('img')) {
      final src = (img.attributes['src'] ?? '').trim();
      final alt = (img.attributes['alt'] ?? '').trim();
      final cls = (img.attributes['class'] ?? '').trim();
      final status = _statusFromToken('$src $alt $cls');
      if (status != null) return status;
    }

    final dataStatus = element.attributes['data-status'] ??
        element.attributes['data-state'] ??
        element.attributes['data-opening'];
    if (dataStatus != null) {
      final status = _statusFromToken(dataStatus);
      if (status != null) return status;
    }

    final text = element.text;
    return _statusFromToken(text);
  }

  _AxStatus? _statusFromToken(String raw) {
    final v = raw.trim().toLowerCase();
    if (v.isEmpty) return null;

    if (v.contains('risk-of-closure') || v.contains('risque')) return _AxStatus.expected;
    if (v.contains('should-open') || v.contains('prevision') || v.contains('pr\u00e9vision')) {
      return _AxStatus.expected;
    }
    if (v.contains('arret-momentane') || v.contains('arr\u00eat') || v.contains('arret')) {
      return _AxStatus.expected;
    }
    if (v.contains('closed') || v.contains('ferme') || v.contains('ferm\u00e9')) return _AxStatus.closed;
    if (v.contains('open') || v.contains('ouvert')) return _AxStatus.open;

    return null;
  }

  String _rowName(dynamic row) {
      final tds = row.querySelectorAll('td');
    if (tds.isNotEmpty) {
      final raw = (tds.first.querySelector('b')?.text ?? tds.first.text);
      final cleaned = _cleanLabel(raw);
      if (cleaned.isNotEmpty) return cleaned;
    }

    final th = row.querySelector('th');
    if (th != null) {
      final cleaned = _cleanLabel(th.text);
      if (cleaned.isNotEmpty) return cleaned;
    }

    return _stripStatusLabels(row.text);
  }

  _AxSectionType? _sectionTypeForRow(dynamic row) {
    dynamic? table;
    dynamic? cursor = row.parent;
    while (cursor != null) {
      if (cursor.localName == 'table') {
        table = cursor;
        break;
      }
      cursor = cursor.parent;
    }

    String headerText = '';
    if (table != null) {
      final headers = table.querySelectorAll('th').map((e) => e.text).join(' ');
      headerText = _cleanLabel(headers).toLowerCase();
    }

    final classBlob = [
      row.attributes['class'] ?? '',
      if (table != null) table.attributes['class'] ?? '',
    ].join(' ');
    final classText = classBlob.toLowerCase();

    if (headerText.contains('remont') || headerText.contains('lift') || classText.contains('remont')) {
      return _AxSectionType.lift;
    }
    if (headerText.contains('piste') || headerText.contains('run') || classText.contains('piste')) {
      return _AxSectionType.run;
    }

    return null;
  }

  bool _looksLikeLiftName(String name) {
    final n = name.toLowerCase();
    final hasTcToken = RegExp(r'(^|[^a-z0-9])tc([^a-z0-9]|$)').hasMatch(n);
    return n.contains('t\u00e9l\u00e9si\u00e8ge') ||
        n.contains('telesiege') ||
        n.contains('t\u00e9l\u00e9corde') ||
        n.contains('telecorde') ||
        hasTcToken ||
        n.contains('tele ski') ||
        n.contains('t\u00e9l\u00e9ski') ||
        n.contains('teleski') ||
        n.contains('t\u00e9l\u00e9cabine') ||
        n.contains('telecabine') ||
        n.contains('t\u00e9l\u00e9ph\u00e9rique') ||
        n.contains('telepherique') ||
        n.contains('funiculaire') ||
        n.contains('funicular') ||
        n.contains('chair') ||
        n.contains('lift') ||
        n.contains('gondola') ||
        n.contains('drag') ||
        n.contains('remont');
  }

  bool _isLegendLabel(String name) {
    final v = _cleanLabel(name).toLowerCase();
    return v == 'ouvert' ||
        v == 'ferm\u00e9' ||
        v == 'ferme' ||
        v == 'risque de fermeture' ||
        v == "pr\u00e9vision d'ouverture" ||
        v == "prevision d'ouverture" ||
        v == 'arr\u00eat momentan\u00e9' ||
        v == 'arret momentane' ||
        v == 'l\u00e9gende' ||
        v == 'legende';
  }

  String _cleanLabel(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  String _normalize(String raw) => raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  String _stripStatusLabels(String raw) {
    var v = raw;
    const labels = [
      'ouvert',
      'ferme',
      'ferm\u00e9',
      'risque de fermeture',
      "prevision d'ouverture",
      "pr\u00e9vision d'ouverture",
      'arret momentane',
      'arr\u00eat momentan\u00e9',
    ];
    for (final label in labels) {
      v = v.replaceAll(RegExp('\\b${RegExp.escape(label)}\\b', caseSensitive: false), '');
    }
    return _cleanLabel(v);
  }
}

enum _AxStatus { open, expected, closed }

enum _AxSectionType { run, lift }

class _AxEntry {
  const _AxEntry({required this.name, required this.status, required this.isLift});
  final String name;
  final _AxStatus status;
  final bool isLift;
}

