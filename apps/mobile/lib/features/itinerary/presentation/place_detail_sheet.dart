import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/services/currency_service.dart';
import '../domain/trip_models.dart';

/// Opens a full-featured Apple-style Place Detail sheet with:
/// - Destination/Category hero photo header
/// - Opening hours, address, AI rationale, verified badge, multi-currency cost
/// - External turn-by-turn directions (Apple Maps & Google Maps via url_launcher)
/// - Move Activity to another Day selector
/// - Inline personal notes editor & "Visited" completion toggle
/// - Direct actions for AI Swap, Edit, or Delete
Future<void> showPlaceDetailSheet({
  required BuildContext context,
  required TripActivityModel activity,
  required String destinationName,
  required bool isVi,
  required ValueChanged<TripActivityModel> onSaveChanges,
  String? heroAsset,
  int? currentDayNumber,
  int totalDays = 1,
  ValueChanged<int>? onMoveToDay,
  VoidCallback? onAiSwap,
  VoidCallback? onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _PlaceDetailSheetBody(
      activity: activity,
      destinationName: destinationName,
      isVi: isVi,
      onSaveChanges: onSaveChanges,
      heroAsset: heroAsset,
      currentDayNumber: currentDayNumber,
      totalDays: totalDays,
      onMoveToDay: onMoveToDay,
      onAiSwap: onAiSwap,
      onDelete: onDelete,
    ),
  );
}

class _PlaceDetailSheetBody extends ConsumerStatefulWidget {
  const _PlaceDetailSheetBody({
    required this.activity,
    required this.destinationName,
    required this.isVi,
    required this.onSaveChanges,
    this.heroAsset,
    this.currentDayNumber,
    this.totalDays = 1,
    this.onMoveToDay,
    this.onAiSwap,
    this.onDelete,
  });

  final TripActivityModel activity;
  final String destinationName;
  final bool isVi;
  final ValueChanged<TripActivityModel> onSaveChanges;
  final String? heroAsset;
  final int? currentDayNumber;
  final int totalDays;
  final ValueChanged<int>? onMoveToDay;
  final VoidCallback? onAiSwap;
  final VoidCallback? onDelete;

  @override
  ConsumerState<_PlaceDetailSheetBody> createState() =>
      _PlaceDetailSheetBodyState();
}

class _PlaceDetailSheetBodyState extends ConsumerState<_PlaceDetailSheetBody> {
  late final TextEditingController _notesController;
  late final TextEditingController _titleController;
  late final TextEditingController _timeController;
  late final TextEditingController _costController;
  late bool _isCompleted;
  bool _editingFields = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.activity.notes ?? '');
    _titleController = TextEditingController(text: widget.activity.title);
    _timeController = TextEditingController(text: widget.activity.startTime);
    _costController = TextEditingController(
      text: widget.activity.estimatedCost.round().toString(),
    );
    _isCompleted = widget.activity.isCompleted;
  }

  @override
  void dispose() {
    _notesController.dispose();
    _titleController.dispose();
    _timeController.dispose();
    _costController.dispose();
    super.dispose();
  }

  Future<void> _openDirections({required bool appleMaps}) async {
    RoamlyHaptics.light();
    final lat = widget.activity.latitude;
    final lng = widget.activity.longitude;
    final uri = appleMaps
        ? Uri.parse('https://maps.apple.com/?daddr=$lat,$lng&dirflg=d')
        : Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
          );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            widget.isVi
                ? 'Không mở được ứng dụng bản đồ trên thiết bị này.'
                : 'Could not launch external maps app on this device.',
          ),
        ),
      );
    }
  }

  String _openingHoursEstimate(String cat, bool isVi) {
    return switch (cat) {
      'food' => isVi ? '07:00 – 22:00 · Mở cửa hàng ngày' : '07:00 – 22:00 · Daily',
      'cafe' => isVi ? '07:30 – 22:30 · Đẹp nhất sáng & chiều' : '07:30 – 22:30 · Best AM/Sunset',
      'nature' => isVi ? '05:30 – 18:00 · Ngoài trời' : '05:30 – 18:00 · Outdoor',
      'culture' => isVi ? '08:00 – 17:30 · Tham quan di sản' : '08:00 – 17:30 · Heritage',
      _ => isVi ? '08:00 – 21:00' : '08:00 – 21:00',
    };
  }

  void _saveAndClose() {
    RoamlyHaptics.medium();
    final parsedCost =
        double.tryParse(_costController.text.replaceAll(RegExp(r'[^0-9.]'), '')) ??
            widget.activity.estimatedCost;
    final timeStr = RegExp(r'^\d{2}:\d{2}$').hasMatch(_timeController.text.trim())
        ? _timeController.text.trim()
        : widget.activity.startTime;

    final updated = widget.activity.copyWith(
      title: _titleController.text.trim().isEmpty
          ? widget.activity.title
          : _titleController.text.trim(),
      startTime: timeStr,
      estimatedCost: parsedCost,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      isCompleted: _isCompleted,
    );
    widget.onSaveChanges(updated);
    Navigator.of(context).pop();
  }

  String _resolvedHeroAsset() {
    if (widget.heroAsset != null && widget.heroAsset!.isNotEmpty) {
      return widget.heroAsset!;
    }
    final lower = widget.destinationName.toLowerCase();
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

  String _categoryLabel(String cat, bool isVi) {
    return switch (cat) {
      'food' => isVi ? 'Ẩm thực' : 'Dining',
      'cafe' => isVi ? 'Cà phê' : 'Cafe',
      'nature' => isVi ? 'Thiên nhiên' : 'Nature',
      'culture' => isVi ? 'Văn hóa' : 'Culture',
      'stay' => isVi ? 'Lưu trú' : 'Stay',
      _ => isVi ? 'Tham quan' : 'Sightseeing',
    };
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final textTheme = Theme.of(context).textTheme;
    final currency = ref.watch(currencyProvider);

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
              // Destination & Category Hero Photo Header
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 126,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(_resolvedHeroAsset(), fit: BoxFit.cover),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.14),
                              Colors.black.withValues(alpha: 0.56),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppleColors.obsidian.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                icon: categoryIcon(widget.activity.category),
                                size: 12,
                                style: AppIconStyle.duotone,
                                color: AppleColors.lime,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _categoryLabel(widget.activity.category, isVi),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.activity.isVerified)
                        Positioned(
                          right: 12,
                          top: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppleColors.lime,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const AppIcon(
                                  icon: RoamlyIcons.check,
                                  size: 11,
                                  style: AppIconStyle.fill,
                                  color: AppleColors.obsidian,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isVi ? 'Đã xác thực' : 'Verified',
                                  style: const TextStyle(
                                    color: AppleColors.obsidian,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 10,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.destinationName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.90),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Text(
                              currency.formatFromVnd(
                                widget.activity.estimatedCost,
                                isVi: isVi,
                              ),
                              style: const TextStyle(
                                color: AppleColors.lime,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppleColors.lime,
                    ),
                    child: Center(
                      child: AppIcon(
                        icon: categoryIcon(widget.activity.category),
                        size: 20,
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
                          widget.activity.title,
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.activity.startTime} · ${widget.activity.durationMins} ${isVi ? "phút" : "mins"} · ${currency.formatFromVnd(widget.activity.estimatedCost, isVi: isVi)}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  CircleIconButton(
                    icon: RoamlyIcons.settings,
                    size: 36,
                    iconSize: 16,
                    useGlass: false,
                    backgroundColor: AppleColors.subtleField(context),
                    onTap: () =>
                        setState(() => _editingFields = !_editingFields),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Address & Hours info box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: ShapeDecoration(
                  color: AppleColors.subtleField(context),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        AppIcon(
                          icon: RoamlyIcons.location,
                          size: 16,
                          style: AppIconStyle.duotone,
                          color: AppleColors.secondaryLabel(context),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.activity.address ?? widget.destinationName,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppleColors.label(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        AppIcon(
                          icon: RoamlyIcons.clock,
                          size: 16,
                          style: AppIconStyle.duotone,
                          color: AppleColors.secondaryLabel(context),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _openingHoursEstimate(
                              widget.activity.category,
                              isVi,
                            ),
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    if (widget.activity.aiRationale != null &&
                        widget.activity.aiRationale!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppIcon(
                            icon: RoamlyIcons.sparkle,
                            size: 16,
                            style: AppIconStyle.duotone,
                            color: AppleColors.obsidian,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.activity.aiRationale!,
                              style: textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // External Navigation Buttons (Apple Maps & Google Maps)
              Row(
                children: [
                  Expanded(
                    child: ApplePressable(
                      onTap: () => _openDirections(appleMaps: true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: ShapeDecoration(
                          color: AppleColors.obsidian,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AppIcon(
                              icon: RoamlyIcons.compass,
                              size: 16,
                              style: AppIconStyle.duotone,
                              color: AppleColors.lime,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Apple Maps',
                              style: textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ApplePressable(
                      onTap: () => _openDirections(appleMaps: false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: ShapeDecoration(
                          color: AppleColors.subtleField(context),
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppIcon(
                              icon: RoamlyIcons.map,
                              size: 16,
                              style: AppIconStyle.duotone,
                              color: AppleColors.label(context),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Google Maps',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppleColors.label(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (_editingFields) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: isVi ? 'Tên địa điểm' : 'Place Title',
                    filled: true,
                    fillColor: AppleColors.subtleField(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _timeController,
                        decoration: InputDecoration(
                          labelText: isVi ? 'Giờ (HH:MM)' : 'Time (HH:MM)',
                          filled: true,
                          fillColor: AppleColors.subtleField(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _costController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: isVi ? 'Chi phí (VND)' : 'Cost (VND)',
                          filled: true,
                          fillColor: AppleColors.subtleField(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 12),

              if (widget.totalDays > 1 && widget.onMoveToDay != null) ...[
                Text(
                  isVi ? 'Chuyển sang ngày khác' : 'Move to another day',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(widget.totalDays, (idx) {
                      final dayNum = idx + 1;
                      final isCurrent = dayNum == widget.currentDayNumber;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ApplePressable(
                          onTap: isCurrent
                              ? null
                              : () {
                                  RoamlyHaptics.selection();
                                  Navigator.of(context).pop();
                                  widget.onMoveToDay?.call(dayNum);
                                },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? AppleColors.obsidian
                                  : AppleColors.subtleField(context),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isVi ? 'Ngày $dayNum' : 'Day $dayNum',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isCurrent
                                    ? AppleColors.lime
                                    : AppleColors.label(context),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Visited toggle + Personal Notes
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isVi ? 'Đánh dấu đã ghé qua' : 'Mark as visited',
                        style: textTheme.titleSmall,
                      ),
                    ),
                    RoamlyModernSwitch(
                      value: _isCompleted,
                      onChanged: (v) => setState(() => _isCompleted = v),
                    ),
                  ],
                ),
              ),
              TextField(
                controller: _notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: isVi
                      ? 'Ghi chú cá nhân (vd: đặt bàn trước 1 tiếng, gửi xe cổng sau)...'
                      : 'Personal notes (e.g. reserve table, parking tips)...',
                  filled: true,
                  fillColor: AppleColors.subtleField(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),

              const SizedBox(height: 14),

              LimePrimaryButton(
                icon: RoamlyIcons.check,
                label: isVi ? 'Lưu thay đổi' : 'Save Changes',
                onPressed: _saveAndClose,
              ),

              if (widget.onAiSwap != null || widget.onDelete != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (widget.onAiSwap != null)
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onAiSwap?.call();
                          },
                          icon: AppIcon(
                            icon: RoamlyIcons.magicWand,
                            size: 16,
                            style: AppIconStyle.duotone,
                            color: AppleColors.label(context),
                          ),
                          label: Text(
                            isVi ? 'AI đổi điểm khác' : 'AI Swap',
                            style: TextStyle(color: AppleColors.label(context)),
                          ),
                        ),
                      ),
                    if (widget.onDelete != null)
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onDelete?.call();
                          },
                          icon: const AppIcon(
                            icon: RoamlyIcons.trash,
                            size: 16,
                            style: AppIconStyle.duotone,
                            color: AppleColors.coral,
                          ),
                          label: Text(
                            isVi ? 'Xóa khỏi ngày' : 'Remove',
                            style: const TextStyle(color: AppleColors.coral),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
