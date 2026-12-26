import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/services/currency_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_onboarding_sheets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../itinerary/presentation/trips_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final locale = ref.watch(appLocaleProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final auth = ref.watch(authProvider);
    final offlinePacks = ref.watch(offlinePacksProvider);
    final currency = ref.watch(currencyProvider);

    final isDarkActive = themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system && AppleColors.isDark(context));
    final textTheme = Theme.of(context).textTheme;
    final downloadedMb =
        (offlinePacks.totalDownloadedBytes / (1024 * 1024)).toStringAsFixed(2);
    final downloadedCount =
        offlinePacks.packs.where((p) => p.isDownloaded).length;

    return Scaffold(
      body: Stack(
        children: [
          const AtmosphericHeaderBackdrop(height: 300),
          SafeArea(
            bottom: false,
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 118),
              children: [
                Text(l10n.settingsTitle, style: textTheme.displaySmall),
                const SizedBox(height: 16),

                // Real Account Profile & Cloud Sync Card
                EditorialCard(
                  borderRadius: 26,
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppleColors.lime,
                          border: Border.all(
                            color: AppleColors.obsidian.withValues(alpha: 0.12),
                          ),
                        ),
                        child: const Center(
                          child: AppIcon(
                            icon: RoamlyIcons.user,
                            size: 22,
                            style: AppIconStyle.duotone,
                            color: AppleColors.obsidian,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.profile.fullName ?? 'Aurora',
                              style: textTheme.titleMedium,
                            ),
                            Text(
                              auth.isAuthenticated
                                  ? auth.profile.email
                                  : (isVi
                                      ? 'Chế độ khách · Đăng nhập để đồng bộ'
                                      : 'Guest mode · Sign in to sync'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ApplePressable(
                        onTap: () {
                          if (auth.isAuthenticated) {
                            ref.read(authProvider.notifier).signOut();
                          } else {
                            context.push('/auth');
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: auth.isAuthenticated
                                ? AppleColors.subtleField(context)
                                : AppleColors.obsidian,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            auth.isAuthenticated
                                ? (isVi ? 'Đăng xuất' : 'Sign out')
                                : (isVi ? 'Đăng nhập' : 'Sign in'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: auth.isAuthenticated
                                  ? AppleColors.label(context)
                                  : AppleColors.lime,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Roamly Pro Subscription & Quota Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: ShapeDecoration(
                    color: AppleColors.obsidian,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    shadows: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: ShapeDecoration(
                              color: AppleColors.lime,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: Text(
                              auth.entitlement.isPro
                                  ? 'ROAMLY PRO · ACTIVE'
                                  : 'ROAMLY PRO',
                              style: const TextStyle(
                                color: AppleColors.obsidian,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          const Spacer(),
                          const AppIcon(
                            icon: RoamlyIcons.crown,
                            size: 20,
                            style: AppIconStyle.duotone,
                            color: AppleColors.lime,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        auth.entitlement.isPro
                            ? (isVi
                                ? 'Đã mở khóa toàn bộ Roamly Pro'
                                : 'All Roamly Pro Features Unlocked')
                            : l10n.settingsProTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        auth.entitlement.isPro
                            ? (isVi
                                ? 'Không giới hạn tạo lịch trình AI, Chat Co-pilot & bản đồ Offline.'
                                : 'Unlimited AI trips, Co-pilot chat & Offline city maps.')
                            : (isVi
                                ? 'Gói Free: đã dùng ${auth.entitlement.tripsUsedThisMonth}/${auth.entitlement.tripsLimitThisMonth} chuyến AI tháng này.'
                                : 'Free tier: ${auth.entitlement.tripsUsedThisMonth}/${auth.entitlement.tripsLimitThisMonth} AI trips used this month.'),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 16),
                      LimePrimaryButton(
                        height: 44,
                        label: auth.entitlement.isPro
                            ? (isVi ? 'Xem quyền lợi Pro' : 'Manage Pro Plan')
                            : (isVi
                                ? 'Dùng thử 7 ngày miễn phí'
                                : 'Start 7-Day Free Trial'),
                        onPressed: () =>
                            showProPaywallSheet(context, isVi: isVi),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                EditorialCard(
                  borderRadius: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVi ? 'Tùy chọn chung' : 'Preferences',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      ApplePressable(
                        onTap: () => context.push('/onboarding'),
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.sparkle,
                          title: isVi
                              ? 'Xem lại Onboarding & Gu du lịch'
                              : 'Replay Onboarding & Travel Style',
                          trailing: const AppIcon(
                            icon: RoamlyIcons.arrowRight,
                            size: 16,
                            style: AppIconStyle.regular,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _SettingsPillRow(
                        icon: RoamlyIcons.compass,
                        title: l10n.settingsLanguage,
                        trailing: SizedBox(
                          width: 128,
                          child: RoamlySegmentedToggle<String>(
                            value: locale.languageCode,
                            options: const [
                              RoamlySegmentedOption(value: 'vi', label: 'VI'),
                              RoamlySegmentedOption(value: 'en', label: 'EN'),
                            ],
                            onChanged: (value) {
                              ref.read(appLocaleProvider.notifier).state =
                                  Locale(value);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _SettingsPillRow(
                        icon: isDarkActive ? RoamlyIcons.moon : RoamlyIcons.sun,
                        title: l10n.settingsAppearance,
                        trailing: SizedBox(
                          width: 128,
                          child: RoamlySegmentedToggle<ThemeMode>(
                            value: isDarkActive
                                ? ThemeMode.dark
                                : ThemeMode.light,
                            options: [
                              RoamlySegmentedOption(
                                value: ThemeMode.light,
                                label: isVi ? 'Sáng' : 'Light',
                              ),
                              RoamlySegmentedOption(
                                value: ThemeMode.dark,
                                label: isVi ? 'Tối' : 'Dark',
                              ),
                            ],
                            onChanged: (value) {
                              ref.read(appThemeModeProvider.notifier).state =
                                  value;
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ApplePressable(
                        onTap: () => _openCurrencyPicker(context, ref, isVi),
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.star,
                          title: isVi ? 'Đơn vị tiền tệ' : 'Currency',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppleColors.card(context),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  currency.selectedCurrency,
                                  style: textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const AppIcon(
                                icon: RoamlyIcons.arrowRight,
                                size: 15,
                                style: AppIconStyle.regular,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ApplePressable(
                        onTap: () async {
                          RoamlyHaptics.selection();
                          final trips = ref.read(tripsStoreProvider);
                          final ok = trips.isNotEmpty
                              ? await RoamlyNotificationService.instance
                                  .enableTripReminders(trips.first, isVi: isVi)
                              : await RoamlyNotificationService.instance
                                  .requestPermission();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                behavior: SnackBarBehavior.floating,
                                content: Text(
                                  ok
                                      ? (isVi
                                          ? 'Đã bật thông báo nhắc lịch trình du lịch!'
                                          : 'Trip itinerary reminders enabled!')
                                      : (isVi
                                          ? 'Vui lòng cấp quyền thông báo trong Cài đặt iOS.'
                                          : 'Please allow notifications in iOS Settings.'),
                                ),
                              ),
                            );
                          }
                        },
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.clock,
                          title: isVi
                              ? 'Thông báo nhắc lịch trình'
                              : 'Trip Reminder Alerts',
                          trailing: const AppIcon(
                            icon: RoamlyIcons.arrowRight,
                            size: 16,
                            style: AppIconStyle.regular,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                EditorialCard(
                  borderRadius: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVi ? 'Tài khoản & Ngoại tuyến' : 'Account & Offline',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      ApplePressable(
                        onTap: () => _openOfflineManager(context, isVi),
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.download,
                          title: isVi
                              ? 'Bản đồ Offline ($downloadedCount gói)'
                              : 'Offline Maps ($downloadedCount packs)',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$downloadedMb MB',
                                style: textTheme.bodySmall,
                              ),
                              const SizedBox(width: 6),
                              const AppIcon(
                                icon: RoamlyIcons.arrowRight,
                                size: 15,
                                style: AppIconStyle.regular,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ApplePressable(
                        onTap: () async {
                          RoamlyHaptics.selection();
                          final restored = await ref
                              .read(authProvider.notifier)
                              .restorePurchases();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                behavior: SnackBarBehavior.floating,
                                content: Text(
                                  restored
                                      ? (isVi
                                          ? 'Đã khôi phục gói Roamly Pro thành công!'
                                          : 'Roamly Pro restored!')
                                      : (isVi
                                          ? 'Chưa có gói Roamly Pro nào được mua trước đây.'
                                          : 'No previous Pro purchase found.'),
                                ),
                              ),
                            );
                          }
                        },
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.crown,
                          title: isVi
                              ? 'Khôi phục gói mua (Restore)'
                              : 'Restore Purchases',
                          trailing: const AppIcon(
                            icon: RoamlyIcons.arrowRight,
                            size: 16,
                            style: AppIconStyle.regular,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ApplePressable(
                        onTap: () => showLegalDocumentSheet(
                          context,
                          isPrivacy: true,
                          isVi: isVi,
                        ),
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.check,
                          title: isVi ? 'Chính sách bảo mật' : 'Privacy Policy',
                          trailing: const AppIcon(
                            icon: RoamlyIcons.arrowRight,
                            size: 16,
                            style: AppIconStyle.regular,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ApplePressable(
                        onTap: () => showLegalDocumentSheet(
                          context,
                          isPrivacy: false,
                          isVi: isVi,
                        ),
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.layers,
                          title: isVi ? 'Điều khoản sử dụng' : 'Terms of Service',
                          trailing: const AppIcon(
                            icon: RoamlyIcons.arrowRight,
                            size: 16,
                            style: AppIconStyle.regular,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ApplePressable(
                        onTap: () async {
                          final confirmed = await showRoamlyConfirmDialog(
                            context: context,
                            title: isVi ? 'Xóa tài khoản?' : 'Delete Account?',
                            message: isVi
                                ? 'Toàn bộ lịch trình và dữ liệu cá nhân sẽ bị xóa vĩnh viễn theo chính sách bảo mật App Store.'
                                : 'All trips and personal data will be permanently deleted per App Store privacy rules.',
                            cancelLabel: isVi ? 'Hủy' : 'Cancel',
                            confirmLabel: isVi ? 'Xóa tài khoản' : 'Delete',
                            icon: RoamlyIcons.trash,
                            isDestructive: true,
                          );
                          if (confirmed && context.mounted) {
                            await ref
                                .read(authProvider.notifier)
                                .deleteAccount();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  content: Text(
                                    isVi
                                        ? 'Đã xóa tài khoản & đăng xuất an toàn.'
                                        : 'Account deleted & signed out safely.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: _SettingsPillRow(
                          icon: RoamlyIcons.trash,
                          iconColor: AppleColors.coral,
                          title: l10n.settingsDeleteAccount,
                          titleColor: AppleColors.coral,
                          trailing: const AppIcon(
                            icon: RoamlyIcons.arrowRight,
                            size: 16,
                            style: AppIconStyle.regular,
                            color: AppleColors.coral,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openCurrencyPicker(BuildContext context, WidgetRef ref, bool isVi) {
    final labels = <(String, String)>[
      ('VND', isVi ? 'Việt Nam Đồng (₫)' : 'Vietnamese Dong (₫)'),
      ('USD', isVi ? 'Đô la Mỹ (\$)' : 'US Dollar (\$)'),
      ('JPY', isVi ? 'Yên Nhật (¥)' : 'Japanese Yen (¥)'),
      ('THB', isVi ? 'Baht Thái (฿)' : 'Thai Baht (฿)'),
      ('KRW', isVi ? 'Won Hàn Quốc (₩)' : 'Korean Won (₩)'),
      ('EUR', isVi ? 'Euro (€)' : 'Euro (€)'),
    ];
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final current = sheetRef.watch(currencyProvider).selectedCurrency;
          final dark = AppleColors.isDark(ctx);
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            child: EditorialCard(
              borderRadius: 28,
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
                  Text(
                    isVi ? 'Chọn đơn vị tiền tệ' : 'Choose Display Currency',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  ...labels.map((item) {
                    final active = current == item.$1;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ApplePressable(
                        onTap: () {
                          RoamlyHaptics.selection();
                          unawaited(
                            sheetRef
                                .read(currencyProvider.notifier)
                                .setCurrency(item.$1),
                          );
                          Navigator.of(ctx).pop();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: ShapeDecoration(
                            color: active
                                ? (dark
                                    ? AppleColors.lime.withValues(alpha: 0.14)
                                    : AppleColors.lime.withValues(alpha: 0.35))
                                : AppleColors.subtleField(ctx),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: active
                                    ? AppleColors.lime
                                    : Colors.transparent,
                                width: 1.2,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                item.$1,
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.$2,
                                  style: Theme.of(ctx).textTheme.bodySmall,
                                ),
                              ),
                              if (active)
                                const AppIcon(
                                  icon: RoamlyIcons.check,
                                  size: 18,
                                  style: AppIconStyle.fill,
                                  color: AppleColors.green,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openOfflineManager(BuildContext context, bool isVi) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final offlineState = sheetRef.watch(offlinePacksProvider);
          final totalMb = (offlineState.totalDownloadedBytes / (1024 * 1024))
              .toStringAsFixed(2);
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
            child: EditorialCard(
              borderRadius: 28,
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
                          isVi
                              ? 'Quản lý Bản đồ Offline'
                              : 'Offline Maps Manager',
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                      ),
                      Text(
                        '$totalMb MB',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: offlineState.packs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final pack = offlineState.packs[i];
                        final progress =
                            offlineState.downloadingProgress[pack.packId];
                        final sizeLabel = pack.sizeBytes >= 1024 * 1024
                            ? '${(pack.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
                            : '${(pack.sizeBytes / 1024).round()} KB';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: ShapeDecoration(
                            color: AppleColors.subtleField(ctx),
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pack.cityName,
                                      style: Theme.of(ctx).textTheme.titleSmall,
                                    ),
                                    Text(
                                      pack.isDownloaded
                                          ? (isVi
                                              ? 'Đã lưu · $sizeLabel'
                                              : 'Saved · $sizeLabel')
                                          : 'v${pack.version} · $sizeLabel',
                                      style: Theme.of(ctx).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (progress != null)
                                Text('${(progress * 100).round()}%')
                              else if (pack.isDownloaded)
                                ApplePressable(
                                  onTap: () => sheetRef
                                      .read(offlinePacksProvider.notifier)
                                      .deletePack(pack.packId),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppleColors.coral
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isVi ? 'Xóa' : 'Remove',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppleColors.coral,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                ApplePressable(
                                  onTap: () {
                                    RoamlyHaptics.medium();
                                    unawaited(
                                      sheetRef
                                          .read(offlinePacksProvider.notifier)
                                          .downloadPack(pack),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppleColors.lime,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isVi ? 'Tải về' : 'Download',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppleColors.obsidian,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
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
}

class _SettingsPillRow extends StatelessWidget {
  const _SettingsPillRow({
    required this.icon,
    required this.title,
    required this.trailing,
    this.iconColor,
    this.titleColor,
  });

  final RoamlyIconData icon;
  final String title;
  final Widget trailing;
  final Color? iconColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: ShapeDecoration(
        color: AppleColors.subtleField(context),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Row(
        children: [
          AppIcon(
            icon: icon,
            size: 19,
            style: AppIconStyle.duotone,
            color: iconColor ?? AppleColors.label(context),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: titleColor,
                  ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}
