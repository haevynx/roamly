import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../itinerary/presentation/trips_provider.dart';
import 'auth_provider.dart';

/// Full-Screen Dedicated Auth Screen (Apple Sign-In, Google Sign-In, Email OTP + Guest Mode).
/// Zero bottom-dock occlusion; works both from first launch and from Settings.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _otpSent = false;
  String? _devOtpHint;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) return;
    RoamlyHaptics.medium();
    try {
      final res = await ref.read(authProvider.notifier).requestOtp(email);
      if (mounted) {
        setState(() {
          _otpSent = true;
          _devOtpHint = res.devOtpCode;
          if (res.devOtpCode != null) {
            _otpCtrl.text = res.devOtpCode!;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _verifyOtp() async {
    RoamlyHaptics.medium();
    try {
      await ref.read(authProvider.notifier).verifyOtp(
            email: _emailCtrl.text.trim(),
            code: _otpCtrl.text.trim(),
            fullName: _nameCtrl.text.trim(),
          );
      await ref.read(tripsStoreProvider.notifier).syncWithServer();
      if (mounted) context.go('/trips');
    } catch (_) {}
  }

  Future<void> _oauth(String provider) async {
    RoamlyHaptics.medium();
    try {
      await ref.read(authProvider.notifier).loginWithOAuth(
            provider: provider,
            fullName: provider == 'apple' ? 'Aurora Apple' : 'Aurora Google',
            email: provider == 'apple'
                ? 'aurora.apple@roamly.app'
                : 'aurora.google@roamly.app',
          );
      await ref.read(tripsStoreProvider.notifier).syncWithServer();
      if (mounted) context.go('/trips');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final auth = ref.watch(authProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AtmosphericHeaderBackdrop(height: 360),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (context.canPop())
                        CircleIconButton(
                          icon: RoamlyIcons.arrowLeft,
                          size: 40,
                          iconSize: 18,
                          onTap: () => context.pop(),
                        ),
                      const Spacer(),
                      ApplePressable(
                        onTap: () => context.go('/trips'),
                        child: Text(
                          isVi ? 'Để sau' : 'Skip for now',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppleColors.secondaryLabel(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Brand Logo + Headline
                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 74,
                          height: 74,
                          decoration: ShapeDecoration(
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            shadows: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 22,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ClipPath(
                            clipper: ShapeBorderClipper(
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: Image.asset(
                              'assets/images/roamly_logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: AppleColors.obsidian,
                                child: const Icon(
                                  Icons.explore_rounded,
                                  color: AppleColors.lime,
                                  size: 38,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isVi
                              ? 'Chào mừng đến với Roamly'
                              : 'Welcome to Roamly',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isVi
                              ? 'Đăng nhập để đồng bộ lịch trình AI, bản đồ Offline và chi tiêu trên mọi thiết bị.'
                              : 'Sign in to sync AI itineraries, offline maps, and expenses across devices.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  EditorialCard(
                    borderRadius: 28,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Apple Sign-In
                        ApplePressable(
                          onTap: auth.isLoading ? null : () => _oauth('apple'),
                          child: Container(
                            width: double.infinity,
                            height: 50,
                            decoration: ShapeDecoration(
                              color: AppleColors.obsidian,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.apple,
                                  color: Colors.white,
                                  size: 21,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isVi
                                      ? 'Tiếp tục với Apple'
                                      : 'Continue with Apple',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Google Sign-In
                        ApplePressable(
                          onTap: auth.isLoading ? null : () => _oauth('google'),
                          child: Container(
                            width: double.infinity,
                            height: 50,
                            decoration: ShapeDecoration(
                              color: AppleColors.subtleField(context),
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(
                                  icon: RoamlyIcons.user,
                                  size: 18,
                                  style: AppIconStyle.duotone,
                                  color: AppleColors.label(context),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isVi
                                      ? 'Tiếp tục với Google'
                                      : 'Continue with Google',
                                  style: TextStyle(
                                    color: AppleColors.label(context),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Expanded(
                              child: AppleHairlineDivider(indent: 0),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                isVi ? 'hoặc Email OTP' : 'or Email OTP',
                                style: textTheme.labelSmall,
                              ),
                            ),
                            const Expanded(
                              child: AppleHairlineDivider(indent: 0),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            hintText: 'email@example.com',
                            filled: true,
                            fillColor: AppleColors.subtleField(context),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),

                        if (_otpSent) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _nameCtrl,
                            decoration: InputDecoration(
                              hintText: isVi
                                  ? 'Tên hiển thị của bạn'
                                  : 'Your display name',
                              filled: true,
                              fillColor: AppleColors.subtleField(context),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _otpCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: isVi
                                  ? 'Nhập mã OTP 6 số'
                                  : 'Enter 6-digit OTP',
                              filled: true,
                              fillColor: AppleColors.subtleField(context),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          if (_devOtpHint != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              isVi
                                  ? 'Mã xác thực đã tự điền: $_devOtpHint'
                                  : 'Verification code auto-filled: $_devOtpHint',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppleColors.green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],

                        if (auth.errorMessage != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            auth.errorMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppleColors.coral,
                            ),
                          ),
                        ],

                        const SizedBox(height: 16),
                        LimePrimaryButton(
                          icon: RoamlyIcons.check,
                          label: _otpSent
                              ? (isVi
                                  ? 'Xác nhận & Đăng nhập'
                                  : 'Verify & Sign In')
                              : (isVi
                                  ? 'Gửi mã OTP qua Email'
                                  : 'Send Email OTP'),
                          onPressed: auth.isLoading
                              ? null
                              : (_otpSent ? _verifyOtp : _sendOtp),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => context.go('/trips'),
                      child: Text(
                        isVi
                            ? 'Khám phá trước không cần đăng nhập →'
                            : 'Explore as guest first →',
                        style: textTheme.labelMedium?.copyWith(
                          color: AppleColors.label(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
