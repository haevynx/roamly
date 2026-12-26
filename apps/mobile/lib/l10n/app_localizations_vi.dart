// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Roamly';

  @override
  String get tabTrips => 'Chuyến đi';

  @override
  String get tabPlan => 'Tạo AI';

  @override
  String get tabMap => 'Bản đồ';

  @override
  String get tabSettings => 'Cài đặt';

  @override
  String get homeGreeting => 'Chuyến đi tiếp theo của bạn?';

  @override
  String get homeSubtitle =>
      'Lịch trình chuẩn xác, bản đồ chạy offline mượt mà.';

  @override
  String get quickPlanCta => 'Lên kế hoạch bằng AI';

  @override
  String get savedTripsTitle => 'Chuyến đi của bạn';

  @override
  String get offlineReady => 'Sẵn sàng Offline';

  @override
  String verifiedPlaces(int count) {
    return '$count địa điểm đã xác thực';
  }

  @override
  String get wizardTitle => 'Tạo lịch trình AI';

  @override
  String get wizardDestinationHint =>
      'Bạn muốn đi đâu? (vd: Đà Lạt, Đà Nẵng...)';

  @override
  String get wizardDaysLabel => 'Số ngày';

  @override
  String get wizardTravelersLabel => 'Số người';

  @override
  String get wizardInterestsLabel => 'Phong cách chuyến đi';

  @override
  String get wizardGenerateCta => 'Tạo lịch trình ngay';

  @override
  String get wizardGenerating => 'AI đang ghép cụm địa điểm thật...';

  @override
  String get interestFood => 'Ẩm thực';

  @override
  String get interestCafe => 'Cà phê';

  @override
  String get interestNature => 'Thiên nhiên';

  @override
  String get interestCulture => 'Văn hóa';

  @override
  String get mapSearchHint => 'Tìm quán ăn, điểm tham quan...';

  @override
  String get mapOfflinePackTitle => 'Gói bản đồ Vector Offline';

  @override
  String get mapDownloadPack => 'Tải 16.4 MB';

  @override
  String get mapDownloaded => 'Đã lưu offline';

  @override
  String get settingsTitle => 'Cài đặt';

  @override
  String get settingsLanguage => 'Ngôn ngữ';

  @override
  String get settingsAppearance => 'Giao diện';

  @override
  String get settingsProTitle => 'Nâng cấp Roamly Pro';

  @override
  String get settingsProSubtitle =>
      'Tải bản đồ Offline không giới hạn & AI chuyên sâu';

  @override
  String get settingsDeleteAccount => 'Xóa tài khoản';
}
