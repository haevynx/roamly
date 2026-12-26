import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In vi, this message translates to:
  /// **'Roamly'**
  String get appTitle;

  /// No description provided for @tabTrips.
  ///
  /// In vi, this message translates to:
  /// **'Chuyến đi'**
  String get tabTrips;

  /// No description provided for @tabPlan.
  ///
  /// In vi, this message translates to:
  /// **'Tạo AI'**
  String get tabPlan;

  /// No description provided for @tabMap.
  ///
  /// In vi, this message translates to:
  /// **'Bản đồ'**
  String get tabMap;

  /// No description provided for @tabSettings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get tabSettings;

  /// No description provided for @homeGreeting.
  ///
  /// In vi, this message translates to:
  /// **'Chuyến đi tiếp theo của bạn?'**
  String get homeGreeting;

  /// No description provided for @homeSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Lịch trình chuẩn xác, bản đồ chạy offline mượt mà.'**
  String get homeSubtitle;

  /// No description provided for @quickPlanCta.
  ///
  /// In vi, this message translates to:
  /// **'Lên kế hoạch bằng AI'**
  String get quickPlanCta;

  /// No description provided for @savedTripsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chuyến đi của bạn'**
  String get savedTripsTitle;

  /// No description provided for @offlineReady.
  ///
  /// In vi, this message translates to:
  /// **'Sẵn sàng Offline'**
  String get offlineReady;

  /// No description provided for @verifiedPlaces.
  ///
  /// In vi, this message translates to:
  /// **'{count} địa điểm đã xác thực'**
  String verifiedPlaces(int count);

  /// No description provided for @wizardTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tạo lịch trình AI'**
  String get wizardTitle;

  /// No description provided for @wizardDestinationHint.
  ///
  /// In vi, this message translates to:
  /// **'Bạn muốn đi đâu? (vd: Đà Lạt, Đà Nẵng...)'**
  String get wizardDestinationHint;

  /// No description provided for @wizardDaysLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số ngày'**
  String get wizardDaysLabel;

  /// No description provided for @wizardTravelersLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số người'**
  String get wizardTravelersLabel;

  /// No description provided for @wizardInterestsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Phong cách chuyến đi'**
  String get wizardInterestsLabel;

  /// No description provided for @wizardGenerateCta.
  ///
  /// In vi, this message translates to:
  /// **'Tạo lịch trình ngay'**
  String get wizardGenerateCta;

  /// No description provided for @wizardGenerating.
  ///
  /// In vi, this message translates to:
  /// **'AI đang ghép cụm địa điểm thật...'**
  String get wizardGenerating;

  /// No description provided for @interestFood.
  ///
  /// In vi, this message translates to:
  /// **'Ẩm thực'**
  String get interestFood;

  /// No description provided for @interestCafe.
  ///
  /// In vi, this message translates to:
  /// **'Cà phê'**
  String get interestCafe;

  /// No description provided for @interestNature.
  ///
  /// In vi, this message translates to:
  /// **'Thiên nhiên'**
  String get interestNature;

  /// No description provided for @interestCulture.
  ///
  /// In vi, this message translates to:
  /// **'Văn hóa'**
  String get interestCulture;

  /// No description provided for @mapSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm quán ăn, điểm tham quan...'**
  String get mapSearchHint;

  /// No description provided for @mapOfflinePackTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gói bản đồ Vector Offline'**
  String get mapOfflinePackTitle;

  /// No description provided for @mapDownloadPack.
  ///
  /// In vi, this message translates to:
  /// **'Tải 16.4 MB'**
  String get mapDownloadPack;

  /// No description provided for @mapDownloaded.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu offline'**
  String get mapDownloaded;

  /// No description provided for @settingsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get settingsLanguage;

  /// No description provided for @settingsAppearance.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get settingsAppearance;

  /// No description provided for @settingsProTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nâng cấp Roamly Pro'**
  String get settingsProTitle;

  /// No description provided for @settingsProSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tải bản đồ Offline không giới hạn & AI chuyên sâu'**
  String get settingsProSubtitle;

  /// No description provided for @settingsDeleteAccount.
  ///
  /// In vi, this message translates to:
  /// **'Xóa tài khoản'**
  String get settingsDeleteAccount;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
