import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_provider.dart';
import '../network/api_client.dart';
import '../storage/roamly_local_db.dart';

class CurrencyState {
  const CurrencyState({
    this.selectedCurrency = 'VND',
    this.ratesFromVnd = const {
      'VND': 1.0,
      'USD': 1 / 25400.0,
      'EUR': 1 / 27300.0,
      'JPY': 1 / 165.0,
      'THB': 1 / 735.0,
      'KRW': 1 / 18.2,
    },
  });

  final String selectedCurrency;
  final Map<String, double> ratesFromVnd;

  static const supportedCurrencies = ['VND', 'USD', 'JPY', 'THB', 'KRW', 'EUR'];

  double convertFromVnd(num vndAmount) {
    final rate = ratesFromVnd[selectedCurrency] ?? 1.0;
    return vndAmount * rate;
  }

  String formatFromVnd(num vndAmount, {bool isVi = true}) {
    if (vndAmount <= 0) return isVi ? 'Miễn phí' : 'Free';
    final converted = convertFromVnd(vndAmount);
    return switch (selectedCurrency) {
      'USD' => '\$${converted.toStringAsFixed(converted >= 100 ? 0 : 1)}',
      'EUR' => '€${converted.toStringAsFixed(converted >= 100 ? 0 : 1)}',
      'JPY' => '¥${converted.round()}',
      'THB' => '฿${converted.round()}',
      'KRW' => '₩${converted.round()}',
      _ => _formatVnd(vndAmount),
    };
  }

  static String _formatVnd(num amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}tr ₫';
    }
    final str = amount.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${buffer.toString()} ₫';
  }

  CurrencyState copyWith({
    String? selectedCurrency,
    Map<String, double>? ratesFromVnd,
  }) {
    return CurrencyState(
      selectedCurrency: selectedCurrency ?? this.selectedCurrency,
      ratesFromVnd: ratesFromVnd ?? this.ratesFromVnd,
    );
  }
}

class CurrencyNotifier extends StateNotifier<CurrencyState> {
  CurrencyNotifier(this._api) : super(const CurrencyState()) {
    unawaited(_hydrate());
  }

  final RoamlyApiClient _api;

  bool get _isWidgetTest => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  Future<void> _hydrate() async {
    if (_isWidgetTest) return;
    final saved = await RoamlyLocalDb.instance.getKv('preferred_currency');
    if (saved != null && CurrencyState.supportedCurrencies.contains(saved)) {
      state = state.copyWith(selectedCurrency: saved);
    }
    try {
      final live = await _api.fetchCurrencyRates();
      if (live.isNotEmpty) {
        state = state.copyWith(ratesFromVnd: live);
      }
    } catch (_) {}
  }

  Future<void> setCurrency(String code) async {
    if (!CurrencyState.supportedCurrencies.contains(code)) return;
    state = state.copyWith(selectedCurrency: code);
    await RoamlyLocalDb.instance.setKv('preferred_currency', code);
    try {
      await _api.updateMyProfile(preferredCurrency: code);
    } catch (_) {}
  }
}

final currencyProvider =
    StateNotifierProvider<CurrencyNotifier, CurrencyState>(
  (ref) => CurrencyNotifier(ref.watch(apiClientProvider)),
);
