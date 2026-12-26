import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../auth/presentation/auth_provider.dart';

/// Full-Screen 3-Step Editorial Apple Onboarding with Hero Photography & Interactive Travel DNA.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  String _pace = 'balanced';
  final Set<String> _interests = {'food', 'cafe', 'nature'};

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish({bool goToAuth = true}) async {
    RoamlyHaptics.medium();
    await ref.read(authProvider.notifier).completeOnboarding(
          pace: _pace,
          interests: _interests.toList(),
          currency: 'VND',
        );
    if (!mounted) return;
    if (goToAuth) {
      context.go('/auth');
    } else {
      context.go('/trips');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final slides = [
      (
        asset: 'assets/images/vietnam_resort_hero.jpg',
        badge: isVi ? 'AI LẬP LỊCH TRÌNH' : 'AI ITINERARY',
        title: isVi
            ? 'Tạo lịch trình hoàn hảo\ntrong 10 giây'
            : 'Build your dream trip\nin 10 seconds',
        desc: isVi
            ? 'AI chọn lọc điểm đến thật, ghép cụm đường đi hợp lý và dự toán ngân sách rõ ràng.'
            : 'Verified real places, smart daily clustering, and transparent budget estimates.',
      ),
      (
        asset: 'assets/images/dalat_hero.jpg',
        badge: isVi ? 'BẢN ĐỒ OFFLINE & TRIP HUB' : 'OFFLINE MAPS & HUB',
        title: isVi
            ? 'Bản đồ đường thật &\nQuản lý mọi thứ 1 chạm'
            : 'Real driving routes &\nAll-in-one Trip Hub',
        desc: isVi
            ? 'Tải gói bản đồ vector không cần mạng, xem thời tiết từng ngày, chia tiền nhóm và lưu vé.'
            : 'Offline vector maps, daily weather, group expense split, packing list & booking vault.',
      ),
      (
        asset: 'assets/images/hoian_thumb.jpg',
        badge: isVi ? 'CÁ NHÂN HÓA GU DU LỊCH' : 'YOUR TRAVEL DNA',
        title: isVi
            ? 'Chọn gu du lịch\ncủa riêng bạn'
            : 'Tailor Roamly AI\nto your travel style',
        desc: isVi
            ? 'Chọn nhanh nhịp độ và sở thích để Roamly gợi ý đúng gu ngay từ chuyến đi đầu tiên.'
            : 'Pick your pace and favorite vibes so every recommendation fits you.',
      ),
    ];

    final interestChips = [
      ('food', isVi ? 'Ẩm thực' : 'Food'),
      ('cafe', isVi ? 'Cà phê' : 'Cafes'),
      ('nature', isVi ? 'Thiên nhiên' : 'Nature'),
      ('culture', isVi ? 'Di sản' : 'Culture'),
      ('stay', isVi ? 'Nghỉ dưỡng' : 'Resort'),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1014),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Smooth background hero photo crossfade
            PageView.builder(
              controller: _pageController,
              itemCount: slides.length,
              onPageChanged: (idx) {
                RoamlyHaptics.selection();
                setState(() => _page = idx);
              },
              itemBuilder: (context, idx) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(slides[idx].asset, fit: BoxFit.cover),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.35),
                            Colors.black.withValues(alpha: 0.15),
                            const Color(0xFF0E1014).withValues(alpha: 0.92),
                            const Color(0xFF0E1014),
                          ],
                          stops: const [0.0, 0.35, 0.72, 1.0],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),

            // Top Bar: Roamly Brand + Skip button
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/images/roamly_logo.png',
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 34,
                            height: 34,
                            color: AppleColors.obsidian,
                            child: const Icon(
                              Icons.explore_rounded,
                              color: AppleColors.lime,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      const Text(
                        'Roamly',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const Spacer(),
                      ApplePressable(
                        onTap: () => _finish(goToAuth: false),
                        child: LiquidGlassSurface(
                          borderRadius: 999,
                          blurSigma: 20,
                          isOverMedia: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          child: Text(
                            isVi ? 'Bỏ qua' : 'Skip',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom Frosted Content Card
            Positioned(
              left: 20,
              right: 20,
              bottom: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppleColors.lime,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        slides[_page].badge,
                        style: const TextStyle(
                          color: AppleColors.obsidian,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: RoamlyMotion.ui,
                      switchInCurve: RoamlyMotion.easeOut,
                      child: Column(
                        key: ValueKey('onb-$_page'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slides[_page].title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                              letterSpacing: -0.8,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            slides[_page].desc,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.74),
                              fontSize: 14.5,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Interactive Travel DNA on Slide 3
                    if (_page == 2) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          ('relaxed', isVi ? 'Thong thả' : 'Relaxed'),
                          ('balanced', isVi ? 'Cân bằng' : 'Balanced'),
                          ('packed', isVi ? 'Dày đặc' : 'Packed'),
                        ].map((p) {
                          final active = _pace == p.$1;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ApplePressable(
                                onTap: () => setState(() => _pace = p.$1),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 9),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? AppleColors.lime
                                        : Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      p.$2,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: active
                                            ? AppleColors.obsidian
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: interestChips.map((c) {
                          final active = _interests.contains(c.$1);
                          return ApplePressable(
                            onTap: () {
                              setState(() {
                                if (active && _interests.length > 1) {
                                  _interests.remove(c.$1);
                                } else {
                                  _interests.add(c.$1);
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                c.$2,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: active
                                      ? AppleColors.obsidian
                                      : Colors.white,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: 22),

                    // Progress dots + Next/Start CTA
                    Row(
                      children: [
                        Row(
                          children: List.generate(slides.length, (i) {
                            final active = i == _page;
                            return AnimatedContainer(
                              duration: RoamlyMotion.feedback,
                              curve: RoamlyMotion.easeOut,
                              width: active ? 24 : 7,
                              height: 7,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppleColors.lime
                                    : Colors.white.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            );
                          }),
                        ),
                        const Spacer(),
                        ApplePressable(
                          onTap: () {
                            if (_page < slides.length - 1) {
                              _pageController.nextPage(
                                duration: RoamlyMotion.drawer,
                                curve: RoamlyMotion.easeDrawer,
                              );
                            } else {
                              _finish(goToAuth: true);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppleColors.lime,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _page < slides.length - 1
                                      ? (isVi ? 'Tiếp tục' : 'Next')
                                      : (isVi ? 'Bắt đầu ngay' : 'Get Started'),
                                  style: const TextStyle(
                                    color: AppleColors.obsidian,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const AppIcon(
                                  icon: RoamlyIcons.arrowRight,
                                  size: 15,
                                  style: AppIconStyle.regular,
                                  color: AppleColors.obsidian,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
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
