import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/mountain_report.dart';
import '../../models/run_overlays.dart';
import '../../widgets/header_bar.dart';

class OverlayEditorPage extends StatefulWidget {
  const OverlayEditorPage({
    super.key,
    required this.imageWidth,
    required this.imageHeight,
  });

  final double imageWidth;
  final double imageHeight;

  @override
  State<OverlayEditorPage> createState() => _OverlayEditorPageState();
}

class _OverlayEditorPageState extends State<OverlayEditorPage> {
  final _nameCtrl = TextEditingController();
  RunDifficulty _difficulty = RunDifficulty.difficult;

  // Current polyline being edited (normalized points).
  final List<RunPoint> _current = [];
  // Completed polylines.
  final List<List<RunPoint>> _paths = [];

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _addPoint(Offset localPos) {
    final nx = (localPos.dx / widget.imageWidth).clamp(0.0, 1.0);
    final ny = (localPos.dy / widget.imageHeight).clamp(0.0, 1.0);
    setState(() => _current.add(RunPoint(x: nx, y: ny)));
  }

  Future<void> _copyJson() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a run name first.')),
      );
      return;
    }

    final run = {
      'name': _nameCtrl.text.trim(),
      'difficulty': _difficultyLabel(_difficulty),
      'paths': [
        ..._paths.map(_encodePath),
        if (_current.isNotEmpty) _encodePath(_current),
      ],
    };

    final pretty = const JsonEncoder.withIndent('  ').convert(run);
    await Clipboard.setData(ClipboardData(text: pretty));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied JSON snippet to clipboard.')),
    );
  }

  List<List<double>> _encodePath(List<RunPoint> pts) =>
      pts.map((p) => [double.parse(p.x.toStringAsFixed(4)), double.parse(p.y.toStringAsFixed(4))]).toList();

  String _difficultyLabel(RunDifficulty d) {
    return switch (d) {
      RunDifficulty.easy => 'Easy',
      RunDifficulty.intermediate => 'Intermediate',
      RunDifficulty.difficult => 'Difficult',
      RunDifficulty.expert => 'Expert',
      RunDifficulty.unknown => 'Unknown',
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const Scaffold(
        body: Center(child: Text('Overlay editor is only available in debug builds.')),
      );
    }

    return Scaffold(
      appBar: const HeaderBar(title: 'Overlay Editor (Debug)'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Run name (must match Mountain Report)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<RunDifficulty>(
                        initialValue: _difficulty,
                        decoration: const InputDecoration(
                          labelText: 'Difficulty',
                          border: OutlineInputBorder(),
                        ),
                        items: RunDifficulty.values
                            .where((d) => d != RunDifficulty.unknown)
                            .map((d) => DropdownMenuItem(value: d, child: Text(_difficultyLabel(d))))
                            .toList(),
                        onChanged: (v) => setState(() => _difficulty = v ?? _difficulty),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _copyJson,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy JSON'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _current.isEmpty
                          ? null
                          : () => setState(() {
                                _current.removeLast();
                              }),
                      icon: const Icon(Icons.undo),
                      label: const Text('Undo point'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _current.length < 2
                          ? null
                          : () => setState(() {
                                _paths.add(List.of(_current));
                                _current.clear();
                              }),
                      icon: const Icon(Icons.add),
                      label: const Text('Finish polyline'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _current.clear();
                        _paths.clear();
                      }),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Clear all'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: InteractiveViewer(
              minScale: 0.6,
              maxScale: 8,
              child: GestureDetector(
                onTapDown: (d) => _addPoint(d.localPosition),
                child: SizedBox(
                  width: widget.imageWidth,
                  height: widget.imageHeight,
                  child: Stack(
                    children: [
                      Image.asset(
                        'assets/images/piste-map-2024.jpg',
                        width: widget.imageWidth,
                        height: widget.imageHeight,
                        fit: BoxFit.fill,
                      ),
                      CustomPaint(
                        painter: _EditorPainter(
                          paths: _paths,
                          current: _current,
                        ),
                        size: Size(widget.imageWidth, widget.imageHeight),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorPainter extends CustomPainter {
  _EditorPainter({required this.paths, required this.current});

  final List<List<RunPoint>> paths;
  final List<RunPoint> current;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF00BCD4).withValues(alpha: 0.9);

    final dot = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFFFC107).withValues(alpha: 0.95);

    void drawPolyline(List<RunPoint> pts) {
      if (pts.length < 2) return;
      final p = Path()..moveTo(pts.first.x * size.width, pts.first.y * size.height);
      for (final pt in pts.skip(1)) {
        p.lineTo(pt.x * size.width, pt.y * size.height);
      }
      canvas.drawPath(p, stroke);
    }

    for (final p in paths) {
      drawPolyline(p);
      for (final pt in p) {
        canvas.drawCircle(Offset(pt.x * size.width, pt.y * size.height), 4, dot);
      }
    }

    drawPolyline(current);
    for (final pt in current) {
      canvas.drawCircle(Offset(pt.x * size.width, pt.y * size.height), 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _EditorPainter oldDelegate) {
    return oldDelegate.paths != paths || oldDelegate.current != current;
  }
}

