import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../../models/mountain_report.dart';
import '../../models/svg_overlay.dart';

class SvgOverlayPainter extends CustomPainter {
  SvgOverlayPainter({
    required this.overlaySet,
    required this.runStatuses,
    required this.liftStatuses,
    required this.testHalfOpenEnabled,
    required this.highlightedNormalizedName,
  })  : _runByName = {
          for (final r in runStatuses) normalizeOverlayName(r.name): r,
        },
        _liftByName = {
          for (final l in liftStatuses) normalizeOverlayName(l.name): l,
        };

  final SvgOverlaySet overlaySet;
  final List<RunStatus> runStatuses;
  final List<LiftStatus> liftStatuses;
  final bool testHalfOpenEnabled;
  final String? highlightedNormalizedName;

  final Map<String, RunStatus> _runByName;
  final Map<String, LiftStatus> _liftByName;

  @override
  void paint(Canvas canvas, Size size) {
    final runPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 10
      ..isAntiAlias = true;

    final liftPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 8
      ..isAntiAlias = true;

    final vb = overlaySet.viewBox;
    final scaleX = size.width / vb.width;
    final scaleY = size.height / vb.height;
    final matrix = Matrix4.identity()
      ..translateByVector3(vm.Vector3(-vb.left, -vb.top, 0))
      ..scaleByVector3(vm.Vector3(scaleX, scaleY, 1));

    final bg = overlaySet.backgroundImage;
    final bgRect = overlaySet.backgroundRect;
    if (bg != null && bgRect != null) {
      final dst = Rect.fromLTWH(
        (bgRect.left - vb.left) * scaleX,
        (bgRect.top - vb.top) * scaleY,
        bgRect.width * scaleX,
        bgRect.height * scaleY,
      );
      final src = Rect.fromLTWH(0, 0, bg.width.toDouble(), bg.height.toDouble());
      canvas.drawImageRect(
        bg,
        src,
        dst,
        Paint()
          ..isAntiAlias = true
          ..filterQuality = ui.FilterQuality.high,
      );
    }

    final highlight = (highlightedNormalizedName ?? '').trim();
    final hasHighlight = highlight.isNotEmpty;

    // If a highlight is set, draw everything else in "closed" styling first,
    // then draw the selected item normally on top.
    if (hasHighlight) {
      for (final shape in overlaySet.shapes) {
        if (shape.isAnonymous) continue;
        if (shape.normalizedName == highlight) continue;
        final transformed = shape.path.transform(matrix.storage);
        final isLift = _looksLikeLiftName(shape.name);
        if (isLift) {
          liftPaint.color = Colors.grey;
          _drawDashedPath(canvas, transformed, liftPaint, dash: 2, gap: 10);
        } else {
          runPaint.color = Colors.grey;
          canvas.drawPath(transformed, runPaint);
        }
      }
    }

    // Debug/test mode: ignore report statuses and deterministically mark ~half open.
    // This makes it obvious whether runs/lifts are styled correctly.
    if (testHalfOpenEnabled) {
      final midX = vb.left + (vb.width / 2);
      for (var idx = 0; idx < overlaySet.shapes.length; idx++) {
        final shape = overlaySet.shapes[idx];
        if (shape.isAnonymous) continue;
        if (hasHighlight && shape.normalizedName != highlight) continue;
        final transformed = shape.path.transform(matrix.storage);
        final isLift = _looksLikeLiftName(shape.name);
        // Test rule: right-hand side = open, left-hand side = closed.
        final bounds = shape.path.getBounds();
        final isOpen = bounds.center.dx >= midX;

        if (isLift) {
          if (isOpen) {
            liftPaint.color = const Color(0xFFFF7A00).withValues(alpha: 0.90);
            canvas.drawPath(transformed, liftPaint);
          } else {
            // If the user is highlighting a *closed* lift, show it in lift colour
            // but dotted, per request. Otherwise keep the normal closed styling.
            if (hasHighlight) {
              final a = _likePaint(liftPaint, const Color(0xFFFF7A00));
              final b = _likePaint(liftPaint, Colors.grey);
              _drawAlternatingDashedPath(canvas, transformed, a, b, dash: 2, gap: 16);
            } else {
              liftPaint.color = Colors.grey;
              _drawDashedPath(canvas, transformed, liftPaint, dash: 2, gap: 10);
            }
          }
        } else {
          if (isOpen) {
            final hint = shape.difficultyHint ?? RunDifficulty.unknown;
            final color = hint == RunDifficulty.unknown
                ? Colors.grey
                : _colorForDifficulty(hint).withValues(alpha: 0.85);
            runPaint.color = color;
            canvas.drawPath(transformed, runPaint);
          } else if (hasHighlight) {
            // Closed run highlight:
            // Draw the run in its difficulty colour, then draw a grey dotted
            // overlay on top (so the "top dotted line" is fully grey).
            final hint = shape.difficultyHint ?? RunDifficulty.unknown;
            runPaint.color = hint == RunDifficulty.unknown ? Colors.grey : _colorForDifficulty(hint);
            canvas.drawPath(transformed, runPaint);

            final overlay = _likePaint(runPaint, Colors.grey);
            _drawDashedPath(canvas, transformed, overlay, dash: 2, gap: 16);
          } else {
            runPaint.color = Colors.grey;
            canvas.drawPath(transformed, runPaint);
          }
        }
      }
      _drawAnonymousGrey(canvas, matrix);
      return;
    }

    for (var idx = 0; idx < overlaySet.shapes.length; idx++) {
      final shape = overlaySet.shapes[idx];
      if (shape.isAnonymous) continue;
      if (hasHighlight && shape.normalizedName != highlight) continue;
      final run = _runByName[shape.normalizedName];
      final lift = _liftByName[shape.normalizedName];

      final transformed = shape.path.transform(matrix.storage);

      if (run != null) {
        if (run.status == RunOpenStatus.open) {
          runPaint.color = _colorForDifficulty(run.difficulty).withValues(alpha: 0.85);
          canvas.drawPath(transformed, runPaint);
        } else if (run.status == RunOpenStatus.expected) {
          // Expected run: dashed difficulty colour (Glencoe uses status image 2 = opening).
          runPaint.color = _colorForDifficulty(run.difficulty).withValues(alpha: 0.90);
          _drawDashedPath(canvas, transformed, runPaint, dash: 2, gap: 10);
        } else if (hasHighlight) {
          // Closed run highlight:
          // Draw the run in its difficulty colour, then draw a grey dotted
          // overlay on top (so the "top dotted line" is fully grey).
          runPaint.color = _colorForDifficulty(run.difficulty);
          canvas.drawPath(transformed, runPaint);

          final overlay = _likePaint(runPaint, Colors.grey);
          _drawDashedPath(canvas, transformed, overlay, dash: 2, gap: 16);
        } else {
          runPaint.color = Colors.grey;
          canvas.drawPath(transformed, runPaint);
        }
        continue;
      }

      if (lift != null) {
        if (lift.status == LiftOperatingStatus.open) {
          liftPaint.color = const Color(0xFFFF7A00).withValues(alpha: 0.90);
          canvas.drawPath(transformed, liftPaint);
        } else if (lift.status == LiftOperatingStatus.expected) {
          // Expected lift: dotted orange.
          liftPaint.color = const Color(0xFFFF7A00);
          _drawDashedPath(canvas, transformed, liftPaint, dash: 2, gap: 10);
        } else {
          // Closed lift highlight: show lift colour but dotted.
          if (hasHighlight) {
            final a = _likePaint(liftPaint, const Color(0xFFFF7A00));
            final b = _likePaint(liftPaint, Colors.grey);
            _drawAlternatingDashedPath(canvas, transformed, a, b, dash: 2, gap: 16);
          } else {
            liftPaint.color = Colors.grey;
            _drawDashedPath(canvas, transformed, liftPaint, dash: 2, gap: 10);
          }
        }
        continue;
      }

      // Fallback: if we don't have statuses yet (or the name didn't match),
      // still render shapes as neutral so something is visible.
      final isLikelyLift = _looksLikeLiftName(shape.name);

      if (isLikelyLift) {
        liftPaint.color = Colors.grey;
        _drawDashedPath(canvas, transformed, liftPaint, dash: 2, gap: 10);
      } else {
        runPaint.color = Colors.grey;
        canvas.drawPath(transformed, runPaint);
      }
    }
    _drawAnonymousGrey(canvas, matrix);
  }

  bool _looksLikeLiftName(String name) {
    final n = name.toLowerCase();
    if (n.contains('run')) return false;
    return n.contains('poma') ||
        n.contains('t-bar') ||
        n.contains('t bar') ||
        n.contains('funicular') ||
        n.contains('tow') ||
        n.contains('chair');
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        final segment = metric.extractPath(distance, next);
        canvas.drawPath(segment, paint);
        distance += dash + gap;
      }
    }
  }

  void _drawAlternatingDashedPath(
    Canvas canvas,
    Path path,
    Paint paintA,
    Paint paintB, {
    required double dash,
    required double gap,
  }) {
    var drawA = true;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        final segment = metric.extractPath(distance, next);
        canvas.drawPath(segment, drawA ? paintA : paintB);
        drawA = !drawA;
        distance += dash + gap;
      }
    }
  }

  Paint _likePaint(Paint base, Color color) {
    return Paint()
      ..style = base.style
      ..strokeCap = base.strokeCap
      ..strokeJoin = base.strokeJoin
      ..strokeWidth = base.strokeWidth
      ..isAntiAlias = base.isAntiAlias
      ..color = color;
  }

  void _drawAnonymousGrey(Canvas canvas, Matrix4 matrix) {
    for (final shape in overlaySet.shapes) {
      if (!shape.isAnonymous) continue;
      final transformed = shape.path.transform(matrix.storage);
      canvas.drawPath(
        transformed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 10
          ..isAntiAlias = true
          ..color = Colors.grey,
      );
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
  bool shouldRepaint(covariant SvgOverlayPainter oldDelegate) {
    return oldDelegate.overlaySet != overlaySet ||
        oldDelegate.runStatuses != runStatuses ||
        oldDelegate.liftStatuses != liftStatuses ||
        oldDelegate.testHalfOpenEnabled != testHalfOpenEnabled ||
        oldDelegate.highlightedNormalizedName != highlightedNormalizedName;
  }
}

