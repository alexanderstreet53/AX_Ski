import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/mountain_report.dart';
import '../services/mountain_report_service.dart';

class MountainReportController extends ChangeNotifier {
  MountainReportController({MountainReportService? service})
      : _service = service ?? MountainReportService();

  static const _cacheKey = 'mountain_report_cache_v1';
  static const testHalfOpenKey = 'map_test_half_open_v1';

  final MountainReportService _service;

  MountainReport? _rawReport;
  MountainReport? get report =>
      _rawReport == null ? null : _maybeApplyTestOverrides(_rawReport!);
  bool isLoading = false;
  String? error;
  bool testHalfOpenEnabled = kDebugMode;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    testHalfOpenEnabled = prefs.getBool(testHalfOpenKey) ?? kDebugMode;
    final cached = MountainReport.decode(prefs.getString(_cacheKey));
    if (cached != null) {
      _rawReport = cached;
      notifyListeners();
    }

    // Eager fallback: if no cache exists, load bundled fixture so first launch
    // still has routes/lifts even when network fetch is blocked on device.
    if (_rawReport == null) {
      try {
        final html = await rootBundle.loadString('assets/fixtures/mountain_report.html');
        final latest = _service.parseFromHtml(html);
        _rawReport = latest;
        if (kDebugMode) {
          error = 'Using fixture mountain report (startup)';
        }
        notifyListeners();
      } catch (_) {
        if (kDebugMode) {
          error = 'Failed to load fixture mountain report on startup.';
          notifyListeners();
        }
      }
    }

    // Fire-and-forget refresh on startup.
    refresh();
  }

  Future<void> refresh() async {
    if (isLoading) return;
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final latest = await _service.fetchLatest();
      _rawReport = latest;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, MountainReport.encode(latest));
    } catch (e) {
      // Fallback to bundled fixture if live fetch fails and no data is loaded.
      // This avoids empty routes/lifts on fresh installs (especially on iOS).
      if (_rawReport == null) {
        try {
          final html = await rootBundle.loadString('assets/fixtures/mountain_report.html');
          _rawReport = _service.parseFromHtml(html);
          if (kDebugMode) {
            error = 'Using fixture mountain report (reason: $e)';
          }
        } catch (_) {
          error = e.toString();
        }
      } else if (kDebugMode) {
        try {
          final html = await rootBundle.loadString('assets/fixtures/mountain_report.html');
          final latest = _service.parseFromHtml(html);
          _rawReport = latest;
          error = 'Using fixture mountain report (reason: $e)';
        } catch (_) {
          error = e.toString();
        }
      } else {
        error = e.toString();
      }
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setTestHalfOpenEnabled(bool enabled) async {
    testHalfOpenEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(testHalfOpenKey, enabled);
    // The getter applies/removes overrides; just notify listeners.
    notifyListeners();
  }

  MountainReport _maybeApplyTestOverrides(MountainReport r) {
    if (!kDebugMode || !testHalfOpenEnabled) return r;
    return _applyFixtureTestOverrides(r);
  }

  MountainReport _applyFixtureTestOverrides(MountainReport report) {
    // For visual testing when the fixture has everything closed:
    // mark ~half of runs and lifts as open (deterministically).
    final runs = <RunStatus>[
      for (var i = 0; i < report.runs.length; i++)
        RunStatus(
          name: report.runs[i].name,
          status: i.isEven ? RunOpenStatus.open : RunOpenStatus.closed,
          difficulty: report.runs[i].difficulty,
        ),
    ];

    final lifts = <LiftStatus>[
      for (var i = 0; i < report.lifts.length; i++)
        LiftStatus(
          name: report.lifts[i].name,
          status: i.isEven ? LiftOperatingStatus.open : LiftOperatingStatus.closed,
        ),
    ];

    return MountainReport(
      fetchedAtUtc: report.fetchedAtUtc,
      runs: runs,
      lifts: lifts,
    );
  }
}

