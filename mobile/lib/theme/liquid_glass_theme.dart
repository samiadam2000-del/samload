import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Exact Apple Liquid Glass color tokens matching SamLoad desktop (src/index.css).
class SamColors {
  SamColors._();

  // Brand Azure accent
  static const Color accent = Color(0xFF007AFF);
  static const Color accentBright = Color(0xFF0A84FF);
  static const Color accentHover = Color(0xFF0066D6);
  static const Color accentTop = Color(0xFF1A8CFF);
  static const Color accentBottom = Color(0xFF0066E6);
  static const Color accentSoftLight = Color(0x24007AFF);
  static const Color accentSoftDark = Color(0x29007AFF);
  static const Color accentGlow = Color(0x57007AFF);

  // Semantic colors
  static const Color success = Color(0xFF34C759);
  static const Color warning = Color(0xFFFF9F0A);
  static const Color danger = Color(0xFFFF3B30);

  // Light mode (Frosted Pearl)
  static const Color canvasLight = Color(0xFFF2F4F8);
  static const Color surfaceGlassLight = Color(0xB8FFFFFF);
  static const Color surfaceElevatedLight = Color(0xE0FFFFFF);
  static const Color surfacePillLight = Color(0xF2FFFFFF);
  static const Color borderGlassLight = Color(0x120F172A);
  static const Color borderGlassStrongLight = Color(0x1F0F172A);
  static const Color inkPrimaryLight = Color(0xFF111113);
  static const Color inkSecondaryLight = Color(0xFF6E6E73);
  static const Color specularTopLight = Color(0xF5FFFFFF);

  // Dark mode (Obsidian Dark)
  static const Color canvasDark = Color(0xFF09090B);
  static const Color surfaceGlassDark = Color(0xB8141416);
  static const Color surfaceElevatedDark = Color(0xD61C1C1F);
  static const Color surfacePillDark = Color(0xEB26262A);
  static const Color borderGlassDark = Color(0x14FFFFFF);
  static const Color borderGlassStrongDark = Color(0x24FFFFFF);
  static const Color inkPrimaryDark = Color(0xFFF5F5F7);
  static const Color inkSecondaryDark = Color(0xFF8E8E93);
  static const Color specularTopDark = Color(0x26FFFFFF);
}

/// ThemeExtension providing resolved Liquid Glass surface & ink colors.
class SamPalette extends ThemeExtension<SamPalette> {
  const SamPalette({
    required this.isDark,
    required this.canvas,
    required this.surfaceGlass,
    required this.surfaceElevated,
    required this.surfacePill,
    required this.borderGlass,
    required this.borderGlassStrong,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.accentSoft,
    required this.specularTop,
  });

  final bool isDark;
  final Color canvas;
  final Color surfaceGlass;
  final Color surfaceElevated;
  final Color surfacePill;
  final Color borderGlass;
  final Color borderGlassStrong;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color accentSoft;
  final Color specularTop;

  static const SamPalette light = SamPalette(
    isDark: false,
    canvas: SamColors.canvasLight,
    surfaceGlass: SamColors.surfaceGlassLight,
    surfaceElevated: SamColors.surfaceElevatedLight,
    surfacePill: SamColors.surfacePillLight,
    borderGlass: SamColors.borderGlassLight,
    borderGlassStrong: SamColors.borderGlassStrongLight,
    inkPrimary: SamColors.inkPrimaryLight,
    inkSecondary: SamColors.inkSecondaryLight,
    accentSoft: SamColors.accentSoftLight,
    specularTop: SamColors.specularTopLight,
  );

  static const SamPalette dark = SamPalette(
    isDark: true,
    canvas: SamColors.canvasDark,
    surfaceGlass: SamColors.surfaceGlassDark,
    surfaceElevated: SamColors.surfaceElevatedDark,
    surfacePill: SamColors.surfacePillDark,
    borderGlass: SamColors.borderGlassDark,
    borderGlassStrong: SamColors.borderGlassStrongDark,
    inkPrimary: SamColors.inkPrimaryDark,
    inkSecondary: SamColors.inkSecondaryDark,
    accentSoft: SamColors.accentSoftDark,
    specularTop: SamColors.specularTopDark,
  );

  static SamPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<SamPalette>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  SamPalette copyWith({
    bool? isDark,
    Color? canvas,
    Color? surfaceGlass,
    Color? surfaceElevated,
    Color? surfacePill,
    Color? borderGlass,
    Color? borderGlassStrong,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? accentSoft,
    Color? specularTop,
  }) {
    return SamPalette(
      isDark: isDark ?? this.isDark,
      canvas: canvas ?? this.canvas,
      surfaceGlass: surfaceGlass ?? this.surfaceGlass,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfacePill: surfacePill ?? this.surfacePill,
      borderGlass: borderGlass ?? this.borderGlass,
      borderGlassStrong: borderGlassStrong ?? this.borderGlassStrong,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      accentSoft: accentSoft ?? this.accentSoft,
      specularTop: specularTop ?? this.specularTop,
    );
  }

  @override
  SamPalette lerp(ThemeExtension<SamPalette>? other, double t) {
    if (other is! SamPalette) return this;
    return SamPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surfaceGlass: Color.lerp(surfaceGlass, other.surfaceGlass, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfacePill: Color.lerp(surfacePill, other.surfacePill, t)!,
      borderGlass: Color.lerp(borderGlass, other.borderGlass, t)!,
      borderGlassStrong:
          Color.lerp(borderGlassStrong, other.borderGlassStrong, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      specularTop: Color.lerp(specularTop, other.specularTop, t)!,
    );
  }
}

/// SamLoad Liquid Glass ThemeData factory using Rubik typography.
class SamTheme {
  SamTheme._();

  static ThemeData dark() => _buildTheme(SamPalette.dark, Brightness.dark);

  static ThemeData light() => _buildTheme(SamPalette.light, Brightness.light);

  static ThemeData _buildTheme(SamPalette palette, Brightness brightness) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: SamColors.accent,
      brightness: brightness,
    ).copyWith(
      primary: SamColors.accent,
      onPrimary: Colors.white,
      secondary: SamColors.accentBright,
      onSecondary: Colors.white,
      surface: palette.canvas,
      onSurface: palette.inkPrimary,
      error: SamColors.danger,
      onError: Colors.white,
      outline: palette.borderGlassStrong,
    );

    final baseText = brightness == Brightness.dark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    final rubikFamily = GoogleFonts.rubik().fontFamily;
    final textTheme = baseText.apply(
      fontFamily: rubikFamily,
      bodyColor: palette.inkPrimary,
      displayColor: palette.inkPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: palette.canvas,
      fontFamily: rubikFamily,
      textTheme: textTheme,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: palette.inkPrimary,
        ),
      ),
      dividerColor: palette.borderGlass,
      splashFactory: InkSparkle.splashFactory,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.surfaceElevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: palette.inkPrimary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.borderGlassStrong),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceElevated,
        modalBackgroundColor: palette.surfaceElevated,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: palette.borderGlassStrong),
        ),
      ),
    );
  }
}

/// Ambient light-pool backdrop behind Liquid Glass surfaces.
class AmbientBackdrop extends StatelessWidget {
  const AmbientBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final isDark = palette.isDark;

    return ColoredBox(
      color: palette.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Top-left Azure ambient glow
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: isDark
                        ? const Alignment(-0.64, -0.88)
                        : const Alignment(-0.72, -0.84),
                    radius: 0.95,
                    colors: [
                      isDark
                          ? const Color(0x18007AFF)
                          : const Color(0x1C007AFF),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Top-right soft light pool
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.76, -0.68),
                    radius: 0.85,
                    colors: [
                      isDark
                          ? const Color(0x0AFFFFFF)
                          : const Color(0x2478B9FF),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Bottom subtle Azure / Pearl glow
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, 0.95),
                    radius: 0.9,
                    colors: [
                      isDark
                          ? const Color(0x100A84FF)
                          : const Color(0xB8FFFFFF),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Elevated Apple Liquid Glass card with backdrop blur, specular edge & shadow.
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderRadius = 28,
    this.blurSigma = 24,
    this.elevated = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final bool elevated;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final radius = BorderRadius.circular(borderRadius);

    final content = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          decoration: BoxDecoration(
            color: elevated ? palette.surfaceElevated : palette.surfaceGlass,
            borderRadius: radius,
            border: Border.all(
              color:
                  elevated ? palette.borderGlassStrong : palette.borderGlass,
              width: 1,
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.08, 1.0],
              colors: [
                palette.specularTop.withValues(alpha: palette.isDark ? 0.09 : 0.45),
                elevated ? palette.surfaceElevated : palette.surfaceGlass,
                elevated ? palette.surfaceElevated : palette.surfaceGlass,
              ],
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: onTap != null
                ? InkWell(
                    onTap: onTap,
                    borderRadius: radius,
                    child: Padding(padding: padding, child: child),
                  )
                : Padding(padding: padding, child: child),
          ),
        ),
      ),
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: palette.isDark
                ? Colors.black.withValues(alpha: elevated ? 0.48 : 0.36)
                : const Color(0xFF0F172A)
                    .withValues(alpha: elevated ? 0.09 : 0.06),
            blurRadius: elevated ? 32 : 20,
            offset: Offset(0, elevated ? 14 : 8),
            spreadRadius: -6,
          ),
        ],
      ),
      child: content,
    );
  }
}

/// Frosted Liquid Pill capsule for badges, chips, and segmented controls.
class LiquidPill extends StatelessWidget {
  const LiquidPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.selected = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final radius = BorderRadius.circular(9999);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: radius,
            color: selected ? null : palette.surfacePill,
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      SamColors.accentTop,
                      SamColors.accent,
                      SamColors.accentBottom,
                    ],
                  )
                : null,
            border: Border.all(
              color: selected
                  ? Colors.white.withValues(alpha: 0.24)
                  : palette.borderGlass,
              width: 1,
            ),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: SamColors.accentGlow,
                      blurRadius: 16,
                      offset: Offset(0, 6),
                      spreadRadius: -4,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: onTap != null
                ? InkWell(
                    onTap: onTap,
                    borderRadius: radius,
                    child: Padding(padding: padding, child: child),
                  )
                : Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Glossy Azure primary pill button with press-scale feedback.
class LiquidPrimaryButton extends StatefulWidget {
  const LiquidPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.isLoading = false,
    this.expanded = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool expanded;
  final EdgeInsetsGeometry padding;

  @override
  State<LiquidPrimaryButton> createState() => _LiquidPrimaryButtonState();
}

class _LiquidPrimaryButtonState extends State<LiquidPrimaryButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final child = AnimatedScale(
      scale: _pressed && _enabled ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: _enabled ? 1.0 : 0.48,
        duration: const Duration(milliseconds: 150),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9999),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.52, 1.0],
              colors: [
                SamColors.accentTop,
                SamColors.accent,
                SamColors.accentBottom,
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1,
            ),
            boxShadow: _enabled
                ? const [
                    BoxShadow(
                      color: SamColors.accentGlow,
                      blurRadius: 20,
                      offset: Offset(0, 6),
                      spreadRadius: -4,
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _enabled ? widget.onPressed : null,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              borderRadius: BorderRadius.circular(9999),
              child: Padding(
                padding: widget.padding,
                child: Row(
                  mainAxisSize:
                      widget.expanded ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.isLoading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    else if (widget.icon != null)
                      Icon(widget.icon, size: 19, color: Colors.white),
                    if (widget.isLoading || widget.icon != null)
                      const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return widget.expanded ? SizedBox(width: double.infinity, child: child) : child;
  }
}

/// Frosted glass secondary pill button.
class LiquidSecondaryButton extends StatefulWidget {
  const LiquidSecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.expanded = false,
    this.destructive = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool expanded;
  final bool destructive;
  final EdgeInsetsGeometry padding;

  @override
  State<LiquidSecondaryButton> createState() => _LiquidSecondaryButtonState();
}

class _LiquidSecondaryButtonState extends State<LiquidSecondaryButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final fgColor = widget.destructive ? SamColors.danger : palette.inkPrimary;
    final radius = BorderRadius.circular(9999);

    final child = AnimatedScale(
      scale: _pressed && _enabled ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: _enabled ? 1.0 : 0.45,
        duration: const Duration(milliseconds: 150),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              decoration: BoxDecoration(
                color: palette.surfacePill,
                borderRadius: radius,
                border: Border.all(
                  color: widget.destructive
                      ? SamColors.danger.withValues(alpha: 0.35)
                      : palette.borderGlassStrong,
                  width: 1,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onPressed,
                  onHighlightChanged: (v) => setState(() => _pressed = v),
                  borderRadius: radius,
                  child: Padding(
                    padding: widget.padding,
                    child: Row(
                      mainAxisSize:
                          widget.expanded ? MainAxisSize.max : MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(widget.icon, size: 18, color: fgColor),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.labelLarge?.copyWith(
                                      color: fgColor,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
                                    ),
                          ),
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
    );

    return widget.expanded ? SizedBox(width: double.infinity, child: child) : child;
  }
}

/// Rounded pill frosted glass input field with Azure focus ring.
class LiquidInputField extends StatefulWidget {
  const LiquidInputField({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.prefixIcon,
    this.suffix,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.textDirection,
    this.maxLines = 1,
    this.borderRadius = 9999,
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final Widget? prefixIcon;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextDirection? textDirection;
  final int maxLines;
  final double borderRadius;
  final bool autofocus;
  final bool enabled;

  @override
  State<LiquidInputField> createState() => _LiquidInputFieldState();
}

class _LiquidInputFieldState extends State<LiquidInputField> {
  FocusNode? _internalFocus;
  bool _focused = false;

  FocusNode get _effectiveFocus => widget.focusNode ?? _internalFocus!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _internalFocus = FocusNode();
    }
    _effectiveFocus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant LiquidInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocus)?.removeListener(_onFocusChange);
      if (widget.focusNode == null && _internalFocus == null) {
        _internalFocus = FocusNode();
      }
      _effectiveFocus.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() => _focused = _effectiveFocus.hasFocus);
    }
  }

  @override
  void dispose() {
    _effectiveFocus.removeListener(_onFocusChange);
    _internalFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final radius = BorderRadius.circular(
      widget.maxLines > 1 ? 22 : widget.borderRadius,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: _focused
            ? [
                BoxShadow(
                  color: palette.accentSoft,
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: palette.surfaceGlass,
              borderRadius: radius,
              border: Border.all(
                color: _focused ? SamColors.accent : palette.borderGlassStrong,
                width: 1,
              ),
            ),
            child: TextField(
              controller: widget.controller,
              focusNode: _effectiveFocus,
              enabled: widget.enabled,
              autofocus: widget.autofocus,
              maxLines: widget.maxLines,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              textDirection: widget.textDirection,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.inkPrimary,
                    fontSize: 15,
                  ),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.inkSecondary,
                      fontSize: 14,
                    ),
                prefixIcon: widget.prefixIcon,
                suffixIcon: widget.suffix,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: widget.maxLines > 1 ? 14 : 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular translucent Azure water-drop orb matching .liquid-drop-orb.
class LiquidDropOrb extends StatelessWidget {
  const LiquidDropOrb({
    super.key,
    this.size = 56,
    this.child,
  });

  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final isDark = SamPalette.of(context).isDark;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment(-0.6, -0.8),
          end: Alignment(0.7, 0.9),
          stops: [0.0, 0.55, 1.0],
          colors: [
            Color(0xD940A9FF),
            Color(0xEB007AFF),
            Color(0xF5005CD6),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.24 : 0.36),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: SamColors.accent.withValues(alpha: isDark ? 0.42 : 0.45),
            blurRadius: 28,
            offset: const Offset(0, 10),
            spreadRadius: -6,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Top-left specular water-drop highlight
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.36, -0.52),
                  radius: 0.65,
                  colors: [
                    Colors.white.withValues(alpha: 0.62),
                    Colors.white.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.38, 0.72],
                ),
              ),
            ),
          ),
          ?child,
        ],
      ),
    );
  }
}
