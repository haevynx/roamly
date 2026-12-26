import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/storage/roamly_local_db.dart';
import '../../auth/presentation/auth_provider.dart';

/// Branded Apple-grade Launch Splash Screen with Roamly App Logo & smooth session routing.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..forward();
    unawaited(_bootAndNavigate());
  }

  Future<void> _bootAndNavigate() async {
    // Hydrate onboarding status & allow brief branded reveal
    final onboardingFlag =
        await RoamlyLocalDb.instance.getKv('onboarding_completed');
    await Future<void>.delayed(const Duration(milliseconds: 950));
    if (!mounted) return;

    // Warm auth provider
    ref.read(authProvider);

    if (onboardingFlag != 'true') {
      context.go('/onboarding');
    } else {
      context.go('/trips');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = RoamlyMotion.reduceMotion(context);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: RoamlyMotion.easeOut,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1014),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Ambient Lime radial halo
            Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppleColors.lime.withValues(alpha: 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: AnimatedBuilder(
                animation: curved,
                builder: (context, child) {
                  final t = curved.value;
                  return Opacity(
                    opacity: t,
                    child: Transform.scale(
                      scale: reduced ? 1.0 : (0.92 + 0.08 * t),
                      child: child,
                    ),
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: ShapeDecoration(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(24),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1,
                          ),
                        ),
                        shadows: [
                          BoxShadow(
                            color: AppleColors.lime.withValues(alpha: 0.22),
                            blurRadius: 34,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipPath(
                        clipper: ShapeBorderClipper(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/roamly_logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: AppleColors.obsidian,
                            child: const Center(
                              child: Icon(
                                Icons.explore_rounded,
                                color: AppleColors.lime,
                                size: 46,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Roamly',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'AI Travel Planner · Offline Maps',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.58),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
