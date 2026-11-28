import 'dart:ui';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/liquid_glass_theme.dart';

/// Floating Apple Liquid Glass pill bottom navigation bar with 4 tabs,
/// smooth spring-like selection highlight, and live active download badge.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.strings,
    this.activeDownloadCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final AppStrings strings;
  final int activeDownloadCount;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final items = <_NavItem>[
      _NavItem(
        icon: Icons.download_rounded,
        activeIcon: Icons.download_for_offline_rounded,
        label: strings.navHome,
      ),
      _NavItem(
        icon: Icons.layers_outlined,
        activeIcon: Icons.layers_rounded,
        label: strings.navQueue,
        badgeCount: activeDownloadCount,
      ),
      _NavItem(
        icon: Icons.history_rounded,
        activeIcon: Icons.history_rounded,
        label: strings.navHistory,
      ),
      _NavItem(
        icon: Icons.tune_rounded,
        activeIcon: Icons.tune_rounded,
        label: strings.navSettings,
      ),
    ];

    const itemCount = 4;
    final normalizedAlignmentX = itemCount <= 1
        ? 0.0
        : -1.0 + (2.0 * currentIndex / (itemCount - 1));
    final alignedX = isRtl ? -normalizedAlignmentX : normalizedAlignmentX;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset > 0 ? bottomInset : 14),
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9999),
          boxShadow: [
            BoxShadow(
              color: palette.isDark
                  ? Colors.black.withValues(alpha: 0.52)
                  : const Color(0xFF0F172A).withValues(alpha: 0.12),
              blurRadius: 30,
              offset: const Offset(0, 12),
              spreadRadius: -6,
            ),
          ],
        ),
        child: RepaintBoundary(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(
                    color: palette.borderGlassStrong,
                    width: 1,
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.2, 1.0],
                    colors: [
                      Color.lerp(
                        palette.surfaceElevated,
                        Colors.white,
                        palette.isDark ? 0.04 : 0.30,
                      )!
                          .withValues(alpha: palette.isDark ? 0.88 : 0.92),
                      palette.surfaceElevated
                          .withValues(alpha: palette.isDark ? 0.88 : 0.90),
                      palette.surfaceElevated
                          .withValues(alpha: palette.isDark ? 0.92 : 0.94),
                    ],
                  ),
                ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final pillWidth = constraints.maxWidth / itemCount;
                  return Stack(
                    children: [
                      // Spring-like animated selection pill
                      AnimatedAlign(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutBack,
                        alignment: Alignment(alignedX, 0),
                        child: Container(
                          width: pillWidth,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9999),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                SamColors.accentTop,
                                SamColors.accent,
                                SamColors.accentBottom,
                              ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                              width: 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: SamColors.accentGlow,
                                blurRadius: 16,
                                offset: Offset(0, 4),
                                spreadRadius: -4,
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Tab buttons
                      Row(
                        children: List.generate(itemCount, (index) {
                          final item = items[index];
                          final selected = index == currentIndex;
                          return Expanded(
                            child: _NavTabButton(
                              item: item,
                              selected: selected,
                              onTap: () => onTap(index),
                            ),
                          );
                        }),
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

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final fgColor = selected ? Colors.white : palette.inkSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.06 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      selected ? item.activeIcon : item.icon,
                      size: 22,
                      color: fgColor,
                    ),
                  ),
                  if (item.badgeCount > 0)
                    PositionedDirectional(
                      top: -5,
                      end: -10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        constraints: const BoxConstraints(minWidth: 18),
                        decoration: BoxDecoration(
                          color: selected ? Colors.white : SamColors.accent,
                          borderRadius: BorderRadius.circular(9999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          item.badgeCount > 99 ? '99+' : '${item.badgeCount}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: selected ? SamColors.accent : Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: fgColor,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 10.5,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
