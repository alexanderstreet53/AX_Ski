import 'dart:ui' as ui;

import 'mountain_report.dart';

class SvgOverlaySet {
  const SvgOverlaySet({
    required this.width,
    required this.height,
    required this.viewBox,
    required this.shapes,
    this.backgroundImage,
    this.backgroundRect,
  });

  final double width;
  final double height;
  final ui.Rect viewBox;
  final List<SvgOverlayShape> shapes;

  /// Optional background image extracted from the source SVG (e.g. <image id="bgImage" ...>).
  /// Coordinates are in the SVG user space (same as [viewBox]).
  final ui.Image? backgroundImage;
  final ui.Rect? backgroundRect;
}

class SvgOverlayShape {
  const SvgOverlayShape({
    required this.name,
    required this.normalizedName,
    this.difficultyHint,
    required this.path,
    this.isAnonymous = false,
  });

  final String name;
  final String normalizedName;
  final RunDifficulty? difficultyHint;
  final ui.Path path;
  final bool isAnonymous;
}

String normalizeOverlayName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

