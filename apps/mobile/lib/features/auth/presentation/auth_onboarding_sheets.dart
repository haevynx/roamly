import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/services/currency_service.dart';
import '../../itinerary/presentation/trips_provider.dart';
import 'auth_provider.dart';

Future<void> showAuthSheet(BuildContext context, {required bool isVi}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AuthModalBody(isVi: isVi),
  );
}

class _AuthModalBody extends ConsumerStatefulWidget {
  const _AuthModalBody({required this.isVi});
  final bool isVi;

  @override
  ConsumerState<_AuthModalBody> createState() => _AuthModalBodyState();
}

class _AuthModalBodyState extends ConsumerState<_AuthModalBody> {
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
      if (mounted) Navigator.of(context).pop();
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
      if (mounted) Navigator.of(context).pop();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final auth = ref.watch(authProvider);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: EditorialCard(
        borderRadius: 30,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppleColors.tertiaryLabel(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Text(
                isVi ? 'Đăng nhập & Đồng bộ Đám mây' : 'Sign in & Cloud Sync',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                isVi
                    ? 'Đồng bộ lịch trình, chi tiêu, vé và gói Roamly Pro trên mọi thiết bị.'
                    : 'Sync trips, expenses, bookings, and Roamly Pro across devices.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 16),

              // Sign in with Apple
              ApplePressable(
                onTap: auth.isLoading ? null : () => _oauth('apple'),
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: ShapeDecoration(
                    color: AppleColors.obsidian,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.apple, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        isVi ? 'Tiếp tục với Apple' : 'Continue with Apple',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Sign in with Google
              ApplePressable(
                onTap: auth.isLoading ? null : () => _oauth('google'),
                child: Container(
                  width: double.infinity,
                  height: 48,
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
                        isVi ? 'Tiếp tục với Google' : 'Continue with Google',
                        style: TextStyle(
                          color: AppleColors.label(context),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(child: AppleHairlineDivider(indent: 0)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      isVi ? 'hoặc Email OTP' : 'or Email OTP',
                      style: textTheme.labelSmall,
                    ),
                  ),
                  const Expanded(child: AppleHairlineDivider(indent: 0)),
                ],
              ),
              const SizedBox(height: 12),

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
                    hintText: isVi ? 'Tên hiển thị của bạn' : 'Your display name',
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
                    hintText: isVi ? 'Nhập mã OTP 6 số' : 'Enter 6-digit OTP',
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

              const SizedBox(height: 14),
              LimePrimaryButton(
                icon: RoamlyIcons.check,
                label: _otpSent
                    ? (isVi ? 'Xác nhận & Đăng nhập' : 'Verify & Sign In')
                    : (isVi ? 'Gửi mã OTP qua Email' : 'Send Email OTP'),
                onPressed: auth.isLoading
                    ? null
                    : (_otpSent ? _verifyOtp : _sendOtp),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showTravelStyleOnboardingSheet(
  BuildContext context, {
  required bool isVi,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TravelStyleSheet(isVi: isVi),
  );
}

class _TravelStyleSheet extends ConsumerStatefulWidget {
  const _TravelStyleSheet({required this.isVi});
  final bool isVi;

  @override
  ConsumerState<_TravelStyleSheet> createState() => _TravelStyleSheetState();
}

class _TravelStyleSheetState extends ConsumerState<_TravelStyleSheet> {
  String _pace = 'balanced';
  String _currency = 'VND';
  final Set<String> _interests = {'food', 'cafe', 'nature'};

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final textTheme = Theme.of(context).textTheme;
    final interestList = [
      ('food', isVi ? 'Ẩm thực địa phương' : 'Local Food'),
      ('cafe', isVi ? 'Cà phê view đẹp' : 'Scenic Cafes'),
      ('nature', isVi ? 'Thiên nhiên & Biển' : 'Nature & Beach'),
      ('culture', isVi ? 'Văn hóa & Di sản' : 'Culture & Heritage'),
      ('stay', isVi ? 'Resort nghỉ dưỡng' : 'Luxury Stays'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      child: EditorialCard(
        borderRadius: 30,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppleColors.tertiaryLabel(context),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Text(
              isVi ? 'Cá nhân hóa gu du lịch AI' : 'Personalize Your Travel DNA',
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              isVi
                  ? 'Roamly AI sẽ tự động ưu tiên quán ăn, nhịp độ và ngân sách hợp gu bạn nhất.'
                  : 'Roamly AI will tailor routes, pace, and recommendations to your style.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              isVi ? 'Nhịp độ chuyến đi' : 'Default Pace',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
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
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: ShapeDecoration(
                          color: active
                              ? AppleColors.obsidian
                              : AppleColors.subtleField(context),
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            p.$2,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: active
                                  ? AppleColors.lime
                                  : AppleColors.label(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              isVi ? 'Sở thích ưu tiên' : 'Favorite Interests',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: interestList.map((item) {
                final active = _interests.contains(item.$1);
                return ApplePressable(
                  onTap: () {
                    setState(() {
                      if (active && _interests.length > 1) {
                        _interests.remove(item.$1);
                      } else {
                        _interests.add(item.$1);
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? AppleColors.lime
                          : AppleColors.subtleField(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      item.$2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: active
                            ? AppleColors.obsidian
                            : AppleColors.label(context),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  isVi ? 'Tiền tệ mặc định' : 'Currency',
                  style: textTheme.titleSmall,
                ),
                const Spacer(),
                ...['VND', 'USD'].map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ApplePressable(
                      onTap: () => setState(() => _currency = c),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _currency == c
                              ? AppleColors.obsidian
                              : AppleColors.subtleField(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          c,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _currency == c
                                ? AppleColors.lime
                                : AppleColors.label(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ObsidianLimeCtaButton(
              icon: RoamlyIcons.sparkle,
              label: isVi ? 'Lưu gu du lịch của tôi' : 'Save My Travel Style',
              onPressed: () async {
                RoamlyHaptics.medium();
                await ref.read(currencyProvider.notifier).setCurrency(_currency);
                await ref.read(authProvider.notifier).completeOnboarding(
                      pace: _pace,
                      interests: _interests.toList(),
                      currency: _currency,
                    );
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showProPaywallSheet(BuildContext context, {required bool isVi}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final auth = ref.watch(authProvider);
        final perks = isVi
            ? const [
                'Tạo lịch trình AI không giới hạn (tối đa 14 ngày/chuyến)',
                'Chat AI Co-pilot chỉnh sửa toàn bộ ngày & tối ưu cung đường',
                'Tải không giới hạn gói bản đồ Offline .pmtiles toàn cầu',
                'Đồng bộ Chi tiêu, Checklist & Kho Vé đa thiết bị',
              ]
            : const [
                'Unlimited AI itinerary generations (up to 14 days/trip)',
                'Full Conversational AI Co-pilot & smart route optimization',
                'Unlimited Offline .pmtiles city vector maps worldwide',
                'Cloud sync for Budget Split, Packing & Booking Vault',
              ];

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
            decoration: ShapeDecoration(
              color: AppleColors.obsidian,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(32),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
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
                      child: const Text(
                        'ROAMLY PRO',
                        style: TextStyle(
                          color: AppleColors.obsidian,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      isVi ? '79.000 ₫ / tháng' : '\$4.99 / mo',
                      style: const TextStyle(
                        color: AppleColors.lime,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  isVi
                      ? 'Mở khóa trọn bộ Trợ lý Du lịch AI'
                      : 'Unlock Full AI Travel Co-pilot',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 14),
                ...perks.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppIcon(
                          icon: RoamlyIcons.check,
                          size: 16,
                          style: AppIconStyle.fill,
                          color: AppleColors.lime,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            p,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                LimePrimaryButton(
                  icon: RoamlyIcons.crown,
                  label: auth.entitlement.isPro
                      ? (isVi ? 'Đang kích hoạt Roamly Pro ✓' : 'Roamly Pro Active ✓')
                      : (isVi
                          ? 'Kích hoạt 7 ngày dùng thử miễn phí'
                          : 'Start 7-Day Free Trial'),
                  onPressed: auth.entitlement.isPro || auth.isLoading
                      ? null
                      : () async {
                          RoamlyHaptics.medium();
                          await ref
                              .read(authProvider.notifier)
                              .activateProTrial();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: auth.isLoading
                        ? null
                        : () async {
                            RoamlyHaptics.selection();
                            final restored = await ref
                                .read(authProvider.notifier)
                                .restorePurchases();
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  content: Text(
                                    restored
                                        ? (isVi
                                            ? 'Đã khôi phục gói Roamly Pro thành công!'
                                            : 'Roamly Pro restored successfully!')
                                        : (isVi
                                            ? 'Không tìm thấy giao dịch Roamly Pro nào trước đây.'
                                            : 'No previous Roamly Pro purchase found.'),
                                  ),
                                ),
                              );
                            }
                          },
                    child: Text(
                      isVi ? 'Khôi phục gói mua' : 'Restore Purchases',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => showLegalDocumentSheet(
                        ctx,
                        isPrivacy: true,
                        isVi: isVi,
                      ),
                      child: Text(
                        isVi ? 'Chính sách bảo mật' : 'Privacy Policy',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.62),
                          fontSize: 11.5,
                          decoration: TextDecoration.underline,
                          decorationColor: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '·',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => showLegalDocumentSheet(
                        ctx,
                        isPrivacy: false,
                        isVi: isVi,
                      ),
                      child: Text(
                        isVi ? 'Điều khoản sử dụng' : 'Terms of Service',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.62),
                          fontSize: 11.5,
                          decoration: TextDecoration.underline,
                          decorationColor: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    isVi
                        ? 'Tự động gia hạn trừ khi hủy trước 24h trong Cài đặt App Store'
                        : 'Auto-renews unless canceled 24h prior in App Store Settings',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.44),
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showLegalDocumentSheet(
  BuildContext context, {
  required bool isPrivacy,
  required bool isVi,
}) {
  final title = isPrivacy
      ? (isVi ? 'Chính sách bảo mật' : 'Privacy Policy')
      : (isVi ? 'Điều khoản sử dụng' : 'Terms of Service');
  final body = isPrivacy
      ? (isVi
          ? '1. Dữ liệu chúng tôi lưu trữ\nRoamly chỉ lưu trữ thông tin tài khoản (email, tên hiển thị), lịch trình chuyến đi, chi tiêu, hành lý và vé đặt chỗ bạn tự tạo nhằm đồng bộ an toàn giữa các thiết bị.\n\n2. Vị trí & Bản đồ Offline\nQuyền vị trí chỉ được dùng khi bạn mở tab Bản đồ để định vị điểm đến gần bạn. Dữ liệu bản đồ Offline được lưu cục bộ ngay trên thiết bị.\n\n3. Quyền kiểm soát & Xóa dữ liệu\nBạn có thể xóa toàn bộ tài khoản và dữ liệu vĩnh viễn bất cứ lúc nào ngay trong mục Cài đặt > Xóa tài khoản.'
          : '1. Data We Store\nRoamly stores only your account info (email, display name) and the trips, expenses, packing lists, and bookings you create to sync securely across your devices.\n\n2. Location & Offline Maps\nLocation access is used solely while viewing the Map tab to show nearby stops. Downloaded offline maps remain stored locally on your device.\n\n3. Data Control & Account Deletion\nYou can permanently delete your account and all associated data anytime in Settings > Delete Account.')
      : (isVi
          ? '1. Sử dụng dịch vụ\nRoamly cung cấp công cụ lập kế hoạch du lịch hỗ trợ bởi AI. Lịch trình, giờ mở cửa và chi phí mang tính tham khảo; vui lòng xác nhận lại với nhà cung cấp địa phương trước khi khởi hành.\n\n2. Gói đăng ký Roamly Pro\nGói Pro được thanh toán qua Apple App Store / Google Play và tự động gia hạn nếu không tắt trước ít nhất 24 giờ trước khi kết thúc chu kỳ hiện tại.\n\n3. Hoàn tiền & Khôi phục\nBạn có thể quản lý, hủy gói hoặc khôi phục giao dịch đã mua bất cứ lúc nào trong phần Cài đặt tài khoản.'
          : '1. Use of Service\nRoamly provides AI-assisted travel planning tools. Suggested schedules, hours, and cost estimates are for planning convenience; please verify critical bookings directly with providers.\n\n2. Roamly Pro Subscription\nSubscriptions are billed via Apple App Store / Google Play and auto-renew unless canceled at least 24 hours before the end of the current period.\n\n3. Manage & Restore\nYou can manage subscriptions or restore previous purchases anytime in Settings.');

  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      child: EditorialCard(
        borderRadius: 30,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppleColors.tertiaryLabel(ctx),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                ),
                ApplePressable(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppleColors.subtleField(ctx),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppleColors.label(ctx),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: SingleChildScrollView(
                child: Text(
                  body,
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                        height: 1.5,
                      ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            LimePrimaryButton(
              icon: RoamlyIcons.check,
              label: isVi ? 'Đã hiểu' : 'Got It',
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
