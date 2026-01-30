import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:glencoe_ski/models/mountain_report.dart';
import 'package:glencoe_ski/services/mountain_report_service.dart';

void main() {
  test('Parses runs and lifts from sample HTML', () async {
    final html = await File('assets/fixtures/mountain_report.html').readAsString();
    final service = MountainReportService();

    final report = service.parseFromHtml(html);

    expect(report.runs, isNotEmpty);
    expect(report.lifts, isNotEmpty);

    // Spot-check known Glencoe entries and the 0/1/2 image mapping:
    final accessChair = report.lifts.where((l) => l.name == 'Access Chairlift').single;
    expect(accessChair.status, LiftOperatingStatus.expected);

    final sledging = report.runs.where((r) => r.name == 'Sledging Area').single;
    expect(sledging.status, RunOpenStatus.expected);

    final canyon = report.runs.where((r) => r.name == 'Canyon').single;
    expect(canyon.difficulty, RunDifficulty.expert);
  });
}

