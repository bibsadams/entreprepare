import 'dart:ui';

import 'package:flutter/material.dart';

class FloatingNavWrapper extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;
  final double maxWidth;

  const FloatingNavWrapper({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.destinations,
    this.maxWidth = 560,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black).withOpacity(
                      0.04,
                    ),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withOpacity(isDark ? 0.16 : 0.10),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.22),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: SizedBox(
                      height: 72,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (var i = 0; i < destinations.length; i++)
                            _PillNavButton(
                              destination: destinations[i],
                              selected: i == selectedIndex,
                              onTap: () => onSelected(i),
                              colorScheme: theme.colorScheme,
                              textColor: theme.colorScheme.onSurface,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavButton extends StatelessWidget {
  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme colorScheme;
  final Color textColor;

  const _PillNavButton({
    required this.destination,
    required this.selected,
    required this.onTap,
    required this.colorScheme,
    required this.textColor,
  });

  Widget _tintIcon(Widget icon, Color color) {
    if (icon is Icon) {
      return Icon(icon.icon, size: icon.size, color: color);
    }
    return IconTheme(
      data: IconThemeData(color: color),
      child: icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = colorScheme.primary.withOpacity(0.16);
    final border = colorScheme.primary.withOpacity(0.28);
    final iconCol = selected
        ? colorScheme.primary
        : textColor.withOpacity(0.85);
    final labelCol = selected
        ? colorScheme.primary
        : textColor.withOpacity(0.75);

    final iconWidget = selected && destination.selectedIcon != null
        ? destination.selectedIcon!
        : destination.icon;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? bg : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: selected ? Border.all(color: border) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              tween: Tween(
                begin: selected ? 0.94 : 1.0,
                end: selected ? 1.0 : 0.94,
              ),
              builder: (context, scale, child) => Transform.scale(
                scale: scale,
                child: _tintIcon(iconWidget, iconCol),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: Padding(
                padding: EdgeInsets.only(left: selected ? 8 : 0),
                child: selected
                    ? Text(
                        destination.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: labelCol,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
