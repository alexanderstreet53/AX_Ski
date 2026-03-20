import 'package:flutter/material.dart';

import '../app/app_theme.dart';

/// Frosted-glass style card used throughout the app.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding, this.margin});
  final Widget child;
  final EdgeInsets? padding;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SkiColors.glass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SkiColors.glassBorder),
      ),
      child: child,
    );
  }
}

/// European piste difficulty marker (circle/square/diamond).
class PisteMarker extends StatelessWidget {
  const PisteMarker({super.key, required this.color, required this.shape, this.size = 22, this.glow = true});
  final Color color;
  final PisteShape shape;
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final isRotated = shape == PisteShape.diamond;
    final borderRadius = shape == PisteShape.circle
        ? BorderRadius.circular(size)
        : BorderRadius.circular(size * 0.15);

    Widget marker = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: borderRadius,
        boxShadow: glow
            ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 6)]
            : null,
      ),
    );

    if (isRotated) {
      marker = Transform.rotate(angle: 0.785398, child: marker); // 45 degrees
    }

    return SizedBox(width: size + 4, height: size + 4, child: Center(child: marker));
  }

  /// Convenience constructors for European piste colors.
  static PisteMarker green({double size = 22, bool glow = true}) =>
      PisteMarker(color: SkiColors.green, shape: PisteShape.circle, size: size, glow: glow);
  static PisteMarker blue({double size = 22, bool glow = true}) =>
      PisteMarker(color: SkiColors.electric, shape: PisteShape.square, size: size, glow: glow);
  static PisteMarker red({double size = 22, bool glow = true}) =>
      PisteMarker(color: SkiColors.red, shape: PisteShape.diamond, size: size, glow: glow);
  static PisteMarker black({double size = 22, bool glow = true}) =>
      PisteMarker(color: const Color(0xFF334155), shape: PisteShape.diamond, size: size, glow: glow);
}

enum PisteShape { circle, square, diamond }

/// Status badge (Open / Closed / Expected).
class StatusBadge extends StatelessWidget {
  const StatusBadge.open({super.key}) : label = 'Open', color = SkiColors.green;
  const StatusBadge.closed({super.key}) : label = 'Closed', color = const Color(0xFF64748B);
  const StatusBadge.expected({super.key}) : label = 'Expected', color = SkiColors.amber;
  const StatusBadge.unknown({super.key}) : label = '—', color = const Color(0xFF64748B);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
