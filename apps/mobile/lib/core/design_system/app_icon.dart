import 'package:flutter/material.dart';

enum AppIconStyle { regular, fill, duotone }

/// Verified Phosphor icon triplet (Regular + Fill + true two-layer Duotone)
/// storing compile-time const IconData for Flutter 3.44+ icon tree-shaking.
class RoamlyIconData {
  const RoamlyIconData({
    required this.regular,
    required this.fill,
    required this.duotonePrimary,
    required this.duotoneSecondary,
  });

  final IconData regular;
  final IconData fill;
  final IconData duotonePrimary;
  final IconData duotoneSecondary;
}

/// Crisp Phosphor icon widget supporting Regular, Fill, and two-tone Duotone depth.
class AppIcon extends StatelessWidget {
  const AppIcon({
    super.key,
    required this.icon,
    this.size = 20,
    this.color,
    this.style = AppIconStyle.duotone,
    this.duotoneOpacity = 0.22,
  });

  final RoamlyIconData icon;
  final double size;
  final Color? color;
  final AppIconStyle style;
  final double duotoneOpacity;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? Theme.of(context).colorScheme.onSurface;
    return switch (style) {
      AppIconStyle.regular => Icon(icon.regular, size: size, color: resolved),
      AppIconStyle.fill => Icon(icon.fill, size: size, color: resolved),
      AppIconStyle.duotone => SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon.duotoneSecondary,
                size: size,
                color: resolved.withValues(alpha: duotoneOpacity),
              ),
              Icon(
                icon.duotonePrimary,
                size: size,
                color: resolved,
              ),
            ],
          ),
        ),
    };
  }
}

/// Complete verified Phosphor icon catalog for Roamly.
abstract final class RoamlyIcons {
  static const _r = 'PhosphorRegular';
  static const _f = 'PhosphorFill';
  static const _d = 'PhosphorDuotone';

  static const home = RoamlyIconData(
    regular: IconData(0xe2c2, fontFamily: _r),
    fill: IconData(0xe2c2, fontFamily: _f),
    duotonePrimary: IconData(0xe2c3, fontFamily: _d),
    duotoneSecondary: IconData(0xe2c2, fontFamily: _d),
  );
  static const compass = RoamlyIconData(
    regular: IconData(0xe1c8, fontFamily: _r),
    fill: IconData(0xe1c8, fontFamily: _f),
    duotonePrimary: IconData(0xe1c9, fontFamily: _d),
    duotoneSecondary: IconData(0xe1c8, fontFamily: _d),
  );
  static const sparkle = RoamlyIconData(
    regular: IconData(0xe6a2, fontFamily: _r),
    fill: IconData(0xe6a2, fontFamily: _f),
    duotonePrimary: IconData(0xe6a3, fontFamily: _d),
    duotoneSecondary: IconData(0xe6a2, fontFamily: _d),
  );
  static const magicWand = RoamlyIconData(
    regular: IconData(0xe6b6, fontFamily: _r),
    fill: IconData(0xe6b6, fontFamily: _f),
    duotonePrimary: IconData(0xe6b7, fontFamily: _d),
    duotoneSecondary: IconData(0xe6b6, fontFamily: _d),
  );
  static const map = RoamlyIconData(
    regular: IconData(0xe31a, fontFamily: _r),
    fill: IconData(0xe31a, fontFamily: _f),
    duotonePrimary: IconData(0xe31b, fontFamily: _d),
    duotoneSecondary: IconData(0xe31a, fontFamily: _d),
  );
  static const location = RoamlyIconData(
    regular: IconData(0xe316, fontFamily: _r),
    fill: IconData(0xe316, fontFamily: _f),
    duotonePrimary: IconData(0xe317, fontFamily: _d),
    duotoneSecondary: IconData(0xe316, fontFamily: _d),
  );
  static const search = RoamlyIconData(
    regular: IconData(0xe30c, fontFamily: _r),
    fill: IconData(0xe30c, fontFamily: _f),
    duotonePrimary: IconData(0xe30d, fontFamily: _d),
    duotoneSecondary: IconData(0xe30c, fontFamily: _d),
  );
  static const filter = RoamlyIconData(
    regular: IconData(0xe434, fontFamily: _r),
    fill: IconData(0xe434, fontFamily: _f),
    duotonePrimary: IconData(0xe435, fontFamily: _d),
    duotoneSecondary: IconData(0xe434, fontFamily: _d),
  );
  static const mic = RoamlyIconData(
    regular: IconData(0xe326, fontFamily: _r),
    fill: IconData(0xe326, fontFamily: _f),
    duotonePrimary: IconData(0xe327, fontFamily: _d),
    duotoneSecondary: IconData(0xe326, fontFamily: _d),
  );
  static const heart = RoamlyIconData(
    regular: IconData(0xe2a8, fontFamily: _r),
    fill: IconData(0xe2a8, fontFamily: _f),
    duotonePrimary: IconData(0xe2a9, fontFamily: _d),
    duotoneSecondary: IconData(0xe2a8, fontFamily: _d),
  );
  static const star = RoamlyIconData(
    regular: IconData(0xe46a, fontFamily: _r),
    fill: IconData(0xe46a, fontFamily: _f),
    duotonePrimary: IconData(0xe46b, fontFamily: _d),
    duotoneSecondary: IconData(0xe46a, fontFamily: _d),
  );
  static const calendar = RoamlyIconData(
    regular: IconData(0xe10a, fontFamily: _r),
    fill: IconData(0xe10a, fontFamily: _f),
    duotonePrimary: IconData(0xe10b, fontFamily: _d),
    duotoneSecondary: IconData(0xe10a, fontFamily: _d),
  );
  static const clock = RoamlyIconData(
    regular: IconData(0xe19a, fontFamily: _r),
    fill: IconData(0xe19a, fontFamily: _f),
    duotonePrimary: IconData(0xe19b, fontFamily: _d),
    duotoneSecondary: IconData(0xe19a, fontFamily: _d),
  );
  static const wallet = RoamlyIconData(
    regular: IconData(0xe68a, fontFamily: _r),
    fill: IconData(0xe68a, fontFamily: _f),
    duotonePrimary: IconData(0xe68b, fontFamily: _d),
    duotoneSecondary: IconData(0xe68a, fontFamily: _d),
  );
  static const download = RoamlyIconData(
    regular: IconData(0xe1ac, fontFamily: _r),
    fill: IconData(0xe1ac, fontFamily: _f),
    duotonePrimary: IconData(0xe1ad, fontFamily: _d),
    duotoneSecondary: IconData(0xe1ac, fontFamily: _d),
  );
  static const check = RoamlyIconData(
    regular: IconData(0xe184, fontFamily: _r),
    fill: IconData(0xe184, fontFamily: _f),
    duotonePrimary: IconData(0xe185, fontFamily: _d),
    duotoneSecondary: IconData(0xe184, fontFamily: _d),
  );
  static const arrowRight = RoamlyIconData(
    regular: IconData(0xe13a, fontFamily: _r),
    fill: IconData(0xe13a, fontFamily: _f),
    duotonePrimary: IconData(0xe13b, fontFamily: _d),
    duotoneSecondary: IconData(0xe13a, fontFamily: _d),
  );
  static const arrowLeft = RoamlyIconData(
    regular: IconData(0xe138, fontFamily: _r),
    fill: IconData(0xe138, fontFamily: _f),
    duotonePrimary: IconData(0xe139, fontFamily: _d),
    duotoneSecondary: IconData(0xe138, fontFamily: _d),
  );
  static const plus = RoamlyIconData(
    regular: IconData(0xe3d4, fontFamily: _r),
    fill: IconData(0xe3d4, fontFamily: _f),
    duotonePrimary: IconData(0xe3d4, fontFamily: _r),
    duotoneSecondary: IconData(0xe3d4, fontFamily: _r),
  );
  static const layers = RoamlyIconData(
    regular: IconData(0xe466, fontFamily: _r),
    fill: IconData(0xe466, fontFamily: _f),
    duotonePrimary: IconData(0xe467, fontFamily: _d),
    duotoneSecondary: IconData(0xe466, fontFamily: _d),
  );
  static const shield = RoamlyIconData(
    regular: IconData(0xe40c, fontFamily: _r),
    fill: IconData(0xe40c, fontFamily: _f),
    duotonePrimary: IconData(0xe40f, fontFamily: _d),
    duotoneSecondary: IconData(0xe40c, fontFamily: _d),
  );
  static const trash = RoamlyIconData(
    regular: IconData(0xe4a6, fontFamily: _r),
    fill: IconData(0xe4a6, fontFamily: _f),
    duotonePrimary: IconData(0xe4a7, fontFamily: _d),
    duotoneSecondary: IconData(0xe4a6, fontFamily: _d),
  );
  static const crown = RoamlyIconData(
    regular: IconData(0xe614, fontFamily: _r),
    fill: IconData(0xe614, fontFamily: _f),
    duotonePrimary: IconData(0xe615, fontFamily: _d),
    duotoneSecondary: IconData(0xe614, fontFamily: _d),
  );
  static const island = RoamlyIconData(
    regular: IconData(0xee06, fontFamily: _r),
    fill: IconData(0xee06, fontFamily: _f),
    duotonePrimary: IconData(0xee07, fontFamily: _d),
    duotoneSecondary: IconData(0xee06, fontFamily: _d),
  );
  static const mountain = RoamlyIconData(
    regular: IconData(0xe7ae, fontFamily: _r),
    fill: IconData(0xe7ae, fontFamily: _f),
    duotonePrimary: IconData(0xe7af, fontFamily: _d),
    duotoneSecondary: IconData(0xe7ae, fontFamily: _d),
  );
  static const food = RoamlyIconData(
    regular: IconData(0xe262, fontFamily: _r),
    fill: IconData(0xe262, fontFamily: _f),
    duotonePrimary: IconData(0xe263, fontFamily: _d),
    duotoneSecondary: IconData(0xe262, fontFamily: _d),
  );
  static const cafe = RoamlyIconData(
    regular: IconData(0xe1c2, fontFamily: _r),
    fill: IconData(0xe1c2, fontFamily: _f),
    duotonePrimary: IconData(0xe1c3, fontFamily: _d),
    duotoneSecondary: IconData(0xe1c2, fontFamily: _d),
  );
  static const camera = RoamlyIconData(
    regular: IconData(0xe10e, fontFamily: _r),
    fill: IconData(0xe10e, fontFamily: _f),
    duotonePrimary: IconData(0xe10f, fontFamily: _d),
    duotoneSecondary: IconData(0xe10e, fontFamily: _d),
  );
  static const hotel = RoamlyIconData(
    regular: IconData(0xe102, fontFamily: _r),
    fill: IconData(0xe102, fontFamily: _f),
    duotonePrimary: IconData(0xe105, fontFamily: _d),
    duotoneSecondary: IconData(0xe102, fontFamily: _d),
  );
  static const airplane = RoamlyIconData(
    regular: IconData(0xe5d6, fontFamily: _r),
    fill: IconData(0xe5d6, fontFamily: _f),
    duotonePrimary: IconData(0xe5d7, fontFamily: _d),
    duotoneSecondary: IconData(0xe5d6, fontFamily: _d),
  );
  static const car = RoamlyIconData(
    regular: IconData(0xe112, fontFamily: _r),
    fill: IconData(0xe112, fontFamily: _f),
    duotonePrimary: IconData(0xe113, fontFamily: _d),
    duotoneSecondary: IconData(0xe112, fontFamily: _d),
  );
  static const bed = RoamlyIconData(
    regular: IconData(0xe0cc, fontFamily: _r),
    fill: IconData(0xe0cc, fontFamily: _f),
    duotonePrimary: IconData(0xe0cd, fontFamily: _d),
    duotoneSecondary: IconData(0xe0cc, fontFamily: _d),
  );
  static const sun = RoamlyIconData(
    regular: IconData(0xe472, fontFamily: _r),
    fill: IconData(0xe472, fontFamily: _f),
    duotonePrimary: IconData(0xe473, fontFamily: _d),
    duotoneSecondary: IconData(0xe472, fontFamily: _d),
  );
  static const moon = RoamlyIconData(
    regular: IconData(0xe330, fontFamily: _r),
    fill: IconData(0xe330, fontFamily: _f),
    duotonePrimary: IconData(0xe331, fontFamily: _d),
    duotoneSecondary: IconData(0xe330, fontFamily: _d),
  );
  static const user = RoamlyIconData(
    regular: IconData(0xe4c2, fontFamily: _r),
    fill: IconData(0xe4c2, fontFamily: _f),
    duotonePrimary: IconData(0xe4c3, fontFamily: _d),
    duotoneSecondary: IconData(0xe4c2, fontFamily: _d),
  );
  static const users = RoamlyIconData(
    regular: IconData(0xe4d6, fontFamily: _r),
    fill: IconData(0xe4d6, fontFamily: _f),
    duotonePrimary: IconData(0xe4d7, fontFamily: _d),
    duotoneSecondary: IconData(0xe4d6, fontFamily: _d),
  );
  static const settings = RoamlyIconData(
    regular: IconData(0xe272, fontFamily: _r),
    fill: IconData(0xe272, fontFamily: _f),
    duotonePrimary: IconData(0xe273, fontFamily: _d),
    duotoneSecondary: IconData(0xe272, fontFamily: _d),
  );
}
