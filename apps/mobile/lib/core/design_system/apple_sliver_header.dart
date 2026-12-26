import 'dart:ui';

import 'package:flutter/material.dart';

import 'roamly_theme.dart';

/// Authentic SwiftUI collapsing Large Title navigation bar with frosted glass blur on scroll.
class AppleSliverNavBar extends StatelessWidget {
  const AppleSliverNavBar({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _AppleNavBarDelegate(
        title: title,
        trailing: trailing,
        topPadding: topPadding,
      ),
    );
  }
}

class _AppleNavBarDelegate extends SliverPersistentHeaderDelegate {
  const _AppleNavBarDelegate({
    required this.title,
    required this.trailing,
    required this.topPadding,
  });

  final String title;
  final Widget? trailing;
  final double topPadding;

  @override
  double get minExtent => topPadding + 48;

  @override
  double get maxExtent => topPadding + 98;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final range = maxExtent - minExtent;
    final t = (shrinkOffset / range).clamp(0.0, 1.0);
    final collapsedOpacity = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    final largeTitleOpacity = (1.0 - t * 1.8).clamp(0.0, 1.0);
    final isDark = AppleColors.isDark(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Frosted Liquid Glass inline bar when collapsed
        if (collapsedOpacity > 0.01)
          ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 24 * collapsedOpacity,
                sigmaY: 24 * collapsedOpacity,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: (isDark ? const Color(0xFF121214) : Colors.white)
                      .withValues(alpha: 0.78 * collapsedOpacity),
                  border: Border(
                    bottom: BorderSide(
                      color: AppleColors.separator(context)
                          .withValues(alpha: collapsedOpacity),
                      width: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          Container(color: AppleColors.groupedBg(context)),

        // Inline collapsed title + trailing control
        Positioned(
          top: topPadding,
          left: 20,
          right: 20,
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: collapsedOpacity,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (trailing != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: trailing!,
                ),
            ],
          ),
        ),

        // Large Title (collapses smoothly as you scroll)
        Positioned(
          left: 20,
          right: 20,
          bottom: 8,
          child: IgnorePointer(
            child: Opacity(
              opacity: largeTitleOpacity,
              child: Transform.translate(
                offset: Offset(0, -10 * t),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant _AppleNavBarDelegate oldDelegate) =>
      oldDelegate.title != title ||
      oldDelegate.topPadding != topPadding ||
      oldDelegate.trailing != trailing;
}
