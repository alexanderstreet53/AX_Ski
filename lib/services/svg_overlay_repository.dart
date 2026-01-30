import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/foundation.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:xml/xml.dart';
import 'dart:convert' show base64;
import 'dart:typed_data' show Uint8List;
import 'dart:ui' show Color, Rect;
import 'dart:ui' as ui;

import '../models/mountain_report.dart';
import '../models/svg_overlay.dart';

class SvgOverlayRepository {
  SvgOverlayRepository._();
  static final SvgOverlayRepository instance = SvgOverlayRepository._();

  SvgOverlaySet? _cached;
  ui.Image? _cachedBgImage;

  void clearCache() {
    _cached = null;
    _cachedBgImage = null;
  }

  static const _mapSvgAsset = 'assets/overlays/runs_overlay.svg';

  Future<SvgOverlaySet> load() async {
    // In debug, allow editing assets without full app restart.
    if (!kDebugMode && _cached != null) return _cached!;

    final raw = await rootBundle.loadString(_mapSvgAsset);
    final doc = XmlDocument.parse(raw);
    final svg = doc.rootElement;

    final width = _parseDouble(svg.getAttribute('width')) ?? 1;
    final height = _parseDouble(svg.getAttribute('height')) ?? 1;
    final (bgImage, bgRect) = await _loadEmbeddedBackground(doc);
    // The exported SVG's viewBox can include editor pan/zoom offsets.
    // For our map UI we want "pixel space" coordinates that match the embedded background image.
    final viewBox = bgRect ?? Rect.fromLTWH(0, 0, width, height);

    final shapes = <SvgOverlayShape>[];
    var unnamedIndex = 0;
    for (final el in svg.descendants.whereType<XmlElement>()) {
      final local = el.name.local;
      if (local != 'path') continue;

      final rawName = _labelFor(el)?.trim();
      final isEditorLine = rawName != null && rawName.toLowerCase().startsWith('manual_line_');
      final isAnonymous = rawName == null || rawName.isEmpty || isEditorLine;
      final name = isAnonymous ? 'Unnamed run ${++unnamedIndex}' : rawName;
      if (!isAnonymous && name.trim().toLowerCase() == 'bgimage') continue;

      final d = el.getAttribute('d');
      if (d == null || d.trim().isEmpty) continue;

      try {
        final path = parseSvgPathData(d);
        final difficultyHint = _difficultyHintFor(el);
        shapes.add(
          SvgOverlayShape(
            name: name.trim(),
            normalizedName: isAnonymous ? 'unnamed_$unnamedIndex' : normalizeOverlayName(name),
            difficultyHint: difficultyHint,
            path: path,
            isAnonymous: isAnonymous,
          ),
        );
      } catch (_) {
        // Skip malformed paths; keeps rendering robust.
      }
    }

    _cached = SvgOverlaySet(
      width: width,
      height: height,
      viewBox: viewBox,
      shapes: shapes,
      backgroundImage: bgImage,
      backgroundRect: bgRect,
    );
    return _cached!;
  }

  Future<(ui.Image?, Rect?)> _loadEmbeddedBackground(XmlDocument doc) async {
    final cached = _cachedBgImage;
    if (cached != null) {
      // Background rect is stable for this asset (we only support the standard bgImage element).
      final (_, rect) = _bgBytesAndRectFor(doc);
      return (cached, rect);
    }

    final (bytes, rect) = _bgBytesAndRectFor(doc);
    if (bytes == null || rect == null) return (null, null);

    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    _cachedBgImage = frame.image;
    return (_cachedBgImage, rect);
  }

  (Uint8List?, Rect?) _bgBytesAndRectFor(XmlDocument doc) {
    XmlElement? imageEl;
    for (final e in doc.descendants.whereType<XmlElement>()) {
      if (e.name.local != 'image') continue;
      if ((e.getAttribute('id') ?? '').trim() != 'bgImage') continue;
      imageEl = e;
      break;
    }
    if (imageEl == null) return (null, null);

    final href = imageEl.getAttribute('href') ??
        imageEl.getAttribute('href', namespace: 'http://www.w3.org/1999/xlink');

    if (href == null || href.trim().isEmpty) return (null, null);

    final v = href.trim();
    final prefix = 'base64,';
    final idx = v.indexOf(prefix);
    if (!v.startsWith('data:') || idx < 0) return (null, null);

    final b64 = v.substring(idx + prefix.length);
    Uint8List bytes;
    try {
      bytes = base64.decode(b64);
    } catch (_) {
      return (null, null);
    }

    final x = _parseDouble(imageEl.getAttribute('x')) ?? 0;
    final y = _parseDouble(imageEl.getAttribute('y')) ?? 0;
    final w = _parseDouble(imageEl.getAttribute('width'));
    final h = _parseDouble(imageEl.getAttribute('height'));
    if (w == null || h == null) return (null, null);

    return (bytes, Rect.fromLTWH(x, y, w, h));
  }

  double? _parseDouble(String? raw) {
    if (raw == null) return null;
    final v = raw.trim();
    if (v.isEmpty) return null;
    return double.tryParse(v);
  }

  Rect? _parseViewBox(String? raw) {
    if (raw == null) return null;
    final v = raw.trim();
    if (v.isEmpty) return null;
    final parts = v.split(RegExp(r'\s+')).where((p) => p.trim().isNotEmpty).toList();
    if (parts.length != 4) return null;
    final x = double.tryParse(parts[0]);
    final y = double.tryParse(parts[1]);
    final w = double.tryParse(parts[2]);
    final h = double.tryParse(parts[3]);
    if (x == null || y == null || w == null || h == null) return null;
    return Rect.fromLTWH(x, y, w, h);
  }

  String? _labelFor(XmlElement el) {
    return el.getAttribute('data-name') ??
        el.getAttribute('dataName') ??
        el.getAttribute('id');
  }

  RunDifficulty _difficultyHintFor(XmlElement pathEl) {
    // Infer from parent group ids created by the extractor/editor.
    // e.g. <g id="blue_runs"> ... <path ...>
    for (final a in pathEl.ancestors.whereType<XmlElement>()) {
      if (a.name.local != 'g') continue;
      final id = (a.getAttribute('id') ?? '').toLowerCase();
      if (id.contains('green')) return RunDifficulty.easy;
      if (id.contains('blue')) return RunDifficulty.intermediate;
      if (id.contains('red')) return RunDifficulty.difficult;
      if (id.contains('black')) return RunDifficulty.expert;
    }

    // Fall back to the SVG styling (stroke/fill) when the path isn’t grouped.
    final styleHint = _difficultyHintFromPaint(pathEl);
    if (styleHint != null) return styleHint;

    return RunDifficulty.unknown;
  }

  RunDifficulty? _difficultyHintFromPaint(XmlElement pathEl) {
    String? readStyleProp(String key) {
      final style = pathEl.getAttribute('style');
      if (style == null || style.trim().isEmpty) return null;
      for (final part in style.split(';')) {
        final idx = part.indexOf(':');
        if (idx <= 0) continue;
        final k = part.substring(0, idx).trim().toLowerCase();
        if (k != key) continue;
        return part.substring(idx + 1).trim();
      }
      return null;
    }

    final rawStroke = pathEl.getAttribute('stroke') ?? readStyleProp('stroke');
    final rawFill = pathEl.getAttribute('fill') ?? readStyleProp('fill');
    final raw = (rawStroke ?? rawFill)?.trim().toLowerCase();
    if (raw == null || raw.isEmpty || raw == 'none') return null;

    final rgb = _parseCssColor(raw);
    if (rgb == null) return null;
    return _nearestDifficulty(rgb);
  }

  Color? _parseCssColor(String raw) {
    final v = raw.trim().toLowerCase();
    if (v.isEmpty) return null;

    if (v == 'red') return const Color(0xFFF12C2F);
    if (v == 'green') return const Color(0xFF60BB5C);
    if (v == 'blue') return const Color(0xFF2A83C3);
    if (v == 'black') return const Color(0xFF111111);

    if (v.startsWith('#')) {
      final hex = v.substring(1);
      if (hex.length == 3) {
        final r = int.parse('${hex[0]}${hex[0]}', radix: 16);
        final g = int.parse('${hex[1]}${hex[1]}', radix: 16);
        final b = int.parse('${hex[2]}${hex[2]}', radix: 16);
        return Color.fromARGB(255, r, g, b);
      }
      if (hex.length == 6) {
        final r = int.parse(hex.substring(0, 2), radix: 16);
        final g = int.parse(hex.substring(2, 4), radix: 16);
        final b = int.parse(hex.substring(4, 6), radix: 16);
        return Color.fromARGB(255, r, g, b);
      }
      return null;
    }

    // rgb(42,131,195) or rgba(…)
    if (v.startsWith('rgb')) {
      final open = v.indexOf('(');
      final close = v.indexOf(')');
      if (open < 0 || close < 0 || close <= open) return null;
      final parts = v.substring(open + 1, close).split(',');
      if (parts.length < 3) return null;
      int parseChan(String s) => int.tryParse(s.trim()) ?? 0;
      final r = parseChan(parts[0]).clamp(0, 255);
      final g = parseChan(parts[1]).clamp(0, 255);
      final b = parseChan(parts[2]).clamp(0, 255);
      return Color.fromARGB(255, r, g, b);
    }

    return null;
  }

  RunDifficulty _nearestDifficulty(Color c) {
    int chan(double v) => (v * 255.0).round().clamp(0, 255);

    int dist2(Color a) {
      final dr = chan(a.r) - chan(c.r);
      final dg = chan(a.g) - chan(c.g);
      final db = chan(a.b) - chan(c.b);
      return dr * dr + dg * dg + db * db;
    }

    const green = Color(0xFF60BB5C);
    const blue = Color(0xFF2A83C3);
    const red = Color(0xFFF12C2F);
    const black = Color(0xFF111111);

    final dGreen = dist2(green);
    final dBlue = dist2(blue);
    final dRed = dist2(red);
    final dBlack = dist2(black);

    final best = [
      (dGreen, RunDifficulty.easy),
      (dBlue, RunDifficulty.intermediate),
      (dRed, RunDifficulty.difficult),
      (dBlack, RunDifficulty.expert),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    return best.first.$2;
  }
}

