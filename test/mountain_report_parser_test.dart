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

    // Spot-check known Ax entries and image mapping:
    final telecabine = report.lifts.where((l) => l.name == 'Telecabine Ax-Bonascre').single;
    expect(telecabine.status, LiftOperatingStatus.open);

    final telesiege = report.lifts.where((l) => l.name == 'Telesiege du Lievre Blanc').single;
    expect(telesiege.status, LiftOperatingStatus.expected);

    final bonascre = report.runs.where((r) => r.name == 'Bonascre').single;
    expect(bonascre.status, RunOpenStatus.open);

    final tute = report.runs.where((r) => r.name == 'Tute').single;
    expect(tute.status, RunOpenStatus.expected);
  });
}

