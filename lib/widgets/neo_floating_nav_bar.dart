import 'dart:ui';

import 'package:flutter/material.dart';

class NeoNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const NeoNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

class NeoFloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final List<NeoNavItem> items;
  final ValueChanged<int> onTap;
  final double maxWidth;

  const NeoFloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
    this.maxWidth = 520,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Floating container with glass effect
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: (isDark ? Colors.white : Colors.black)
                            .withOpacity(0.06),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: Colors.white.withOpacity(isDark ? 0.14 : 0.10),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.22),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: SizedBox(
                        height: 68,
                        child: _NeoBarContents(
                          currentIndex: currentIndex,
                          items: items,
                          onTap: onTap,
                        ),
                      ),
                    ),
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

class _NeoBarContents extends StatelessWidget {
  final int currentIndex;
  final List<NeoNavItem> items;
  final ValueChanged<int> onTap;

  const _NeoBarContents({
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / items.length;

        return Stack(
          children: [
            // Glowing orb under selected icon
            AnimatedPositioned(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              left: currentIndex * itemWidth + itemWidth / 2 - 16,
              top: 10,
              child: _GlowOrb(
                color: theme.colorScheme.primary.withOpacity(0.35),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  _NeoButton(
                    width: itemWidth,
                    item: items[i],
                    selected: i == currentIndex,
                    onTap: () => onTap(i),
                    colorScheme: theme.colorScheme,
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  const _GlowOrb({required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color, blurRadius: 20, spreadRadius: 6)],
      ),
    );
  }
}

class _NeoButton extends StatelessWidget {
  final double width;
  final NeoNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme colorScheme;

  const _NeoButton({
    required this.width,
    required this.item,
    required this.selected,
    required this.onTap,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = selected
        ? colorScheme.primary
        : colorScheme.onSurface.withOpacity(0.85);

    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              tween: Tween(
                begin: selected ? 0.9 : 1.0,
                end: selected ? 1.0 : 0.9,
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
            const SizedBox(height: 4),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: selected ? 1.0 : 0.0,
              child: AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: Text(
                  selected ? item.label : '',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
