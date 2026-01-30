import 'package:flutter/material.dart';

import '../../models/mountain_report.dart';
import '../../models/run_overlays.dart';

class RunOverlayPainter extends CustomPainter {
  RunOverlayPainter({
    required this.overlaySet,
    required this.runStatuses,
  }) : _statusByName = {
          for (final r in runStatuses) normalizeRunName(r.name): r,
        };

  final RunOverlaySet overlaySet;
  final List<RunStatus> runStatuses;
  final Map<String, RunStatus> _statusByName;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 10
      ..isAntiAlias = true;

    // Ensure consistent scaling if the SizedBox differs from overlaySet size.
    final scaleX = size.width;
    final scaleY = size.height;

    for (final run in overlaySet.runs) {
      final status = _statusByName[normalizeRunName(run.name)];
      final isOpen = status?.isOpen ?? false;
      final color = isOpen ? _colorForDifficulty(run.difficulty).withValues(alpha: 0.85) : Colors.grey.withValues(alpha: 0.70);

      stroke.color = color;

      for (final polyline in run.paths) {
        if (polyline.length < 2) continue;
        final path = Path()..moveTo(polyline.first.x * scaleX, polyline.first.y * scaleY);
        for (final pt in polyline.skip(1)) {
          path.lineTo(pt.x * scaleX, pt.y * scaleY);
        }
        canvas.drawPath(path, stroke);
      }
    }
  }

  Color _colorForDifficulty(RunDifficulty d) {
    return switch (d) {
      RunDifficulty.easy => const Color(0xFF2E7D32),
      RunDifficulty.intermediate => const Color(0xFF1565C0),
      RunDifficulty.difficult => const Color(0xFFC62828),
      RunDifficulty.expert => const Color(0xFF111111),
      RunDifficulty.unknown => const Color(0xFF1565C0),
    };
  }

  @override
  bool shouldRepaint(covariant RunOverlayPainter oldDelegate) {
    return oldDelegate.overlaySet != overlaySet || oldDelegate.runStatuses != runStatuses;
  }
}

