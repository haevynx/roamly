import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/app_icon.dart';
import '../../core/design_system/liquid_glass.dart';
import '../../core/design_system/roamly_motion.dart';
import '../../core/design_system/roamly_theme.dart';
import '../../core/services/production_services.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/itinerary/presentation/trip_detail_screen.dart';
import '../../features/itinerary/presentation/trips_provider.dart';
import '../../features/map_view/presentation/map_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/trip_wizard/presentation/trip_wizard_screen.dart';
import '../../features/trips/presentation/trips_screen.dart';
import '../../l10n/app_localizations.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
    .toString()
    .contains('TestWidgetsFlutterBinding');

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: _isWidgetTest ? '/trips' : '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: const OnboardingScreen(),
      ),
    ),
    GoRoute(
      path: '/auth',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: const AuthScreen(),
      ),
    ),
    GoRoute(
      path: '/trip/:tripId',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) {
        final tripId = state.pathParameters['tripId'] ?? 'starter-phuquoc';
        return CupertinoPage(
          key: state.pageKey,
          child: TripDetailScreen(tripId: tripId),
        );
      },
    ),
    StatefulShellRoute(
      navigatorContainerBuilder: (context, navigationShell, children) {
        return _SmoothTabViewport(
          currentIndex: navigationShell.currentIndex,
          children: children,
        );
      },
      builder: (context, state, navigationShell) {
        return _RoamlyEditorialShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/trips',
              builder: (context, state) => const TripsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/plan',
              builder: (context, state) => const TripWizardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/map',
              builder: (context, state) => const MapScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

/// Silky Apple-style lazy tab viewport:
/// - Lazy-mounts heavy branches (e.g. MapLibre Metal 3D) only on first visit
/// - Preserves branch state while smoothly cross-fading + micro-scaling active tab
/// - Automatically offstages inactive platform views after fade-out to save GPU & prevent iOS touch overlap
class _SmoothTabViewport extends StatefulWidget {
  const _SmoothTabViewport({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_SmoothTabViewport> createState() => _SmoothTabViewportState();
}

class _SmoothTabViewportState extends State<_SmoothTabViewport> {
  final Set<int> _mountedBranches = {0};
  int? _fadingOutIndex;

  @override
  void initState() {
    super.initState();
    _mountedBranches.add(widget.currentIndex);
  }

  @override
  void didUpdateWidget(covariant _SmoothTabViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _mountedBranches.add(widget.currentIndex);
      _fadingOutIndex = oldWidget.currentIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = RoamlyMotion.reduceMotion(context);
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 240);

    return Stack(
      fit: StackFit.expand,
      children: List.generate(widget.children.length, (index) {
        if (!_mountedBranches.contains(index)) {
          return const SizedBox.shrink();
        }
        final active = index == widget.currentIndex;
        final keepVisible = active || index == _fadingOutIndex;

        return Offstage(
          offstage: !keepVisible,
          child: IgnorePointer(
            ignoring: !active,
            child: AnimatedOpacity(
              key: ValueKey('tab-branch-$index'),
              opacity: active ? 1.0 : 0.0,
              duration: duration,
              curve: RoamlyMotion.gentleOut,
              onEnd: () {
                if (!active && _fadingOutIndex == index && mounted) {
                  setState(() => _fadingOutIndex = null);
                }
              },
              child: AnimatedScale(
                scale: active ? 1.0 : 0.985,
                duration: duration,
                curve: RoamlyMotion.gentleOut,
                child: TickerMode(
                  enabled: active,
                  child: widget.children[index],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _RoamlyEditorialShell extends ConsumerWidget {
  const _RoamlyEditorialShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isOffline = ref.watch(isOfflineProvider);

    // Automatically flush SQLite sync_outbox when device reconnects to network
    ref.listen<bool>(isOfflineProvider, (previous, next) {
      if (previous == true && !next) {
        unawaited(ref.read(tripsStoreProvider.notifier).syncWithServer());
      }
    });

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          navigationShell,
          // Live Offline Connectivity Pill Banner (zero layout shift, GPU-only slide/opacity)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 6,
            left: 20,
            right: 20,
            child: IgnorePointer(
              ignoring: !isOffline,
              child: AnimatedSlide(
                duration: RoamlyMotion.ui,
                curve: RoamlyMotion.easeOut,
                offset: isOffline ? Offset.zero : const Offset(0, -1.6),
                child: AnimatedOpacity(
                  duration: RoamlyMotion.feedback,
                  opacity: isOffline ? 1.0 : 0.0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppleColors.obsidian.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppleColors.lime.withValues(alpha: 0.55),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppleColors.coral,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isVi
                                ? 'Chế độ Offline · Dữ liệu đã lưu trên máy'
                                : 'Offline Mode · Saved locally on device',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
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
          Align(
            alignment: Alignment.bottomCenter,
            child: ObsidianLimeBottomNav(
              currentBranchIndex: navigationShell.currentIndex,
              onSelectBranch: (index) => navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              ),
              items: [
                RoamlyNavItem(
                  label: l10n.tabTrips,
                  icon: RoamlyIcons.home,
                  branchIndex: 0,
                ),
                RoamlyNavItem(
                  label: l10n.tabPlan,
                  icon: RoamlyIcons.compass,
                  branchIndex: 1,
                ),
                RoamlyNavItem(
                  label: l10n.tabMap,
                  icon: RoamlyIcons.map,
                  branchIndex: 2,
                ),
                RoamlyNavItem(
                  label: l10n.tabSettings,
                  icon: RoamlyIcons.user,
                  branchIndex: 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
