import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class GlencoeBottomNav extends StatelessWidget {
  const GlencoeBottomNav({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onSelect,
  });

  final int selectedIndex;
  final List<GlencoeBottomNavItem> items;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Material(
        color: cs.surface,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: _NavItem(
                      item: items[i],
                      selected: i == selectedIndex,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSelect(i);
                      },
                      selectedColor: cs.onSurface,
                      unselectedColor: cs.onSurfaceVariant,
                      dotColor: cs.primary,
                      textStyle: tt.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GlencoeBottomNavItem {
  const GlencoeBottomNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.selectedColor,
    required this.unselectedColor,
    required this.dotColor,
    required this.textStyle,
  });

  final GlencoeBottomNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color unselectedColor;
  final Color dotColor;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : unselectedColor;
    final icon = selected ? item.selectedIcon : item.icon;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        splashColor: selectedColor.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: Icon(
                  icon,
                  color: color,
                  size: selected ? 28 : 26,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: selected ? 5 : 0,
                height: 5,
                decoration: BoxDecoration(
                  color: dotColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              // Keep overall height stable even when dot hidden.
              if (!selected) const SizedBox(height: 5),
              // Tooltip-like accessible fallback; we visually hide labels Instagram-style.
              ExcludeSemantics(
                child: Offstage(
                  offstage: true,
                  child: Text(item.label, style: textStyle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

