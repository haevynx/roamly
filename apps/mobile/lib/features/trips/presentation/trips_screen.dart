import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/services/currency_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../itinerary/domain/trip_models.dart';
import '../../itinerary/presentation/trips_provider.dart';

class _TripShowcase {
  const _TripShowcase({
    required this.tripId,
    required this.title,
    required this.location,
    required this.category,
    required this.categoryIcon,
    required this.imageAsset,
    required this.rating,
    required this.budgetLabel,
    required this.daysLabel,
  });

  final String tripId;
  final String title;
  final String location;
  final String category;
  final RoamlyIconData categoryIcon;
  final String imageAsset;
  final String rating;
  final String budgetLabel;
  final String daysLabel;
}

class TripsScreen extends ConsumerStatefulWidget {
  const TripsScreen({super.key});

  @override
  ConsumerState<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends ConsumerState<TripsScreen> {
  String _selectedCategory = 'all';
  bool _showSearchBar = false;
  bool _favoritesOnly = false;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static const List<_TripShowcase> _editorialShowcases = [
    _TripShowcase(
      tripId: 'starter-phuquoc',
      title: 'Phú Quốc · Bãi Kem',
      location: 'Kiên Giang, Việt Nam',
      category: 'beach',
      categoryIcon: RoamlyIcons.island,
      imageAsset: 'assets/images/vietnam_resort_hero.jpg',
      rating: '4.9',
      budgetLabel: '4.5tr ₫',
      daysLabel: '3N2Đ',
    ),
    _TripShowcase(
      tripId: 'starter-dalat',
      title: 'Đà Lạt · Săn Mây',
      location: 'Lâm Đồng, Việt Nam',
      category: 'mountain',
      categoryIcon: RoamlyIcons.mountain,
      imageAsset: 'assets/images/dalat_hero.jpg',
      rating: '4.8',
      budgetLabel: '3.5tr ₫',
      daysLabel: '3N2Đ',
    ),
    _TripShowcase(
      tripId: 'starter-hoian',
      title: 'Hội An & Đà Nẵng',
      location: 'Quảng Nam, Việt Nam',
      category: 'culture',
      categoryIcon: RoamlyIcons.camera,
      imageAsset: 'assets/images/hoian_thumb.jpg',
      rating: '4.8',
      budgetLabel: '4.8tr ₫',
      daysLabel: '4N3Đ',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final textTheme = Theme.of(context).textTheme;
    final storedTrips = ref.watch(tripsStoreProvider);
    final favorites = ref.watch(favoritesProvider);
    final auth = ref.watch(authProvider);

    final categories = [
      ('all', isVi ? 'Khám phá' : 'Explore', RoamlyIcons.hotel),
      ('beach', isVi ? 'Biển đảo' : 'Beach', RoamlyIcons.airplane),
      ('mountain', isVi ? 'Núi rừng' : 'Mountain', RoamlyIcons.mountain),
      ('culture', isVi ? 'Di sản' : 'Culture', RoamlyIcons.camera),
    ];

    final filtered = _selectedCategory == 'all'
        ? _editorialShowcases
        : _editorialShowcases
            .where((t) => t.category == _selectedCategory)
            .toList();
    final featured =
        filtered.isNotEmpty ? filtered.first : _editorialShowcases.first;

    final q = _searchQuery.trim().toLowerCase();
    final savedTrips = storedTrips.where((t) {
      if (q.isEmpty && !_favoritesOnly && t.tripId == featured.tripId) {
        return false;
      }
      if (_favoritesOnly && !favorites.contains(t.tripId)) return false;
      if (q.isNotEmpty) {
        return t.title.toLowerCase().contains(q) ||
            t.destinationName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final displayName = auth.profile.fullName?.trim().isNotEmpty == true
        ? auth.profile.fullName!
        : 'Aurora';

    return Scaffold(
      body: Stack(
        children: [
          const AtmosphericHeaderBackdrop(),
          RefreshIndicator.adaptive(
            onRefresh: () => ref.read(tripsStoreProvider.notifier).syncWithServer(),
            child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 114),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ApplePressable(
                              onTap: () => context.go('/settings'),
                              child: _UserAvatarWithPro(
                                isPro: auth.entitlement.isPro,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isVi
                                        ? 'Xin chào, $displayName'
                                        : 'Hello, $displayName',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    isVi
                                        ? 'Chọn hành trình mới của bạn'
                                        : 'Let’s choose new journey',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            CircleIconButton(
                              icon: RoamlyIcons.search,
                              size: 40,
                              iconSize: 18,
                              onTap: () => setState(
                                () => _showSearchBar = !_showSearchBar,
                              ),
                            ),
                            const SizedBox(width: 8),
                            CircleIconButton(
                              icon: RoamlyIcons.heart,
                              size: 40,
                              iconSize: 18,
                              iconStyle: _favoritesOnly
                                  ? AppIconStyle.fill
                                  : AppIconStyle.regular,
                              iconColor: _favoritesOnly
                                  ? AppleColors.coral
                                  : AppleColors.label(context),
                              onTap: () {
                                RoamlyHaptics.selection();
                                setState(
                                  () => _favoritesOnly = !_favoritesOnly,
                                );
                              },
                            ),
                          ],
                        ),

                        if (_showSearchBar) ...[
                          const SizedBox(height: 12),
                          LiquidGlassSurface(
                            borderRadius: 999,
                            blurSigma: 20,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                AppIcon(
                                  icon: RoamlyIcons.search,
                                  size: 16,
                                  style: AppIconStyle.regular,
                                  color: AppleColors.secondaryLabel(context),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _searchCtrl,
                                    autofocus: true,
                                    onChanged: (v) =>
                                        setState(() => _searchQuery = v),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      hintText: isVi
                                          ? 'Tìm chuyến đi của bạn...'
                                          : 'Search your trips...',
                                    ),
                                  ),
                                ),
                                if (_searchQuery.isNotEmpty)
                                  GestureDetector(
                                    onTap: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                    child: const Icon(Icons.close, size: 17),
                                  ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 22),

                        _HighlightedHeadline(
                          lineOne: isVi ? 'Tìm điểm đến' : 'Find The',
                          highlightedWord: isVi ? 'Lý tưởng' : 'Perfect',
                          trailingWord: isVi ? 'của bạn' : 'Place',
                        )
                            .animate()
                            .fadeIn(duration: 360.ms)
                            .slideY(
                              begin: 0.05,
                              end: 0,
                              curve: RoamlyMotion.appleSpring,
                            ),

                        const SizedBox(height: 18),

                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(
                            children: categories.map((cat) {
                              final (key, label, icon) = cat;
                              return Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: TravelCategoryPill(
                                  label: label,
                                  icon: icon,
                                  selected: _selectedCategory == key,
                                  onTap: () =>
                                      setState(() => _selectedCategory = key),
                                ),
                              );
                            }).toList(),
                          ),
                        ),

                        const SizedBox(height: 22),

                        Row(
                          children: [
                            Text(
                              isVi ? 'Đề xuất cho bạn' : 'Recommended',
                              style: textTheme.headlineSmall,
                            ),
                            const Spacer(),
                            ApplePressable(
                              onTap: () => context.go('/plan'),
                              child: Text(
                                isVi ? 'Xem tất cả' : 'See all',
                                style: textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        AnimatedSwitcher(
                          duration: RoamlyMotion.medium,
                          switchInCurve: RoamlyMotion.gentleOut,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: Tween<double>(begin: 0.965, end: 1.0)
                                    .animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: _FeaturedDestinationCard(
                            key: ValueKey(featured.tripId),
                            trip: featured,
                            isFavorite: favorites.contains(featured.tripId),
                            onToggleFavorite: () {
                              RoamlyHaptics.light();
                              ref
                                  .read(favoritesProvider.notifier)
                                  .toggle(featured.tripId);
                            },
                            onTap: () =>
                                context.push('/trip/${featured.tripId}'),
                          ),
                        )
                            .animate()
                            .fadeIn(duration: 380.ms)
                            .scale(
                              begin: const Offset(0.985, 0.985),
                              end: const Offset(1, 1),
                              curve: RoamlyMotion.appleSpring,
                            ),

                        const SizedBox(height: 22),

                        Row(
                          children: [
                            Text(
                              l10n.savedTripsTitle,
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppleColors.subtleField(context),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${savedTrips.length}',
                                style: textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (savedTrips.length > 3)
                              ApplePressable(
                                onTap: () => _openAllTripsLibrary(
                                  context,
                                  storedTrips,
                                  isVi,
                                ),
                                child: Text(
                                  isVi ? 'Xem tất cả' : 'See all',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppleColors.label(context),
                                  ),
                                ),
                              )
                            else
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
                                  l10n.offlineReady,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppleColors.obsidian,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        ...(q.isEmpty && !_favoritesOnly
                                ? savedTrips.take(3)
                                : savedTrips)
                            .map(
                          (trip) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Dismissible(
                              key: ValueKey('home-trip-${trip.tripId}'),
                              direction: storedTrips.length > 1
                                  ? DismissDirection.endToStart
                                  : DismissDirection.none,
                              confirmDismiss: (_) => showRoamlyConfirmDialog(
                                context: context,
                                title: isVi ? 'Xóa chuyến đi?' : 'Delete Trip?',
                                message: isVi
                                    ? 'Chuyến "${trip.title}" sẽ bị xóa khỏi danh sách của bạn.'
                                    : '"${trip.title}" will be removed from your trips.',
                                cancelLabel: isVi ? 'Hủy' : 'Cancel',
                                confirmLabel: isVi ? 'Xóa' : 'Delete',
                              ),
                              onDismissed: (_) {
                                ref
                                    .read(tripsStoreProvider.notifier)
                                    .deleteTrip(trip.tripId);
                              },
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 22),
                                decoration: ShapeDecoration(
                                  color: AppleColors.coral,
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                ),
                                child: const AppIcon(
                                  icon: RoamlyIcons.trash,
                                  size: 22,
                                  style: AppIconStyle.duotone,
                                  color: Colors.white,
                                ),
                              ),
                              child: _CompactSavedTripCard(
                                trip: trip,
                                isVi: isVi,
                                isFavorite: favorites.contains(trip.tripId),
                                onToggleFavorite: () {
                                  RoamlyHaptics.light();
                                  ref
                                      .read(favoritesProvider.notifier)
                                      .toggle(trip.tripId);
                                },
                                onTap: () =>
                                    context.push('/trip/${trip.tripId}'),
                              ),
                            ),
                          ),
                        ),

                        if (q.isEmpty &&
                            !_favoritesOnly &&
                            savedTrips.length > 3)
                          ApplePressable(
                            onTap: () => _openAllTripsLibrary(
                              context,
                              storedTrips,
                              isVi,
                            ),
                            scale: 0.985,
                            child: EditorialCard(
                              borderRadius: 20,
                              elevated: false,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    isVi
                                        ? 'Xem toàn bộ ${savedTrips.length} chuyến đi'
                                        : 'View all ${savedTrips.length} trips',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  AppIcon(
                                    icon: RoamlyIcons.arrowRight,
                                    size: 14,
                                    style: AppIconStyle.regular,
                                    color: AppleColors.label(context),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          ),
        ],
      ),
    );
  }

  void _openAllTripsLibrary(
    BuildContext context,
    List<TripDetailModel> initialTrips,
    bool isVi,
  ) {
    RoamlyHaptics.selection();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AllTripsLibrarySheet(isVi: isVi),
    );
  }
}

class _AllTripsLibrarySheet extends ConsumerStatefulWidget {
  const _AllTripsLibrarySheet({required this.isVi});
  final bool isVi;

  @override
  ConsumerState<_AllTripsLibrarySheet> createState() =>
      _AllTripsLibrarySheetState();
}

class _AllTripsLibrarySheetState extends ConsumerState<_AllTripsLibrarySheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedFilter = 'all'; // 'all' | 'fav' | '<city>'
  bool _sortByCostAsc = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final isDark = AppleColors.isDark(context);
    final trips = ref.watch(tripsStoreProvider);
    final favorites = ref.watch(favoritesProvider);
    final q = _query.trim().toLowerCase();

    // Dynamic unique destinations for clean 1-tap city filtering
    final cities = <String>[];
    for (final t in trips) {
      if (!cities.contains(t.destinationName)) {
        cities.add(t.destinationName);
      }
    }

    final visible = trips.where((t) {
      if (_selectedFilter == 'fav' && !favorites.contains(t.tripId)) {
        return false;
      }
      if (_selectedFilter != 'all' &&
          _selectedFilter != 'fav' &&
          t.destinationName != _selectedFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return t.title.toLowerCase().contains(q) ||
            t.destinationName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    if (_sortByCostAsc) {
      visible.sort(
        (a, b) => a.totalEstimatedCost.compareTo(b.totalEstimatedCost),
      );
    }

    final filterItems = <(String, String)>[
      ('all', isVi ? 'Tất cả (${trips.length})' : 'All (${trips.length})'),
      ('fav', isVi ? 'Yêu thích' : 'Saved'),
      ...cities.map((c) => (c, c)),
    ];

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.52,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: AppleColors.groupedBg(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.9),
              width: 0.9,
            ),
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppleColors.tertiaryLabel(ctx),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        isVi ? 'Chuyến đi của bạn' : 'Your Trips',
                        style: Theme.of(ctx).textTheme.headlineSmall,
                      ),
                      const Spacer(),
                      ApplePressable(
                        onTap: () {
                          RoamlyHaptics.selection();
                          setState(() => _sortByCostAsc = !_sortByCostAsc);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _sortByCostAsc
                                ? AppleColors.lime
                                : AppleColors.card(ctx),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                icon: RoamlyIcons.filter,
                                size: 13,
                                style: AppIconStyle.regular,
                                color: _sortByCostAsc
                                    ? AppleColors.obsidian
                                    : AppleColors.secondaryLabel(ctx),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _sortByCostAsc
                                    ? (isVi ? 'Giá thấp' : 'Lowest cost')
                                    : (isVi ? 'Mới nhất' : 'Recent'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _sortByCostAsc
                                      ? AppleColors.obsidian
                                      : AppleColors.label(ctx),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Full-width spacious Search Bar
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: ShapeDecoration(
                      color: AppleColors.card(ctx),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Row(
                      children: [
                        AppIcon(
                          icon: RoamlyIcons.search,
                          size: 16,
                          style: AppIconStyle.regular,
                          color: AppleColors.secondaryLabel(ctx),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: isVi
                                  ? 'Tìm theo tên chuyến đi hoặc thành phố...'
                                  : 'Search trips or destinations...',
                              hintStyle: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            child: Icon(
                              Icons.close_rounded,
                              size: 17,
                              color: AppleColors.secondaryLabel(ctx),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Clean horizontal Filter Pill Rail (All / Favorites / Dynamic Cities)
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: filterItems.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 7),
                      itemBuilder: (ctx, idx) {
                        final (key, label) = filterItems[idx];
                        final active = _selectedFilter == key;
                        return ApplePressable(
                          onTap: () {
                            RoamlyHaptics.selection();
                            setState(() => _selectedFilter = key);
                          },
                          scale: 0.95,
                          child: AnimatedContainer(
                            duration: RoamlyMotion.feedback,
                            curve: RoamlyMotion.easeOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? (isDark
                                      ? AppleColors.lime
                                      : AppleColors.obsidian)
                                  : AppleColors.card(ctx),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: active
                                    ? Colors.transparent
                                    : AppleColors.separator(ctx),
                                width: 0.6,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (key == 'fav') ...[
                                  AppIcon(
                                    icon: RoamlyIcons.heart,
                                    size: 13,
                                    style: active
                                        ? AppIconStyle.fill
                                        : AppIconStyle.regular,
                                    color: active
                                        ? (isDark
                                            ? AppleColors.obsidian
                                            : AppleColors.lime)
                                        : AppleColors.coral,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: active
                                        ? (isDark
                                            ? AppleColors.obsidian
                                            : Colors.white)
                                        : AppleColors.label(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: Text(
                        isVi
                            ? 'Không có chuyến đi phù hợp bộ lọc'
                            : 'No trips match this filter',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, i) {
                        final trip = visible[i];
                        return Dismissible(
                          key: ValueKey('lib-trip-${trip.tripId}'),
                          direction: trips.length > 1
                              ? DismissDirection.endToStart
                              : DismissDirection.none,
                          confirmDismiss: (_) => showRoamlyConfirmDialog(
                            context: ctx,
                            title: isVi ? 'Xóa chuyến đi?' : 'Delete Trip?',
                            message: isVi
                                ? 'Chuyến "${trip.title}" sẽ bị xóa vĩnh viễn.'
                                : '"${trip.title}" will be permanently removed.',
                            cancelLabel: isVi ? 'Hủy' : 'Cancel',
                            confirmLabel: isVi ? 'Xóa' : 'Delete',
                          ),
                          onDismissed: (_) {
                            ref
                                .read(tripsStoreProvider.notifier)
                                .deleteTrip(trip.tripId);
                          },
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 22),
                            decoration: ShapeDecoration(
                              color: AppleColors.coral,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            child: const AppIcon(
                              icon: RoamlyIcons.trash,
                              size: 22,
                              style: AppIconStyle.duotone,
                              color: Colors.white,
                            ),
                          ),
                          child: _CompactSavedTripCard(
                            trip: trip,
                            isVi: isVi,
                            isFavorite: favorites.contains(trip.tripId),
                            onToggleFavorite: () {
                              RoamlyHaptics.light();
                              ref
                                  .read(favoritesProvider.notifier)
                                  .toggle(trip.tripId);
                            },
                            onTap: () {
                              Navigator.of(ctx).pop();
                              context.push('/trip/${trip.tripId}');
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserAvatarWithPro extends StatelessWidget {
  const _UserAvatarWithPro({required this.isPro});

  final bool isPro;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 48,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.8),
              image: const DecorationImage(
                image: AssetImage('assets/images/hoian_thumb.jpg'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: ShapeDecoration(
                color: isPro ? AppleColors.lime : AppleColors.obsidian,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(
                isPro ? 'Pro' : 'Free',
                style: TextStyle(
                  color: isPro ? AppleColors.obsidian : Colors.white,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightedHeadline extends StatelessWidget {
  const _HighlightedHeadline({
    required this.lineOne,
    required this.highlightedWord,
    required this.trailingWord,
  });

  final String lineOne;
  final String highlightedWord;
  final String trailingWord;

  @override
  Widget build(BuildContext context) {
    final baseStyle = Theme.of(context).textTheme.displaySmall?.copyWith(
          fontSize: 32,
          fontWeight: FontWeight.w400,
          height: 1.2,
          letterSpacing: -0.8,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lineOne, style: baseStyle),
        const SizedBox(height: 2),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
              decoration: ShapeDecoration(
                color: AppleColors.lime,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                highlightedWord,
                style: baseStyle?.copyWith(
                  color: AppleColors.obsidian,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(trailingWord, style: baseStyle),
          ],
        ),
      ],
    );
  }
}

class _FeaturedDestinationCard extends StatelessWidget {
  const _FeaturedDestinationCard({
    super.key,
    required this.trip,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final _TripShowcase trip;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final imageShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(22),
    );
    final textTheme = Theme.of(context).textTheme;

    return ApplePressable(
      onTap: onTap,
      scale: 0.985,
      child: EditorialCard(
        borderRadius: 28,
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: 192,
              child: ClipPath(
                clipper: ShapeBorderClipper(shape: imageShape),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(trip.imageAsset, fit: BoxFit.cover),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: ShapeDecoration(
                          color: Colors.white.withValues(alpha: 0.95),
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AppIcon(
                              icon: RoamlyIcons.star,
                              size: 14,
                              style: AppIconStyle.fill,
                              color: AppleColors.starYellow,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              trip.rating,
                              style: const TextStyle(
                                color: AppleColors.obsidian,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: CircleIconButton(
                        icon: RoamlyIcons.heart,
                        size: 38,
                        iconSize: 18,
                        useGlass: false,
                        backgroundColor: Colors.white.withValues(alpha: 0.96),
                        iconStyle: isFavorite
                            ? AppIconStyle.fill
                            : AppIconStyle.regular,
                        iconColor: AppleColors.obsidian,
                        onTap: onToggleFavorite,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: ShapeDecoration(
                color: AppleColors.subtleField(context),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppleColors.card(context),
                    ),
                    child: Center(
                      child: AppIcon(
                        icon: trip.categoryIcon,
                        size: 18,
                        style: AppIconStyle.duotone,
                        color: AppleColors.label(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trip.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${trip.location} · ${trip.daysLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    trip.budgetLabel,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSavedTripCard extends ConsumerWidget {
  const _CompactSavedTripCard({
    required this.trip,
    required this.isVi,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final TripDetailModel trip;
  final bool isVi;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final thumbShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(18),
    );
    final textTheme = Theme.of(context).textTheme;
    final daysCount = trip.days.length;
    final stopCount = trip.days.fold<int>(0, (s, d) => s + d.activities.length);

    return ApplePressable(
      onTap: onTap,
      scale: 0.99,
      child: EditorialCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: ClipPath(
                clipper: ShapeBorderClipper(shape: thumbShape),
                child: Image.asset(trip.heroAsset, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppIcon(
                        icon: RoamlyIcons.check,
                        size: 13,
                        style: AppIconStyle.fill,
                        color: AppleColors.green,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isVi
                            ? '$daysCount ngày · $stopCount địa điểm'
                            : '$daysCount days · $stopCount stops',
                        style: textTheme.labelMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    trip.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    trip.startDate != null
                        ? '${trip.destinationName} · ${trip.startDate!.day.toString().padLeft(2, "0")}/${trip.startDate!.month.toString().padLeft(2, "0")}'
                        : trip.destinationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CircleIconButton(
                  icon: RoamlyIcons.heart,
                  size: 34,
                  iconSize: 16,
                  useGlass: false,
                  backgroundColor: AppleColors.subtleField(context),
                  iconStyle:
                      isFavorite ? AppIconStyle.fill : AppIconStyle.regular,
                  iconColor: isFavorite
                      ? AppleColors.coral
                      : AppleColors.label(context),
                  onTap: onToggleFavorite,
                ),
                const SizedBox(height: 8),
                Text(
                  currency.formatFromVnd(trip.totalEstimatedCost, isVi: isVi),
                  style: textTheme.titleMedium?.copyWith(fontSize: 14),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
