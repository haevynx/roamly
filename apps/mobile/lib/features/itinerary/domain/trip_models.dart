import '../../../core/design_system/app_icon.dart';

class TripActivityModel {
  const TripActivityModel({
    required this.activityId,
    this.placeId,
    required this.title,
    required this.category,
    required this.startTime,
    required this.durationMins,
    required this.estimatedCost,
    required this.latitude,
    required this.longitude,
    this.address,
    this.notes,
    this.aiRationale,
    this.isVerified = true,
    this.isCompleted = false,
  });

  final String activityId;
  final String? placeId;
  final String title;
  final String category;
  final String startTime;
  final int durationMins;
  final double estimatedCost;
  final double latitude;
  final double longitude;
  final String? address;
  final String? notes;
  final String? aiRationale;
  final bool isVerified;
  final bool isCompleted;

  factory TripActivityModel.fromJson(Map<String, dynamic> json) {
    return TripActivityModel(
      activityId: (json['activity_id'] as String?) ??
          'act-${DateTime.now().microsecondsSinceEpoch}',
      placeId: json['place_id'] as String?,
      title: (json['title'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'sightseeing',
      startTime: (json['start_time'] as String?) ?? '09:00',
      durationMins: (json['duration_mins'] as num?)?.toInt() ?? 90,
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble() ?? 0,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 11.9404,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 108.4449,
      address: json['address'] as String?,
      notes: json['notes'] as String?,
      aiRationale: json['ai_rationale'] as String?,
      isVerified: (json['is_verified'] as bool?) ?? true,
      isCompleted: (json['is_completed'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'activity_id': activityId,
        'place_id': placeId,
        'title': title,
        'category': category,
        'start_time': startTime,
        'duration_mins': durationMins,
        'estimated_cost': estimatedCost,
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
        'notes': notes,
        'ai_rationale': aiRationale,
        'is_verified': isVerified,
        'is_completed': isCompleted,
      };

  TripActivityModel copyWith({
    String? title,
    String? category,
    String? startTime,
    int? durationMins,
    double? estimatedCost,
    double? latitude,
    double? longitude,
    String? address,
    String? notes,
    String? aiRationale,
    bool? isVerified,
    bool? isCompleted,
  }) {
    return TripActivityModel(
      activityId: activityId,
      placeId: placeId,
      title: title ?? this.title,
      category: category ?? this.category,
      startTime: startTime ?? this.startTime,
      durationMins: durationMins ?? this.durationMins,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      aiRationale: aiRationale ?? this.aiRationale,
      isVerified: isVerified ?? this.isVerified,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

class TripDayModel {
  const TripDayModel({
    required this.dayNumber,
    required this.theme,
    required this.summary,
    required this.activities,
  });

  final int dayNumber;
  final String theme;
  final String summary;
  final List<TripActivityModel> activities;

  factory TripDayModel.fromJson(Map<String, dynamic> json) {
    final raw = (json['activities'] as List<dynamic>? ?? const []);
    return TripDayModel(
      dayNumber: (json['day_number'] as num?)?.toInt() ?? 1,
      theme: (json['theme'] as String?) ?? '',
      summary: (json['summary'] as String?) ?? '',
      activities: raw
          .map((e) => TripActivityModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'day_number': dayNumber,
        'theme': theme,
        'summary': summary,
        'activities': activities.map((a) => a.toJson()).toList(),
      };

  TripDayModel copyWith({
    String? theme,
    String? summary,
    List<TripActivityModel>? activities,
  }) {
    return TripDayModel(
      dayNumber: dayNumber,
      theme: theme ?? this.theme,
      summary: summary ?? this.summary,
      activities: activities ?? this.activities,
    );
  }
}

class TripDetailModel {
  const TripDetailModel({
    required this.tripId,
    required this.title,
    required this.destinationName,
    required this.currency,
    required this.days,
    this.mapPackId,
    this.startDate,
    this.endDate,
    this.travelersCount = 2,
    this.budgetAmount = 3500000,
    this.version = 1,
    this.isPersistedOnServer = false,
  });

  final String tripId;
  final String title;
  final String destinationName;
  final String currency;
  final List<TripDayModel> days;
  final String? mapPackId;
  final DateTime? startDate;
  final DateTime? endDate;
  final int travelersCount;
  final double budgetAmount;
  final int version;
  final bool isPersistedOnServer;

  factory TripDetailModel.fromJson(
    Map<String, dynamic> json, {
    bool isPersistedOnServer = true,
  }) {
    final rawDays = (json['days'] as List<dynamic>? ?? const []);
    final startStr = json['start_date'] as String?;
    final endStr = json['end_date'] as String?;
    return TripDetailModel(
      tripId: (json['trip_id'] as String?) ?? 'trip-local',
      title: (json['title'] as String?) ?? 'Roamly Trip',
      destinationName: (json['destination_name'] as String?) ?? 'Đà Lạt',
      currency: (json['currency'] as String?) ?? 'VND',
      mapPackId: json['map_pack_id'] as String?,
      startDate: startStr != null ? DateTime.tryParse(startStr) : null,
      endDate: endStr != null ? DateTime.tryParse(endStr) : null,
      travelersCount: (json['travelers_count'] as num?)?.toInt() ?? 2,
      budgetAmount: (json['budget_amount'] as num?)?.toDouble() ??
          (json['total_estimated_cost'] as num?)?.toDouble() ??
          3500000,
      version: (json['version'] as num?)?.toInt() ?? 1,
      isPersistedOnServer:
          (json['is_persisted_on_server'] as bool?) ?? isPersistedOnServer,
      days: rawDays
          .map((d) => TripDayModel.fromJson(d as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'trip_id': tripId,
        'title': title,
        'destination_name': destinationName,
        'currency': currency,
        'map_pack_id': mapPackId,
        'start_date': startDate?.toIso8601String().split('T').first,
        'end_date': endDate?.toIso8601String().split('T').first,
        'travelers_count': travelersCount,
        'budget_amount': budgetAmount,
        'version': version,
        'is_persisted_on_server': isPersistedOnServer,
        'days': days.map((d) => d.toJson()).toList(),
      };

  double get totalEstimatedCost => days.fold(
        0,
        (sum, d) =>
            sum + d.activities.fold(0.0, (s, a) => s + a.estimatedCost),
      );

  String get heroAsset {
    final lower = destinationName.toLowerCase();
    if (lower.contains('phú quốc') || lower.contains('phu quoc')) {
      return 'assets/images/vietnam_resort_hero.jpg';
    }
    if (lower.contains('hội an') ||
        lower.contains('hoi an') ||
        lower.contains('đà nẵng') ||
        lower.contains('da nang')) {
      return 'assets/images/hoian_thumb.jpg';
    }
    return 'assets/images/dalat_hero.jpg';
  }

  TripDetailModel copyWith({
    String? title,
    DateTime? startDate,
    DateTime? endDate,
    int? travelersCount,
    double? budgetAmount,
    int? version,
    bool? isPersistedOnServer,
    List<TripDayModel>? days,
  }) {
    return TripDetailModel(
      tripId: tripId,
      title: title ?? this.title,
      destinationName: destinationName,
      currency: currency,
      mapPackId: mapPackId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      travelersCount: travelersCount ?? this.travelersCount,
      budgetAmount: budgetAmount ?? this.budgetAmount,
      version: version ?? this.version,
      isPersistedOnServer: isPersistedOnServer ?? this.isPersistedOnServer,
      days: days ?? this.days,
    );
  }

  TripDetailModel replaceActivity(
    String activityId,
    TripActivityModel replacement, {
    int? newVersion,
  }) {
    return copyWith(
      version: newVersion ?? (version + 1),
      days: days.map((day) {
        return day.copyWith(
          activities: day.activities
              .map((a) => a.activityId == activityId ? replacement : a)
              .toList(),
        );
      }).toList(),
    );
  }
}

class ExpenseItemModel {
  const ExpenseItemModel({
    required this.id,
    required this.tripId,
    required this.title,
    required this.category,
    required this.amount,
    required this.currency,
    required this.paidBy,
    required this.splitBetween,
    required this.expenseDate,
    this.notes,
  });

  final String id;
  final String tripId;
  final String title;
  final String category;
  final double amount;
  final String currency;
  final String paidBy;
  final int splitBetween;
  final String expenseDate;
  final String? notes;

  double get perPersonAmount => amount / (splitBetween < 1 ? 1 : splitBetween);

  factory ExpenseItemModel.fromJson(Map<String, dynamic> json) {
    return ExpenseItemModel(
      id: (json['id'] as String?) ?? 'exp-${DateTime.now().microsecondsSinceEpoch}',
      tripId: (json['trip_id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'food',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      currency: (json['currency'] as String?) ?? 'VND',
      paidBy: (json['paid_by'] as String?) ?? 'Me',
      splitBetween: (json['split_between'] as num?)?.toInt() ?? 1,
      expenseDate: (json['expense_date'] as String?) ??
          DateTime.now().toIso8601String().split('T').first,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trip_id': tripId,
        'title': title,
        'category': category,
        'amount': amount,
        'currency': currency,
        'paid_by': paidBy,
        'split_between': splitBetween,
        'expense_date': expenseDate,
        'notes': notes,
      };
}

class PackingItemModel {
  const PackingItemModel({
    required this.id,
    required this.tripId,
    required this.title,
    required this.category,
    required this.isPacked,
    this.isAiSuggested = false,
  });

  final String id;
  final String tripId;
  final String title;
  final String category;
  final bool isPacked;
  final bool isAiSuggested;

  factory PackingItemModel.fromJson(Map<String, dynamic> json) {
    return PackingItemModel(
      id: (json['id'] as String?) ?? 'pack-${DateTime.now().microsecondsSinceEpoch}',
      tripId: (json['trip_id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'essentials',
      isPacked: (json['is_packed'] as bool?) ?? false,
      isAiSuggested: (json['is_ai_suggested'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trip_id': tripId,
        'title': title,
        'category': category,
        'is_packed': isPacked,
        'is_ai_suggested': isAiSuggested,
      };

  PackingItemModel copyWith({bool? isPacked, String? title}) {
    return PackingItemModel(
      id: id,
      tripId: tripId,
      title: title ?? this.title,
      category: category,
      isPacked: isPacked ?? this.isPacked,
      isAiSuggested: isAiSuggested,
    );
  }
}

class BookingItemModel {
  const BookingItemModel({
    required this.id,
    required this.tripId,
    required this.bookingType,
    required this.title,
    this.providerName,
    this.confirmationCode,
    this.startDatetime,
    this.endDatetime,
    this.address,
    this.amount = 0,
    this.currency = 'VND',
    this.notes,
  });

  final String id;
  final String tripId;
  final String bookingType;
  final String title;
  final String? providerName;
  final String? confirmationCode;
  final String? startDatetime;
  final String? endDatetime;
  final String? address;
  final double amount;
  final String currency;
  final String? notes;

  factory BookingItemModel.fromJson(Map<String, dynamic> json) {
    return BookingItemModel(
      id: (json['id'] as String?) ?? 'bkg-${DateTime.now().microsecondsSinceEpoch}',
      tripId: (json['trip_id'] as String?) ?? '',
      bookingType: (json['booking_type'] as String?) ?? 'hotel',
      title: (json['title'] as String?) ?? '',
      providerName: json['provider_name'] as String?,
      confirmationCode: json['confirmation_code'] as String?,
      startDatetime: json['start_datetime'] as String?,
      endDatetime: json['end_datetime'] as String?,
      address: json['address'] as String?,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      currency: (json['currency'] as String?) ?? 'VND',
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trip_id': tripId,
        'booking_type': bookingType,
        'title': title,
        'provider_name': providerName,
        'confirmation_code': confirmationCode,
        'start_datetime': startDatetime,
        'end_datetime': endDatetime,
        'address': address,
        'amount': amount,
        'currency': currency,
        'notes': notes,
      };
}

class DailyWeatherModel {
  const DailyWeatherModel({
    required this.dateStr,
    required this.weatherCode,
    required this.conditionVi,
    required this.conditionEn,
    required this.tempMinC,
    required this.tempMaxC,
    required this.precipitationProb,
  });

  final String dateStr;
  final int weatherCode;
  final String conditionVi;
  final String conditionEn;
  final double tempMinC;
  final double tempMaxC;
  final int precipitationProb;

  factory DailyWeatherModel.fromJson(Map<String, dynamic> json) {
    return DailyWeatherModel(
      dateStr: (json['forecast_date'] as String?) ?? '',
      weatherCode: (json['weather_code'] as num?)?.toInt() ?? 1,
      conditionVi: (json['condition_label_vi'] as String?) ?? 'Nắng nhẹ',
      conditionEn: (json['condition_label_en'] as String?) ?? 'Partly sunny',
      tempMinC: (json['temp_min_c'] as num?)?.toDouble() ?? 20,
      tempMaxC: (json['temp_max_c'] as num?)?.toDouble() ?? 28,
      precipitationProb: (json['precipitation_prob'] as num?)?.toInt() ?? 15,
    );
  }
}

class PlaceAutocompleteModel {
  const PlaceAutocompleteModel({
    required this.placeId,
    required this.name,
    required this.citySlug,
    required this.category,
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final String placeId;
  final String name;
  final String citySlug;
  final String category;
  final double latitude;
  final double longitude;
  final String? address;

  factory PlaceAutocompleteModel.fromJson(Map<String, dynamic> json) {
    return PlaceAutocompleteModel(
      placeId: (json['place_id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      citySlug: (json['city_slug'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'sightseeing',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 11.9404,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 108.4449,
      address: json['address'] as String?,
    );
  }
}

class OfflineMapPackModel {
  const OfflineMapPackModel({
    required this.packId,
    required this.cityName,
    required this.countryCode,
    required this.downloadUrl,
    required this.sizeBytes,
    required this.version,
    required this.requiresPro,
    this.localFilePath,
    this.downloadedBytes = 0,
  });

  final String packId;
  final String cityName;
  final String countryCode;
  final String downloadUrl;
  final int sizeBytes;
  final String version;
  final bool requiresPro;
  final String? localFilePath;
  final int downloadedBytes;

  bool get isDownloaded => localFilePath != null && localFilePath!.isNotEmpty;

  factory OfflineMapPackModel.fromJson(Map<String, dynamic> json) {
    return OfflineMapPackModel(
      packId: (json['pack_id'] as String?) ?? '',
      cityName: (json['city_name'] as String?) ?? '',
      countryCode: (json['country_code'] as String?) ?? 'VN',
      downloadUrl: (json['download_url'] as String?) ?? '',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      version: (json['version'] as String?) ?? '2026.12',
      requiresPro: (json['requires_pro'] as bool?) ?? false,
      localFilePath: json['local_file_path'] as String?,
      downloadedBytes: (json['downloaded_bytes'] as num?)?.toInt() ?? 0,
    );
  }

  OfflineMapPackModel copyWith({
    String? localFilePath,
    int? downloadedBytes,
    bool clearLocal = false,
  }) {
    return OfflineMapPackModel(
      packId: packId,
      cityName: cityName,
      countryCode: countryCode,
      downloadUrl: downloadUrl,
      sizeBytes: sizeBytes,
      version: version,
      requiresPro: requiresPro,
      localFilePath: clearLocal ? null : (localFilePath ?? this.localFilePath),
      downloadedBytes: clearLocal ? 0 : (downloadedBytes ?? this.downloadedBytes),
    );
  }
}

class UserProfileModel {
  const UserProfileModel({
    required this.userId,
    required this.email,
    this.fullName,
    this.authProvider = 'guest',
    this.locale = 'vi-VN',
    this.preferredCurrency = 'VND',
    this.planTier = 'free',
    this.travelStyle = const {},
  });

  final String userId;
  final String email;
  final String? fullName;
  final String authProvider;
  final String locale;
  final String preferredCurrency;
  final String planTier;
  final Map<String, dynamic> travelStyle;

  bool get isPro => planTier == 'pro';
  bool get isGuest => authProvider == 'guest';

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      userId: (json['user_id'] as String?) ?? 'guest',
      email: (json['email'] as String?) ?? 'guest@roamly.app',
      fullName: json['full_name'] as String?,
      authProvider: (json['auth_provider'] as String?) ?? 'email',
      locale: (json['locale'] as String?) ?? 'vi-VN',
      preferredCurrency: (json['preferred_currency'] as String?) ?? 'VND',
      planTier: (json['plan_tier'] as String?) ?? 'free',
      travelStyle: (json['travel_style'] as Map<String, dynamic>?) ?? const {},
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'email': email,
        'full_name': fullName,
        'auth_provider': authProvider,
        'locale': locale,
        'preferred_currency': preferredCurrency,
        'plan_tier': planTier,
        'travel_style': travelStyle,
      };
}

class EntitlementModel {
  const EntitlementModel({
    required this.planTier,
    required this.status,
    required this.tripsUsedThisMonth,
    required this.tripsLimitThisMonth,
    required this.maxDaysPerTrip,
    required this.offlineMapsUnlocked,
  });

  final String planTier;
  final String status;
  final int tripsUsedThisMonth;
  final int tripsLimitThisMonth;
  final int maxDaysPerTrip;
  final bool offlineMapsUnlocked;

  bool get isPro => planTier == 'pro';

  factory EntitlementModel.fromJson(Map<String, dynamic> json) {
    return EntitlementModel(
      planTier: (json['plan_tier'] as String?) ?? 'free',
      status: (json['status'] as String?) ?? 'active',
      tripsUsedThisMonth: (json['trips_used_this_month'] as num?)?.toInt() ?? 0,
      tripsLimitThisMonth: (json['trips_limit_this_month'] as num?)?.toInt() ?? 3,
      maxDaysPerTrip: (json['max_days_per_trip'] as num?)?.toInt() ?? 5,
      offlineMapsUnlocked: (json['offline_maps_unlocked'] as bool?) ?? false,
    );
  }
}

String formatVndCompact(num amount, {bool isVi = true, String currency = 'VND'}) {
  if (amount <= 0) return isVi ? 'Miễn phí' : 'Free';
  if (currency.toUpperCase() == 'USD') {
    return '\$${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 1)}';
  }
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

RoamlyIconData categoryIcon(String category) {
  return switch (category) {
    'food' => RoamlyIcons.food,
    'cafe' => RoamlyIcons.cafe,
    'nature' => RoamlyIcons.mountain,
    'culture' => RoamlyIcons.camera,
    'stay' => RoamlyIcons.bed,
    'flight' => RoamlyIcons.airplane,
    'transport' => RoamlyIcons.car,
    'hotel' => RoamlyIcons.hotel,
    _ => RoamlyIcons.location,
  };
}
