// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Roamly';

  @override
  String get tabTrips => 'Trips';

  @override
  String get tabPlan => 'AI Plan';

  @override
  String get tabMap => 'Map';

  @override
  String get tabSettings => 'Settings';

  @override
  String get homeGreeting => 'Where to next?';

  @override
  String get homeSubtitle =>
      'Verified itineraries with true offline vector maps.';

  @override
  String get quickPlanCta => 'Plan with AI';

  @override
  String get savedTripsTitle => 'Your Trips';

  @override
  String get offlineReady => 'Offline Ready';

  @override
  String verifiedPlaces(int count) {
    return '$count verified places';
  }

  @override
  String get wizardTitle => 'AI Trip Planner';

  @override
  String get wizardDestinationHint => 'Where to? (e.g., Da Lat, Tokyo...)';

  @override
  String get wizardDaysLabel => 'Days';

  @override
  String get wizardTravelersLabel => 'Travelers';

  @override
  String get wizardInterestsLabel => 'Travel Style';

  @override
  String get wizardGenerateCta => 'Generate Itinerary';

  @override
  String get wizardGenerating => 'Grounding verified places...';

  @override
  String get interestFood => 'Local Food';

  @override
  String get interestCafe => 'Cafes';

  @override
  String get interestNature => 'Nature';

  @override
  String get interestCulture => 'Culture';

  @override
  String get mapSearchHint => 'Search restaurants, sights...';

  @override
  String get mapOfflinePackTitle => 'Offline Vector Map Pack';

  @override
  String get mapDownloadPack => 'Download 16.4 MB';

  @override
  String get mapDownloaded => 'Saved Offline';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsProTitle => 'Upgrade to Roamly Pro';

  @override
  String get settingsProSubtitle => 'Unlimited Offline City Maps & Advanced AI';

  @override
  String get settingsDeleteAccount => 'Delete Account';
}
