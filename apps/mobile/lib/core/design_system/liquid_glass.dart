import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'app_icon.dart';
import 'roamly_motion.dart';
import 'roamly_theme.dart';

/// Crisp azure alpine mountain backdrop on top-right fading cleanly into porcelain sky.
class AtmosphericHeaderBackdrop extends StatelessWidget {
  const AtmosphericHeaderBackdrop({
    super.key,
    this.height = 460,
  });

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);
    final bg = AppleColors.groupedBg(context);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: height,
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: FractionallySizedBox(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: Opacity(
                  opacity: isDark ? 0.30 : 0.88,
                  child: Image.asset(
                    'assets/images/mountain_azure_bg.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.topRight,
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    bg,
                    bg.withValues(alpha: 0.88),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.28, 0.72],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    bg.withValues(alpha: 0.45),
                    Colors.transparent,
                    bg.withValues(alpha: 0.72),
                    bg,
                  ],
                  stops: const [0.0, 0.22, 0.74, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crystal-clear iOS 26/27 Liquid Glass surface with animated tint & exact Apple Squircle specular rim.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.blurSigma = 22,
    this.padding,
    this.tintColor,
    this.shadowOpacity,
    this.isOverMedia = false,
  });

  final Widget child;
  final double borderRadius;
  final double blurSigma;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final double? shadowOpacity;
  final bool isOverMedia;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(borderRadius),
    );

    final Color fill = tintColor ??
        (isOverMedia
            ? Colors.white.withValues(alpha: 0.28)
            : isDark
                ? const Color(0xFF1C1E24).withValues(alpha: 0.74)
                : Colors.white.withValues(alpha: 0.68));

    final double ambientShadow = shadowOpacity ?? (isDark ? 0.36 : 0.06);

    return AnimatedContainer(
      duration: RoamlyMotion.fast,
      curve: RoamlyMotion.appleSpring,
      decoration: ShapeDecoration(
        shape: shape,
        shadows: ambientShadow > 0
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: ambientShadow),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                  spreadRadius: -6,
                ),
              ]
            : null,
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: CustomPaint(
            foregroundPainter: _SquircleRimPainter(
              shape: shape,
              isDark: isDark || isOverMedia,
            ),
            child: AnimatedContainer(
              duration: RoamlyMotion.fast,
              curve: RoamlyMotion.appleSpring,
              padding: padding,
              color: fill,
              child: Material(
                type: MaterialType.transparency,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SquircleRimPainter extends CustomPainter {
  const _SquircleRimPainter({
    required this.shape,
    required this.isDark,
  });

  final RoundedSuperellipseBorder shape;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = shape.getOuterPath(rect.deflate(0.5));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.34),
                Colors.white.withValues(alpha: 0.06),
                Colors.white.withValues(alpha: 0.18),
              ]
            : [
                Colors.white.withValues(alpha: 0.96),
                Colors.white.withValues(alpha: 0.35),
                Colors.white.withValues(alpha: 0.85),
              ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SquircleRimPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.isDark != isDark;
}

/// Crisp white / dark-slate card with generous Apple Squircle curvature.
class EditorialCard extends StatelessWidget {
  const EditorialCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 26,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      side: BorderSide(
        color: isDark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.black.withValues(alpha: 0.025),
        width: 0.6,
      ),
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: AppleColors.card(context),
        shape: shape,
        shadows: elevated
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.045),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                  spreadRadius: -6,
                ),
              ]
            : null,
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: child,
          ),
        ),
      ),
    );
  }
}

class AppleHairlineDivider extends StatelessWidget {
  const AppleHairlineDivider({super.key, this.indent = 16});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 0.6,
      margin: EdgeInsets.only(left: indent),
      color: AppleColors.separator(context),
    );
  }
}

/// True physics-based spring press wrapper (interruptible, zero layout shift, iOS-grade rebound).
class ApplePressable extends StatefulWidget {
  const ApplePressable({
    super.key,
    required this.onTap,
    required this.child,
    this.scale = 0.96,
    this.haptic = true,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double scale;
  final bool haptic;

  @override
  State<ApplePressable> createState() => _ApplePressableState();
}

class _ApplePressableState extends State<ApplePressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (RoamlyMotion.reduceMotion(context)) {
      _controller.value = target;
      return;
    }
    final simulation = SpringSimulation(
      RoamlyMotion.pressSpring,
      _controller.value,
      target,
      _controller.velocity,
    );
    _controller.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _animateTo(widget.scale),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              _animateTo(1.0);
              if (widget.haptic) RoamlyHaptics.selection();
              widget.onTap?.call();
            },
      onTapCancel: () => _animateTo(1.0),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final currentScale = _controller.value.clamp(0.88, 1.04);
          return Transform.scale(
            scale: currentScale,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Circular frosted glass or solid white icon button (Phosphor Duotone / Fill).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.iconSize = 19,
    this.iconColor,
    this.iconStyle = AppIconStyle.regular,
    this.backgroundColor,
    this.useGlass = true,
    this.isOverMedia = false,
  });

  final RoamlyIconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final AppIconStyle iconStyle;
  final Color? backgroundColor;
  final bool useGlass;
  final bool isOverMedia;

  @override
  Widget build(BuildContext context) {
    final resolvedIconColor =
        iconColor ?? (isOverMedia ? Colors.white : AppleColors.label(context));

    return ApplePressable(
      onTap: onTap,
      scale: 0.90,
      child: SizedBox(
        width: size,
        height: size,
        child: useGlass
            ? LiquidGlassSurface(
                borderRadius: size / 2,
                blurSigma: 20,
                isOverMedia: isOverMedia,
                tintColor: backgroundColor,
                shadowOpacity: isOverMedia ? 0.14 : 0.05,
                child: Center(
                  child: AppIcon(
                    icon: icon,
                    size: iconSize,
                    style: iconStyle,
                    color: resolvedIconColor,
                  ),
                ),
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: backgroundColor ?? AppleColors.card(context),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: AppIcon(
                    icon: icon,
                    size: iconSize,
                    style: iconStyle,
                    color: resolvedIconColor,
                  ),
                ),
              ),
      ),
    );
  }
}

/// Single-tree morphing Category Pill: smoothly interpolates between Frosted Liquid Glass
/// and Solid Obsidian without swapping widget trees (zero visual pop!).
class TravelCategoryPill extends StatelessWidget {
  const TravelCategoryPill({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final RoamlyIconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);

    final pillTint = selected
        ? (isDark ? AppleColors.lime : AppleColors.obsidian)
        : (isDark
            ? const Color(0xFF1C1E24).withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.68));

    final circleColor = selected
        ? (isDark ? AppleColors.obsidian : Colors.white)
        : (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.88));

    final iconColor = selected
        ? (isDark ? AppleColors.lime : AppleColors.obsidian)
        : AppleColors.label(context);

    final textColor = selected
        ? (isDark ? AppleColors.obsidian : Colors.white)
        : AppleColors.label(context);

    return ApplePressable(
      onTap: onTap,
      scale: 0.95,
      child: LiquidGlassSurface(
        borderRadius: 999,
        blurSigma: 18,
        tintColor: pillTint,
        shadowOpacity: selected ? 0.14 : 0.04,
        padding: const EdgeInsets.fromLTRB(5, 5, 16, 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: RoamlyMotion.fast,
              curve: RoamlyMotion.appleSpring,
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: circleColor,
              ),
              child: Center(
                child: AppIcon(
                  icon: icon,
                  size: 17,
                  style: AppIconStyle.duotone,
                  color: iconColor,
                ),
              ),
            ),
            const SizedBox(width: 9),
            AnimatedDefaultTextStyle(
              duration: RoamlyMotion.fast,
              curve: RoamlyMotion.appleSpring,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.1,
                color: textColor,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

/// Signature Obsidian Black Pill with circular Electric Lime Phosphor icon orb docked on the left.
class ObsidianLimeCtaButton extends StatelessWidget {
  const ObsidianLimeCtaButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final RoamlyIconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);

    return ApplePressable(
      onTap: onPressed,
      scale: 0.97,
      child: Container(
        height: 56,
        padding: const EdgeInsets.all(5),
        decoration: ShapeDecoration(
          color: isDark ? AppleColors.darkCard : AppleColors.obsidian,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(999),
            side: isDark
                ? BorderSide(color: Colors.white.withValues(alpha: 0.1))
                : BorderSide.none,
          ),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppleColors.lime,
                ),
                child: Center(
                  child: loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            color: AppleColors.obsidian,
                          ),
                        )
                      : AppIcon(
                          icon: icon,
                          size: 20,
                          style: AppIconStyle.duotone,
                          color: AppleColors.obsidian,
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width Electric Lime primary pill with crisp Obsidian text.
class LimePrimaryButton extends StatelessWidget {
  const LimePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 50,
  });

  final String label;
  final VoidCallback? onPressed;
  final RoamlyIconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onPressed,
      scale: 0.97,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: ShapeDecoration(
          color: AppleColors.lime,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              AppIcon(
                icon: icon!,
                size: 18,
                style: AppIconStyle.duotone,
                color: AppleColors.obsidian,
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: const TextStyle(
                color: AppleColors.obsidian,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RoamlyNavItem {
  const RoamlyNavItem({
    required this.label,
    required this.icon,
    required this.branchIndex,
  });

  final String label;
  final RoamlyIconData icon;
  final int branchIndex;
}

/// Ultra-smooth Icon-Only Floating Obsidian Black Bottom Bar:
/// - Zero text clutter, zero layout reflow on tab switch
/// - Real interruptible SpringSimulation gliding Electric Lime indicator orb
/// - Full screen-reader Semantics + Tooltip accessibility preserved
class ObsidianLimeBottomNav extends StatefulWidget {
  const ObsidianLimeBottomNav({
    super.key,
    required this.items,
    required this.currentBranchIndex,
    required this.onSelectBranch,
  });

  final List<RoamlyNavItem> items;
  final int currentBranchIndex;
  final ValueChanged<int> onSelectBranch;

  @override
  State<ObsidianLimeBottomNav> createState() => _ObsidianLimeBottomNavState();
}

class _ObsidianLimeBottomNavState extends State<ObsidianLimeBottomNav>
    with SingleTickerProviderStateMixin {
  late final AnimationController _indicatorController;

  int get _activeSlot {
    final idx = widget.items
        .indexWhere((item) => item.branchIndex == widget.currentBranchIndex);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    _indicatorController = AnimationController.unbounded(
      vsync: this,
      value: _activeSlot.toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant ObsidianLimeBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentBranchIndex != widget.currentBranchIndex) {
      final target = _activeSlot.toDouble();
      if (RoamlyMotion.reduceMotion(context)) {
        _indicatorController.value = target;
      } else {
        final simulation = SpringSimulation(
          RoamlyMotion.dockSpring,
          _indicatorController.value,
          target,
          _indicatorController.velocity,
        );
        _indicatorController.animateWith(simulation);
      }
    }
  }

  @override
  void dispose() {
    _indicatorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double slotSize = 50;
    const double slotGap = 8;
    final totalInnerWidth =
        widget.items.length * slotSize + (widget.items.length - 1) * slotGap;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(24, 0, 24, 14),
      child: Center(
        heightFactor: 1.0,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: ShapeDecoration(
            color: AppleColors.obsidian,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(999),
              side: BorderSide(
                color: Colors.white.withValues(alpha: 0.11),
                width: 0.8,
              ),
            ),
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 28,
                offset: const Offset(0, 12),
                spreadRadius: -4,
              ),
            ],
          ),
          child: SizedBox(
            width: totalInnerWidth,
            height: slotSize,
            child: Stack(
              children: [
                // Perfect circular dark wells behind every slot
                Row(
                  children: List.generate(widget.items.length, (i) {
                    return Padding(
                      padding: EdgeInsets.only(
                        right: i == widget.items.length - 1 ? 0 : slotGap,
                      ),
                      child: Container(
                        width: slotSize,
                        height: slotSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppleColors.obsidianSoft,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.06),
                            width: 0.7,
                          ),
                        ),
                      ),
                    );
                  }),
                ),

                // Physics-driven Spring-Gliding Perfect Circle Electric Lime Indicator
                AnimatedBuilder(
                  animation: _indicatorController,
                  builder: (context, _) {
                    final offset =
                        _indicatorController.value * (slotSize + slotGap);
                    return Transform.translate(
                      offset: Offset(offset, 0),
                      child: Container(
                        width: slotSize,
                        height: slotSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppleColors.lime,
                          boxShadow: [
                            BoxShadow(
                              color: AppleColors.lime.withValues(alpha: 0.30),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // Interactive Icon-Only Circular Slots
                Row(
                  children: List.generate(widget.items.length, (i) {
                    final item = widget.items[i];
                    final selected =
                        item.branchIndex == widget.currentBranchIndex;
                    return Padding(
                      padding: EdgeInsets.only(
                        right: i == widget.items.length - 1 ? 0 : slotGap,
                      ),
                      child: Semantics(
                        button: true,
                        selected: selected,
                        label: item.label,
                        child: Tooltip(
                          message: item.label,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (!selected) {
                                RoamlyHaptics.selection();
                                widget.onSelectBranch(item.branchIndex);
                              }
                            },
                            child: SizedBox(
                              width: slotSize,
                              height: slotSize,
                              child: Center(
                                child: AnimatedScale(
                                  scale: selected ? 1.08 : 0.98,
                                  duration: RoamlyMotion.fast,
                                  curve: RoamlyMotion.glassSlide,
                                  child: AppIcon(
                                    icon: item.icon,
                                    size: 21,
                                    style: selected
                                        ? AppIconStyle.duotone
                                        : AppIconStyle.regular,
                                    color: selected
                                        ? AppleColors.obsidian
                                        : Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modern Obsidian-Lime Pill Toggle Switch (`52×30px`) with crisp `RoamlyMotion.easeOut` thumb slide.
class RoamlyModernSwitch extends StatelessWidget {
  const RoamlyModernSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);
    final reduced = RoamlyMotion.reduceMotion(context);
    final duration = reduced ? Duration.zero : RoamlyMotion.ui;

    final trackColor = value
        ? (isDark ? AppleColors.lime : AppleColors.obsidian)
        : (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.10));

    final thumbColor = value
        ? (isDark ? AppleColors.obsidian : AppleColors.lime)
        : Colors.white;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        RoamlyHaptics.selection();
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: duration,
        curve: RoamlyMotion.easeOut,
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: trackColor,
          border: Border.all(
            color: value
                ? Colors.transparent
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.04)),
            width: 0.8,
          ),
        ),
        child: AnimatedAlign(
          duration: duration,
          curve: RoamlyMotion.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: thumbColor,
              boxShadow: [
                BoxShadow(
                  color: value
                      ? AppleColors.lime.withValues(alpha: isDark ? 0.15 : 0.35)
                      : Colors.black.withValues(alpha: 0.14),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: value
                ? Center(
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark ? AppleColors.lime : AppleColors.obsidian,
                      ),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// Sleek Pill-in-Pill Segmented Toggle (`borderRadius: 999`) with gliding Obsidian/Lime active pill.
class RoamlySegmentedOption<T> {
  const RoamlySegmentedOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final RoamlyIconData? icon;
}

class RoamlySegmentedToggle<T> extends StatelessWidget {
  const RoamlySegmentedToggle({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<RoamlySegmentedOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = AppleColors.isDark(context);
    final reduced = RoamlyMotion.reduceMotion(context);
    final selectedIdx =
        options.indexWhere((o) => o.value == value).clamp(0, options.length - 1);

    return Container(
      height: 32,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFE7EBF1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Stack(
        children: [
          // Whisper-clean elevated Apple Liquid Glass active thumb
          Positioned.fill(
            child: AnimatedAlign(
              duration: reduced ? Duration.zero : RoamlyMotion.ui,
              curve: RoamlyMotion.easeOut,
              alignment: Alignment(
                options.length <= 1
                    ? 0
                    : -1.0 + (2.0 * selectedIdx / (options.length - 1)),
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1.0 / options.length,
                heightFactor: 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF2B2F3A)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.black.withValues(alpha: 0.04),
                      width: 0.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.28 : 0.07,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: options.map((opt) {
              final active = opt.value == value;
              final fgColor = active
                  ? (isDark ? AppleColors.lime : AppleColors.obsidian)
                  : AppleColors.secondaryLabel(context);
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!active) {
                      RoamlyHaptics.selection();
                      onChanged(opt.value);
                    }
                  },
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (opt.icon != null) ...[
                            AppIcon(
                              icon: opt.icon!,
                              size: 13,
                              style: active
                                  ? AppIconStyle.fill
                                  : AppIconStyle.regular,
                              color: fgColor,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              opt.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    active ? FontWeight.w600 : FontWeight.w500,
                                letterSpacing: -0.1,
                                color: fgColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Unified Apple-Squircle Confirmation Dialog matching Roamly's Porcelain/Obsidian/Lime system.
/// Uses `useRootNavigator: true` and Emil Kowalski's `easeOut` (`scale(0.94->1.0)` + `opacity`, `200ms`).
Future<bool> showRoamlyConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  RoamlyIconData icon = RoamlyIcons.trash,
  bool isDestructive = true,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: Colors.black.withValues(alpha: 0.44),
    transitionDuration: RoamlyMotion.ui,
    pageBuilder: (ctx, _, _) {
      final accent = isDestructive ? AppleColors.coral : AppleColors.obsidian;
      final badgeBg = isDestructive
          ? AppleColors.coral.withValues(alpha: 0.14)
          : AppleColors.lime;
      final textTheme = Theme.of(ctx).textTheme;

      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: EditorialCard(
            borderRadius: 30,
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: badgeBg,
                  ),
                  child: Center(
                    child: AppIcon(
                      icon: icon,
                      size: 25,
                      style: AppIconStyle.duotone,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(height: 1.45),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: ApplePressable(
                        onTap: () => Navigator.of(ctx).pop(false),
                        scale: 0.96,
                        child: Container(
                          height: 46,
                          decoration: ShapeDecoration(
                            color: AppleColors.subtleField(ctx),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              cancelLabel,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ApplePressable(
                        onTap: () => Navigator.of(ctx).pop(true),
                        scale: 0.96,
                        child: Container(
                          height: 46,
                          decoration: ShapeDecoration(
                            color: isDestructive
                                ? AppleColors.coral
                                : AppleColors.lime,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              confirmLabel,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isDestructive
                                    ? Colors.white
                                    : AppleColors.obsidian,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, animation, _, child) {
      final reduced = RoamlyMotion.reduceMotion(ctx);
      final curved = CurvedAnimation(
        parent: animation,
        curve: RoamlyMotion.easeOut,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: reduced ? 1.0 : 0.94,
            end: 1.0,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}
