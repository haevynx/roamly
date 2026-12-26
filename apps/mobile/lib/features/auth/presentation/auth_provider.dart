import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/config/env_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/production_services.dart';
import '../../../core/storage/roamly_local_db.dart';
import '../../itinerary/domain/trip_models.dart';

/// Shared singleton-like API client provider wired to EnvConfig.
final apiClientProvider = Provider<RoamlyApiClient>(
  (ref) => RoamlyApiClient(config: EnvConfig.dev),
);

class AuthState {
  const AuthState({
    required this.profile,
    required this.entitlement,
    this.isAuthenticated = false,
    this.onboardingCompleted = true,
    this.isLoading = false,
    this.errorMessage,
  });

  final UserProfileModel profile;
  final EntitlementModel entitlement;
  final bool isAuthenticated;
  final bool onboardingCompleted;
  final bool isLoading;
  final String? errorMessage;

  AuthState copyWith({
    UserProfileModel? profile,
    EntitlementModel? entitlement,
    bool? isAuthenticated,
    bool? onboardingCompleted,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      profile: profile ?? this.profile,
      entitlement: entitlement ?? this.entitlement,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._api)
      : super(
          const AuthState(
            profile: UserProfileModel(
              userId: '00000000-0000-0000-0000-000000000001',
              email: 'aurora@roamly.app',
              fullName: 'Aurora',
              authProvider: 'guest',
              planTier: 'free',
            ),
            entitlement: EntitlementModel(
              planTier: 'free',
              status: 'active',
              tripsUsedThisMonth: 0,
              tripsLimitThisMonth: 3,
              maxDaysPerTrip: 5,
              offlineMapsUnlocked: false,
            ),
          ),
        ) {
    unawaited(_hydrate());
  }

  final RoamlyApiClient _api;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<void> _hydrate() async {
    if (_isWidgetTest) return;
    try {
      final token = await _secureStorage.read(key: 'roamly_access_token');
      final cachedProfile =
          await RoamlyLocalDb.instance.getKv('user_profile_json');
      final onboardingDone =
          await RoamlyLocalDb.instance.getKv('onboarding_completed');

      if (token != null && token.isNotEmpty) {
        _api.setAccessToken(token);
      }

      UserProfileModel profile = state.profile;
      if (cachedProfile != null) {
        profile = UserProfileModel.fromJson(
          jsonDecode(cachedProfile) as Map<String, dynamic>,
        );
      }

      state = state.copyWith(
        profile: profile,
        isAuthenticated: token != null && token.isNotEmpty,
        onboardingCompleted: onboardingDone != 'false',
      );

      // Refresh live entitlement & profile silently from backend
      final ent = await _api.getEntitlements();
      state = state.copyWith(entitlement: ent);
    } catch (_) {
      // Offline startup uses cached local state cleanly
    }
  }

  Future<({String status, String? devOtpCode})> requestOtp(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _api.requestOtp(email);
      state = state.copyWith(isLoading: false);
      return res;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể gửi mã OTP. Kiểm tra kết nối API.',
      );
      rethrow;
    }
  }

  Future<void> verifyOtp({
    required String email,
    required String code,
    String? fullName,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await _api.verifyOtp(
        email: email,
        code: code,
        fullName: fullName,
      );
      await _persistSession(res.accessToken, res.refreshToken, res.user);
      final ent = await _api.getEntitlements();
      state = state.copyWith(
        profile: res.user,
        entitlement: ent,
        isAuthenticated: true,
        isLoading: false,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Mã OTP không đúng hoặc đã hết hạn.',
      );
      rethrow;
    }
  }

  Future<void> loginWithOAuth({
    required String provider,
    required String fullName,
    required String email,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      String token = 'sim-$provider-${DateTime.now().millisecondsSinceEpoch}';
      String resolvedEmail = email;
      String resolvedName = fullName;

      if (!_isWidgetTest) {
        final native = provider == 'apple'
            ? await NativeAuthService.instance.signInWithApple()
            : await NativeAuthService.instance.signInWithGoogle();
        token = native.identityToken;
        resolvedEmail = native.email;
        resolvedName = native.fullName;
      }

      final res = await _api.oauthLogin(
        provider: provider,
        identityToken: token,
        email: resolvedEmail,
        fullName: resolvedName,
      );
      await _persistSession(res.accessToken, res.refreshToken, res.user);
      final ent = await _api.getEntitlements();
      state = state.copyWith(
        profile: res.user,
        entitlement: ent,
        isAuthenticated: true,
        isLoading: false,
      );
      RoamlyTelemetry.trackEvent('auth_login', params: {'provider': provider});
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Đăng nhập $provider thất bại. Hãy thử lại.',
      );
      rethrow;
    }
  }

  Future<void> _persistSession(
    String access,
    String refresh,
    UserProfileModel user,
  ) async {
    _api.setAccessToken(access);
    if (!_isWidgetTest) {
      await _secureStorage.write(key: 'roamly_access_token', value: access);
      await _secureStorage.write(key: 'roamly_refresh_token', value: refresh);
      await RoamlyLocalDb.instance
          .setKv('user_profile_json', jsonEncode(user.toJson()));
    }
  }

  Future<void> completeOnboarding({
    required String pace,
    required List<String> interests,
    required String currency,
  }) async {
    final style = {'pace': pace, 'interests': interests};
    final updated = UserProfileModel(
      userId: state.profile.userId,
      email: state.profile.email,
      fullName: state.profile.fullName,
      authProvider: state.profile.authProvider,
      locale: state.profile.locale,
      preferredCurrency: currency,
      planTier: state.profile.planTier,
      travelStyle: style,
    );
    state = state.copyWith(profile: updated, onboardingCompleted: true);
    await RoamlyLocalDb.instance.setKv('onboarding_completed', 'true');
    await RoamlyLocalDb.instance
        .setKv('user_profile_json', jsonEncode(updated.toJson()));
    try {
      await _api.updateMyProfile(
        preferredCurrency: currency,
        travelStyle: style,
      );
    } catch (_) {}
  }

  Future<void> activateProTrial() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final ent = await _api.startProTrial();
      final updatedProfile = UserProfileModel(
        userId: state.profile.userId,
        email: state.profile.email,
        fullName: state.profile.fullName,
        authProvider: state.profile.authProvider,
        locale: state.profile.locale,
        preferredCurrency: state.profile.preferredCurrency,
        planTier: 'pro',
        travelStyle: state.profile.travelStyle,
      );
      state = state.copyWith(
        profile: updatedProfile,
        entitlement: ent,
        isLoading: false,
      );
      await RoamlyLocalDb.instance
          .setKv('user_profile_json', jsonEncode(updatedProfile.toJson()));
      RoamlyTelemetry.trackEvent('pro_trial_started');
    } catch (_) {
      // Offline optimistic trial preview
      state = state.copyWith(
        entitlement: const EntitlementModel(
          planTier: 'pro',
          status: 'active',
          tripsUsedThisMonth: 0,
          tripsLimitThisMonth: 999,
          maxDaysPerTrip: 14,
          offlineMapsUnlocked: true,
        ),
        isLoading: false,
      );
    }
  }

  /// App Store / Play Billing Restore Purchases flow via RevenueCat + server entitlement check.
  Future<bool> restorePurchases() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final rcRestored = await RevenueCatBillingService.instance.restorePurchases();
      final ent = await _api.getEntitlements();
      final isPro = rcRestored || ent.isPro;
      state = state.copyWith(
        entitlement: isPro
            ? EntitlementModel(
                planTier: 'pro',
                status: 'active',
                tripsUsedThisMonth: ent.tripsUsedThisMonth,
                tripsLimitThisMonth: 999,
                maxDaysPerTrip: 14,
                offlineMapsUnlocked: true,
              )
            : ent,
        isLoading: false,
      );
      RoamlyTelemetry.trackEvent(
        'restore_purchases',
        params: {'restored': isPro},
      );
      return isPro;
    } catch (_) {
      state = state.copyWith(isLoading: false);
      return state.entitlement.isPro;
    }
  }

  Future<void> signOut() async {
    _api.setAccessToken(null);
    if (!_isWidgetTest) {
      await _secureStorage.delete(key: 'roamly_access_token');
      await _secureStorage.delete(key: 'roamly_refresh_token');
    }
    state = state.copyWith(
      isAuthenticated: false,
      profile: const UserProfileModel(
        userId: '00000000-0000-0000-0000-000000000001',
        email: 'guest@roamly.app',
        fullName: 'Aurora',
        authProvider: 'guest',
      ),
    );
  }

  Future<void> deleteAccount() async {
    try {
      await _api.deleteMyAccount();
    } catch (_) {}
    await signOut();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref.watch(apiClientProvider)),
);
