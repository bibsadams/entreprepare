import 'dart:ui';

import 'package:flutter/material.dart';

class NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

class ModernBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final List<NavItem> items;
  final ValueChanged<int> onTap;
  final EdgeInsets padding;

  const ModernBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 12),
  }) : assert(items.length >= 2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.labelMedium;

    return SafeArea(
      top: false,
      child: Padding(
        padding: padding,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.08),
                border: Border.all(color: Colors.white.withOpacity(0.12)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: SizedBox(
                height: 72,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth = constraints.maxWidth / items.length;
                    final indicatorWidth = 64.0;
                    final left =
                        currentIndex * itemWidth +
                        (itemWidth - indicatorWidth) / 2;

                    return Stack(
                      children: [
                        // Animated pill indicator
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          left: left,
                          bottom: 6,
                          width: indicatorWidth,
                          height: 36,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                colors: [
                                  theme.colorScheme.primary.withOpacity(0.22),
                                  theme.colorScheme.primary.withOpacity(0.08),
                                ],
                              ),
                              border: Border.all(
                                color: theme.colorScheme.primary.withOpacity(
                                  0.28,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Items
                        Row(
                          children: [
                            for (var i = 0; i < items.length; i++)
                              _NavButton(
                                width: itemWidth,
                                item: items[i],
                                selected: i == currentIndex,
                                onTap: () => onTap(i),
                                textStyle: textStyle,
                                colorScheme: theme.colorScheme,
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final double width;
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final TextStyle? textStyle;
  final ColorScheme colorScheme;

  const _NavButton({
    required this.width,
    required this.item,
    required this.selected,
    required this.onTap,
    required this.textStyle,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = selected
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurface.withOpacity(0.8);

    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              tween: Tween(
                begin: selected ? 0.95 : 1.0,
                end: selected ? 1.0 : 0.95,
              ),
              builder: (context, scale, child) => Transform.scale(
                scale: scale,
                child: Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 24,
                  color: iconColor,
                ),
              ),
            ),
            const SizedBox(height: 6),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              style: (textStyle ?? const TextStyle()).copyWith(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? colorScheme.onPrimaryContainer.withOpacity(0.95)
                    : colorScheme.onSurface.withOpacity(0.75),
                letterSpacing: 0.2,
              ),
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
