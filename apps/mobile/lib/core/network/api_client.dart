import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../features/itinerary/domain/trip_models.dart';
import '../config/env_config.dart';

class RoamlySseEvent {
  const RoamlySseEvent({required this.event, required this.data});

  final String event;
  final Map<String, dynamic> data;
}

class RoamlyApiClient {
  RoamlyApiClient({required this.config})
      : _dio = Dio(
          BaseOptions(
            baseUrl: config.apiBaseUrl,
            connectTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 45),
            headers: const {'Content-Type': 'application/json'},
          ),
        );

  final EnvConfig config;
  final Dio _dio;
  String? _accessToken;

  void setAccessToken(String? token) {
    _accessToken = token;
    if (token != null && token.isNotEmpty) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    } else {
      _dio.options.headers.remove('Authorization');
    }
  }

  String? get accessToken => _accessToken;

  // --- AUTH ---
  Future<({String status, String? devOtpCode})> requestOtp(String email) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/auth/otp/request',
      data: {'email': email},
    );
    final body = resp.data ?? const {};
    return (
      status: (body['status'] as String?) ?? 'sent',
      devOtpCode: body['dev_otp_code'] as String?,
    );
  }

  Future<({String accessToken, String refreshToken, UserProfileModel user})>
      verifyOtp({
    required String email,
    required String code,
    String? fullName,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/auth/otp/verify',
      data: {
        'email': email,
        'code': code,
        if (fullName != null && fullName.isNotEmpty) 'full_name': fullName,
      },
    );
    final body = resp.data ?? const {};
    return (
      accessToken: (body['access_token'] as String?) ?? '',
      refreshToken: (body['refresh_token'] as String?) ?? '',
      user: UserProfileModel.fromJson(
        (body['user'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }

  Future<({String accessToken, String refreshToken, UserProfileModel user})>
      oauthLogin({
    required String provider,
    required String identityToken,
    String? email,
    String? fullName,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/auth/oauth',
      data: {
        'provider': provider,
        'identity_token': identityToken,
        if (email != null) 'email': email,
        if (fullName != null) 'full_name': fullName,
      },
    );
    final body = resp.data ?? const {};
    return (
      accessToken: (body['access_token'] as String?) ?? '',
      refreshToken: (body['refresh_token'] as String?) ?? '',
      user: UserProfileModel.fromJson(
        (body['user'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }

  Future<UserProfileModel> getMyProfile() async {
    final resp = await _dio.get<Map<String, dynamic>>('/auth/me');
    return UserProfileModel.fromJson(resp.data ?? const {});
  }

  Future<UserProfileModel> updateMyProfile({
    String? fullName,
    String? locale,
    String? preferredCurrency,
    Map<String, dynamic>? travelStyle,
  }) async {
    final resp = await _dio.patch<Map<String, dynamic>>(
      '/auth/me',
      data: {
        if (fullName != null) 'full_name': fullName,
        if (locale != null) 'locale': locale,
        if (preferredCurrency != null) 'preferred_currency': preferredCurrency,
        if (travelStyle != null) 'travel_style': travelStyle,
      },
    );
    return UserProfileModel.fromJson(resp.data ?? const {});
  }

  Future<void> deleteMyAccount() async {
    await _dio.delete<void>('/auth/me');
  }

  // --- ENTITLEMENTS ---
  Future<EntitlementModel> getEntitlements() async {
    final resp = await _dio.get<Map<String, dynamic>>('/me/entitlements');
    return EntitlementModel.fromJson(resp.data ?? const {});
  }

  Future<EntitlementModel> startProTrial() async {
    final resp =
        await _dio.post<Map<String, dynamic>>('/me/entitlements/start-trial');
    return EntitlementModel.fromJson(resp.data ?? const {});
  }

  // --- TRIPS & AI STREAMING ---
  Future<List<TripDetailModel>> fetchTripsWithDetails() async {
    final listResp = await _dio.get<List<dynamic>>('/trips');
    final summaries = listResp.data ?? const [];
    final results = <TripDetailModel>[];
    for (final raw in summaries.take(12)) {
      final tid = (raw as Map<String, dynamic>)['trip_id'] as String?;
      if (tid == null) continue;
      try {
        final detailResp = await _dio.get<Map<String, dynamic>>('/trips/$tid');
        if (detailResp.data != null) {
          results.add(TripDetailModel.fromJson(detailResp.data!));
        }
      } catch (_) {}
    }
    return results;
  }

  Stream<RoamlySseEvent> streamGenerateTrip({
    required Map<String, dynamic> payload,
    required String idempotencyKey,
    required String locale,
  }) async* {
    final response = await _dio.post<ResponseBody>(
      '/trips/generate',
      data: payload,
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          'Idempotency-Key': idempotencyKey,
          'Accept': 'text/event-stream',
          'Accept-Language': locale,
        },
      ),
    );

    final stream = response.data?.stream;
    if (stream == null) return;

    var currentEvent = 'message';
    final buffer = StringBuffer();

    await for (final chunk in stream.cast<List<int>>().transform(utf8.decoder)) {
      buffer.write(chunk);
      final raw = buffer.toString();
      if (!raw.contains('\n\n')) continue;

      final frames = raw.split('\n\n');
      buffer
        ..clear()
        ..write(frames.removeLast());

      for (final frame in frames) {
        String? dataLine;
        for (final line in frame.split('\n')) {
          if (line.startsWith('event:')) {
            currentEvent = line.substring(6).trim();
          } else if (line.startsWith('data:')) {
            dataLine = line.substring(5).trim();
          }
        }
        if (dataLine != null && dataLine.isNotEmpty) {
          final parsed = jsonDecode(dataLine) as Map<String, dynamic>;
          yield RoamlySseEvent(event: currentEvent, data: parsed);
        }
      }
    }
  }

  Future<(TripActivityModel, int)> aiEditActivity({
    required String tripId,
    required String activityId,
    required String instruction,
    required String locale,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/trips/$tripId/ai-edit',
      data: {
        'activity_id': activityId,
        'instruction': instruction,
        'locale': locale,
      },
      options: Options(headers: {'Accept-Language': locale}),
    );

    final body = response.data ?? const <String, dynamic>{};
    final updatedJson =
        (body['updated_activity'] as Map<String, dynamic>?) ?? const {};
    final newVersion = (body['new_version'] as num?)?.toInt() ?? 2;
    return (TripActivityModel.fromJson(updatedJson), newVersion);
  }

  Future<({String reply, String action, TripDetailModel? updatedTrip})>
      aiChatCopilot({
    required String tripId,
    required String message,
    int? dayNumber,
    required String locale,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/$tripId/ai-chat',
      data: {
        'message': message,
        if (dayNumber != null) 'day_number': dayNumber,
        'locale': locale,
      },
    );
    final body = resp.data ?? const {};
    final tripMap = body['updated_trip'] as Map<String, dynamic>?;
    return (
      reply: (body['assistant_reply'] as String?) ?? '',
      action: (body['action_applied'] as String?) ?? 'advice',
      updatedTrip: tripMap != null ? TripDetailModel.fromJson(tripMap) : null,
    );
  }

  Future<TripActivityModel> addActivity({
    required String tripId,
    required int dayNumber,
    required TripActivityModel activity,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/$tripId/activities',
      data: {
        'day_number': dayNumber,
        'place_id': activity.placeId,
        'title': activity.title,
        'category': activity.category,
        'start_time': activity.startTime,
        'duration_mins': activity.durationMins,
        'estimated_cost': activity.estimatedCost,
        'latitude': activity.latitude,
        'longitude': activity.longitude,
        'address': activity.address,
        'notes': activity.notes,
      },
    );
    return TripActivityModel.fromJson(resp.data ?? activity.toJson());
  }

  Future<void> updateActivity({
    required String tripId,
    required String activityId,
    required Map<String, dynamic> patch,
  }) async {
    await _dio.patch<void>('/trips/$tripId/activities/$activityId', data: patch);
  }

  Future<void> deleteActivity({
    required String tripId,
    required String activityId,
  }) async {
    await _dio.delete<void>('/trips/$tripId/activities/$activityId');
  }

  Future<void> reorderDay({
    required String tripId,
    required int dayNumber,
    required List<String> activityIds,
  }) async {
    await _dio.post<void>(
      '/trips/$tripId/days/$dayNumber/reorder',
      data: {'activity_ids': activityIds},
    );
  }

  Future<({List<String> orderedIds, double savedKm})> optimizeDayRoute({
    required String tripId,
    required int dayNumber,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/$tripId/days/$dayNumber/optimize-route',
    );
    final body = resp.data ?? const {};
    final ids = (body['ordered_activity_ids'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final saved = (body['saved_km'] as num?)?.toDouble() ?? 0.0;
    return (orderedIds: ids, savedKm: saved);
  }

  Future<void> deleteTrip(String tripId) async {
    await _dio.delete<void>('/trips/$tripId');
  }

  Future<TripDetailModel> updateTripMetadata({
    required String tripId,
    String? title,
    DateTime? startDate,
    DateTime? endDate,
    double? budgetAmount,
    int? travelersCount,
  }) async {
    final resp = await _dio.patch<Map<String, dynamic>>(
      '/trips/$tripId',
      data: {
        if (title != null) 'title': title,
        if (startDate != null)
          'start_date': startDate.toIso8601String().split('T').first,
        if (endDate != null)
          'end_date': endDate.toIso8601String().split('T').first,
        if (budgetAmount != null) 'budget_amount': budgetAmount,
        if (travelersCount != null) 'travelers_count': travelersCount,
      },
    );
    return TripDetailModel.fromJson(resp.data ?? const {});
  }

  Future<BookingItemModel> parseBookingText({
    required String tripId,
    required String rawText,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/$tripId/bookings/parse',
      data: {'raw_text': rawText},
    );
    final body = resp.data ?? const {};
    return BookingItemModel(
      id: 'bkg-${DateTime.now().microsecondsSinceEpoch}',
      tripId: tripId,
      bookingType: (body['booking_type'] as String?) ?? 'hotel',
      title: (body['title'] as String?) ?? rawText.split('\n').first,
      confirmationCode: body['confirmation_code'] as String?,
      startDatetime: body['start_datetime'] as String?,
      amount: (body['amount'] as num?)?.toDouble() ?? 0,
      currency: (body['currency'] as String?) ?? 'VND',
    );
  }

  Future<Map<String, double>> fetchCurrencyRates() async {
    final resp = await _dio.get<Map<String, dynamic>>('/currency/rates');
    final raw = (resp.data?['rates'] as Map<String, dynamic>?) ?? const {};
    return {
      for (final e in raw.entries) e.key: (e.value as num).toDouble(),
    };
  }

  Future<({String shareUrl, String shareText})> shareTrip(String tripId) async {
    final resp = await _dio.post<Map<String, dynamic>>('/trips/$tripId/share');
    final body = resp.data ?? const {};
    return (
      shareUrl: (body['share_url'] as String?) ?? 'https://roamly.app',
      shareText: (body['share_text'] as String?) ?? '',
    );
  }

  Future<void> syncMutations({
    required String tripId,
    required int baseVersion,
    required List<Map<String, dynamic>> mutations,
  }) async {
    await _dio.post<void>(
      '/trips/$tripId/sync',
      data: {'base_version': baseVersion, 'mutations': mutations},
    );
  }

  // --- PLACES & WEATHER ---
  Future<List<PlaceAutocompleteModel>> autocompletePlaces(String query) async {
    final resp = await _dio.get<List<dynamic>>(
      '/places/autocomplete',
      queryParameters: {'q': query, 'limit': 8},
    );
    return (resp.data ?? const [])
        .map((e) => PlaceAutocompleteModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DailyWeatherModel>> fetchWeather({
    required double lat,
    required double lng,
    int days = 5,
  }) async {
    final resp = await _dio.get<Map<String, dynamic>>(
      '/weather',
      queryParameters: {'lat': lat, 'lng': lng, 'days': days},
    );
    final raw = (resp.data?['days'] as List<dynamic>? ?? const []);
    return raw
        .map((e) => DailyWeatherModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // --- TRIP HUB ---
  Future<List<ExpenseItemModel>> listExpenses(String tripId) async {
    final resp = await _dio.get<List<dynamic>>('/trips/$tripId/expenses');
    return (resp.data ?? const [])
        .map((e) => ExpenseItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ExpenseItemModel> createExpense(ExpenseItemModel item) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/${item.tripId}/expenses',
      data: {
        'title': item.title,
        'category': item.category,
        'amount': item.amount,
        'currency': item.currency,
        'paid_by': item.paidBy,
        'split_between': item.splitBetween,
        'expense_date': item.expenseDate,
        'notes': item.notes,
      },
    );
    return ExpenseItemModel.fromJson(resp.data ?? item.toJson());
  }

  Future<void> deleteExpense(String tripId, String expenseId) async {
    await _dio.delete<void>('/trips/$tripId/expenses/$expenseId');
  }

  Future<List<PackingItemModel>> listPacking(String tripId) async {
    final resp = await _dio.get<List<dynamic>>('/trips/$tripId/packing');
    return (resp.data ?? const [])
        .map((e) => PackingItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PackingItemModel>> generatePacking(
    String tripId, {
    required String locale,
  }) async {
    final resp = await _dio.post<List<dynamic>>(
      '/trips/$tripId/packing/generate',
      queryParameters: {'locale': locale},
    );
    return (resp.data ?? const [])
        .map((e) => PackingItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PackingItemModel> createPackingItem(PackingItemModel item) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/${item.tripId}/packing',
      data: {'title': item.title, 'category': item.category},
    );
    return PackingItemModel.fromJson(resp.data ?? item.toJson());
  }

  Future<void> togglePackingItem(
    String tripId,
    String itemId,
    bool isPacked,
  ) async {
    await _dio.patch<void>(
      '/trips/$tripId/packing/$itemId',
      data: {'is_packed': isPacked},
    );
  }

  Future<void> deletePackingItem(String tripId, String itemId) async {
    await _dio.delete<void>('/trips/$tripId/packing/$itemId');
  }

  Future<List<BookingItemModel>> listBookings(String tripId) async {
    final resp = await _dio.get<List<dynamic>>('/trips/$tripId/bookings');
    return (resp.data ?? const [])
        .map((e) => BookingItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<BookingItemModel> createBooking(BookingItemModel item) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/trips/${item.tripId}/bookings',
      data: item.toJson(),
    );
    return BookingItemModel.fromJson(resp.data ?? item.toJson());
  }

  Future<void> deleteBooking(String tripId, String bookingId) async {
    await _dio.delete<void>('/trips/$tripId/bookings/$bookingId');
  }

  Future<void> toggleFavorite(String itemId, {String itemType = 'trip'}) async {
    await _dio.post<void>(
      '/favorites/toggle',
      data: {'item_type': itemType, 'item_id': itemId},
    );
  }

  // --- OFFLINE MAP PACKS ---
  Future<List<OfflineMapPackModel>> listOfflineMapPacks() async {
    final resp = await _dio.get<List<dynamic>>('/offline-maps/packs');
    return (resp.data ?? const [])
        .map((e) => OfflineMapPackModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> downloadPackFile({
    required String url,
    required String savePath,
    required void Function(int received, int total) onProgress,
  }) async {
    await Dio().download(
      url,
      savePath,
      onReceiveProgress: onProgress,
      options: Options(receiveTimeout: const Duration(minutes: 2)),
    );
  }
}
