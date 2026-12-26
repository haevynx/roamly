import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/app_icon.dart';
import '../../../core/design_system/liquid_glass.dart';
import '../../../core/design_system/roamly_motion.dart';
import '../../../core/design_system/roamly_theme.dart';
import '../../../core/services/currency_service.dart';
import '../../../core/storage/roamly_local_db.dart';
import '../../auth/presentation/auth_provider.dart';
import '../domain/trip_models.dart';
import 'trips_provider.dart';

/// 1. BUDGET & GROUP EXPENSE SPLIT TAB (SQLite + FastAPI backed)
class TripBudgetTab extends ConsumerStatefulWidget {
  const TripBudgetTab({
    super.key,
    required this.trip,
    required this.isVi,
  });

  final TripDetailModel trip;
  final bool isVi;

  @override
  ConsumerState<TripBudgetTab> createState() => _TripBudgetTabState();
}

class _TripBudgetTabState extends ConsumerState<TripBudgetTab> {
  List<ExpenseItemModel> _expenses = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final local = await RoamlyLocalDb.instance.loadExpenses(widget.trip.tripId);
    if (mounted) {
      setState(() {
        _expenses = local;
        _loading = false;
      });
    }
    if (widget.trip.isPersistedOnServer) {
      try {
        final remote = await ref
            .read(apiClientProvider)
            .listExpenses(widget.trip.tripId);
        if (mounted && remote.isNotEmpty) {
          setState(() => _expenses = remote);
          for (final e in remote) {
            await RoamlyLocalDb.instance.saveExpense(e);
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _openAddExpenseSheet() async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final paidByCtrl = TextEditingController(
      text: ref.read(authProvider).profile.fullName ?? 'Aurora',
    );
    String category = 'food';
    int splitBetween = widget.trip.travelersCount.clamp(1, 12);

    final created = await showModalBottomSheet<ExpenseItemModel>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final cats = [
            ('food', widget.isVi ? 'Ăn uống' : 'Food'),
            ('stay', widget.isVi ? 'Lưu trú' : 'Stay'),
            ('transport', widget.isVi ? 'Di chuyển' : 'Transport'),
            ('ticket', widget.isVi ? 'Vé' : 'Tickets'),
            ('shopping', widget.isVi ? 'Mua sắm' : 'Shopping'),
          ];
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              0,
              14,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: EditorialCard(
              borderRadius: 30,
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
                    widget.isVi ? 'Ghi khoản chi mới' : 'Log New Expense',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      hintText: widget.isVi
                          ? 'Tên khoản chi (vd: Lẩu gà lá é, Grab sân bay)...'
                          : 'Expense title (e.g. Seafood dinner, Grab)...',
                      filled: true,
                      fillColor: AppleColors.subtleField(ctx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: widget.isVi ? 'Số tiền (VND)' : 'Amount',
                            filled: true,
                            fillColor: AppleColors.subtleField(ctx),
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
                          controller: paidByCtrl,
                          decoration: InputDecoration(
                            hintText: widget.isVi ? 'Người trả' : 'Paid by',
                            filled: true,
                            fillColor: AppleColors.subtleField(ctx),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: cats.map((c) {
                      final active = category == c.$1;
                      return ApplePressable(
                        onTap: () => setSheetState(() => category = c.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppleColors.obsidian
                                : AppleColors.subtleField(ctx),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            c.$2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: active
                                  ? AppleColors.lime
                                  : AppleColors.label(ctx),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        widget.isVi ? 'Chia đều cho:' : 'Split between:',
                        style: Theme.of(ctx).textTheme.bodyMedium,
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          if (splitBetween > 1) {
                            setSheetState(() => splitBetween--);
                          }
                        },
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text(
                        '$splitBetween ${widget.isVi ? "người" : "ppl"}',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      IconButton(
                        onPressed: () {
                          if (splitBetween < 20) {
                            setSheetState(() => splitBetween++);
                          }
                        },
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LimePrimaryButton(
                    icon: RoamlyIcons.plus,
                    label: widget.isVi ? 'Lưu khoản chi' : 'Save Expense',
                    onPressed: () {
                      final amt = double.tryParse(
                            amountCtrl.text.replaceAll(RegExp(r'[^0-9.]'), ''),
                          ) ??
                          0;
                      if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
                      Navigator.of(ctx).pop(
                        ExpenseItemModel(
                          id: 'exp-${DateTime.now().microsecondsSinceEpoch}',
                          tripId: widget.trip.tripId,
                          title: titleCtrl.text.trim(),
                          category: category,
                          amount: amt,
                          currency: widget.trip.currency,
                          paidBy: paidByCtrl.text.trim().isEmpty
                              ? 'Me'
                              : paidByCtrl.text.trim(),
                          splitBetween: splitBetween,
                          expenseDate: DateTime.now()
                              .toIso8601String()
                              .split('T')
                              .first,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (created == null || !mounted) return;
    ExpenseItemModel persisted = created;
    if (widget.trip.isPersistedOnServer) {
      try {
        persisted = await ref.read(apiClientProvider).createExpense(created);
      } catch (_) {}
    }
    await RoamlyLocalDb.instance.saveExpense(persisted);
    if (mounted) {
      setState(() => _expenses = [persisted, ..._expenses]);
    }
  }

  Future<void> _deleteExpense(ExpenseItemModel item) async {
    setState(() => _expenses = _expenses.where((e) => e.id != item.id).toList());
    await RoamlyLocalDb.instance.deleteExpense(item.id);
    if (widget.trip.isPersistedOnServer) {
      try {
        await ref
            .read(apiClientProvider)
            .deleteExpense(widget.trip.tripId, item.id);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final textTheme = Theme.of(context).textTheme;
    final currency = ref.watch(currencyProvider);
    final totalSpent = _expenses.fold<double>(0, (s, e) => s + e.amount);
    final budget = widget.trip.budgetAmount > 0
        ? widget.trip.budgetAmount
        : (widget.trip.totalEstimatedCost > 0
            ? widget.trip.totalEstimatedCost
            : 3500000);
    final ratio = (totalSpent / budget).clamp(0.0, 1.0);
    final perPersonTotal = totalSpent / widget.trip.travelersCount.clamp(1, 20);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EditorialCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    isVi ? 'Thực chi / Ngân sách' : 'Actual vs Budget',
                    style: textTheme.labelMedium,
                  ),
                  const Spacer(),
                  Text(
                    '${(ratio * 100).round()}%',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ratio > 0.9
                          ? AppleColors.coral
                          : AppleColors.label(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    currency.formatFromVnd(totalSpent, isVi: isVi),
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '/ ${currency.formatFromVnd(budget, isVi: isVi)}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: ratio,
                  backgroundColor: AppleColors.subtleField(context),
                  valueColor: AlwaysStoppedAnimation(
                    ratio > 0.9 ? AppleColors.coral : AppleColors.lime,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    isVi
                        ? 'Dự kiến lịch trình: ${currency.formatFromVnd(widget.trip.totalEstimatedCost, isVi: isVi)}'
                        : 'Itinerary est: ${currency.formatFromVnd(widget.trip.totalEstimatedCost, isVi: isVi)}',
                    style: textTheme.bodySmall,
                  ),
                  const Spacer(),
                  Text(
                    isVi
                        ? '~${currency.formatFromVnd(perPersonTotal, isVi: isVi)}/người'
                        : '~${currency.formatFromVnd(perPersonTotal, isVi: isVi)}/person',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LimePrimaryButton(
          icon: RoamlyIcons.plus,
          label: isVi ? 'Ghi khoản chi / Chia tiền nhóm' : 'Add Expense & Split',
          onPressed: _openAddExpenseSheet,
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: CircularProgressIndicator.adaptive())
        else if (_expenses.isEmpty)
          EditorialCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text(
                isVi
                    ? 'Chưa có khoản chi nào. Ghi lại bữa ăn, vé xe để Roamly tự tính chia tiền nhóm!'
                    : 'No expenses logged yet. Add meals or tickets to track budget & group split!',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ),
          )
        else
          ..._expenses.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EditorialCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppleColors.subtleField(context),
                      ),
                      child: Center(
                        child: AppIcon(
                          icon: categoryIcon(e.category),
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
                          Text(e.title, style: textTheme.titleSmall),
                          Text(
                            '${e.paidBy} · ${isVi ? "Chia ${e.splitBetween} người" : "Split ${e.splitBetween}"} (${currency.formatFromVnd(e.perPersonAmount, isVi: isVi)}/ng)',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          currency.formatFromVnd(e.amount, isVi: isVi),
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _deleteExpense(e),
                          child: const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: AppIcon(
                              icon: RoamlyIcons.trash,
                              size: 14,
                              style: AppIconStyle.regular,
                              color: AppleColors.coral,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 2. SMART PACKING CHECKLIST TAB (AI Destination-Aware + SQLite + FastAPI)
class TripPackingTab extends ConsumerStatefulWidget {
  const TripPackingTab({
    super.key,
    required this.trip,
    required this.isVi,
  });

  final TripDetailModel trip;
  final bool isVi;

  @override
  ConsumerState<TripPackingTab> createState() => _TripPackingTabState();
}

class _TripPackingTabState extends ConsumerState<TripPackingTab> {
  List<PackingItemModel> _items = [];
  bool _generating = false;
  final _addCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final local = await RoamlyLocalDb.instance.loadPacking(widget.trip.tripId);
    if (mounted) setState(() => _items = local);
    if (widget.trip.isPersistedOnServer) {
      try {
        final remote =
            await ref.read(apiClientProvider).listPacking(widget.trip.tripId);
        if (mounted && remote.isNotEmpty) {
          setState(() => _items = remote);
          await RoamlyLocalDb.instance
              .replacePackingForTrip(widget.trip.tripId, remote);
        }
      } catch (_) {}
    }
  }

  Future<void> _generateSmartList() async {
    RoamlyHaptics.medium();
    setState(() => _generating = true);
    try {
      if (widget.trip.isPersistedOnServer) {
        final generated = await ref.read(apiClientProvider).generatePacking(
              widget.trip.tripId,
              locale: widget.isVi ? 'vi-VN' : 'en-US',
            );
        await RoamlyLocalDb.instance
            .replacePackingForTrip(widget.trip.tripId, generated);
        if (mounted) setState(() => _items = generated);
        return;
      }
      throw StateError('local fallback');
    } catch (_) {
      final isVi = widget.isVi;
      final dest = widget.trip.destinationName.toLowerCase();
      final isCold = dest.contains('đà lạt') || dest.contains('sa pa');
      final isBeach = dest.contains('phú quốc') ||
          dest.contains('đà nẵng') ||
          dest.contains('nha trang');
      final defaults = <(String, String)>[
        (isVi ? 'CCCD / Hộ chiếu & vé điện tử' : 'ID / Passport & tickets', 'documents'),
        (isVi ? 'Sạc dự phòng 10.000mAh & dây sạc' : 'Power bank & cables', 'tech'),
        (isVi ? 'Giày đi bộ êm chân' : 'Comfortable walking shoes', 'clothing'),
        (isVi ? 'Thuốc đau đầu, say xe & băng cá nhân' : 'Basic meds & first-aid', 'health'),
        if (isCold) ...[
          (isVi ? 'Áo khoác ấm & khăn choàng' : 'Warm jacket & scarf', 'clothing'),
          (isVi ? 'Ô gấp gọn (đề phòng mưa phùn)' : 'Compact umbrella', 'essentials'),
        ] else if (isBeach) ...[
          (isVi ? 'Kem chống nắng SPF 50+ & kính râm' : 'Sunscreen SPF 50+ & sunglasses', 'health'),
          (isVi ? 'Đồ bơi & dép đi biển' : 'Swimwear & sandals', 'clothing'),
          (isVi ? 'Túi chống nước điện thoại' : 'Waterproof phone pouch', 'tech'),
        ],
      ];
      final existing = _items.map((e) => e.title.toLowerCase()).toSet();
      final next = [
        ..._items,
        for (final (title, cat) in defaults)
          if (!existing.contains(title.toLowerCase()))
            PackingItemModel(
              id: 'pk-${DateTime.now().microsecondsSinceEpoch}-${title.hashCode}',
              tripId: widget.trip.tripId,
              title: title,
              category: cat,
              isPacked: false,
              isAiSuggested: true,
            ),
      ];
      await RoamlyLocalDb.instance
          .replacePackingForTrip(widget.trip.tripId, next);
      if (mounted) setState(() => _items = next);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _addCustom() async {
    final text = _addCtrl.text.trim();
    if (text.isEmpty) return;
    _addCtrl.clear();
    RoamlyHaptics.selection();
    var item = PackingItemModel(
      id: 'pk-${DateTime.now().microsecondsSinceEpoch}',
      tripId: widget.trip.tripId,
      title: text,
      category: 'essentials',
      isPacked: false,
    );
    if (widget.trip.isPersistedOnServer) {
      try {
        item = await ref.read(apiClientProvider).createPackingItem(item);
      } catch (_) {}
    }
    final next = [..._items, item];
    setState(() => _items = next);
    await RoamlyLocalDb.instance.replacePackingForTrip(widget.trip.tripId, next);
  }

  Future<void> _deleteItem(PackingItemModel item) async {
    RoamlyHaptics.light();
    final next = _items.where((e) => e.id != item.id).toList();
    setState(() => _items = next);
    await RoamlyLocalDb.instance
        .replacePackingForTrip(widget.trip.tripId, next);
    if (widget.trip.isPersistedOnServer) {
      try {
        await ref
            .read(apiClientProvider)
            .deletePackingItem(widget.trip.tripId, item.id);
      } catch (_) {}
    }
  }

  Future<void> _toggleItem(PackingItemModel item) async {
    RoamlyHaptics.selection();
    final updated = item.copyWith(isPacked: !item.isPacked);
    final next =
        _items.map((e) => e.id == item.id ? updated : e).toList();
    setState(() => _items = next);
    await RoamlyLocalDb.instance.replacePackingForTrip(widget.trip.tripId, next);
    if (widget.trip.isPersistedOnServer) {
      try {
        await ref
            .read(apiClientProvider)
            .togglePackingItem(widget.trip.tripId, item.id, updated.isPacked);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final textTheme = Theme.of(context).textTheme;
    final packedCount = _items.where((i) => i.isPacked).length;
    final pct = _items.isEmpty ? 0.0 : packedCount / _items.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EditorialCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    isVi ? 'Tiến độ chuẩn bị hành lý' : 'Packing Progress',
                    style: textTheme.titleSmall,
                  ),
                  const Spacer(),
                  Text(
                    '$packedCount/${_items.length}',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 7,
                  value: pct,
                  backgroundColor: AppleColors.subtleField(context),
                  valueColor: const AlwaysStoppedAnimation(AppleColors.lime),
                ),
              ),
              const SizedBox(height: 12),
              ObsidianLimeCtaButton(
                icon: RoamlyIcons.sparkle,
                loading: _generating,
                label: isVi
                    ? 'AI gợi ý đồ cần mang cho ${widget.trip.destinationName}'
                    : 'AI Generate Packing List',
                onPressed: _generating ? null : _generateSmartList,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _addCtrl,
                onSubmitted: (_) => _addCustom(),
                decoration: InputDecoration(
                  hintText: isVi
                      ? 'Thêm đồ cần mang...'
                      : 'Add packing item...',
                  filled: true,
                  fillColor: AppleColors.card(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleIconButton(
              icon: RoamlyIcons.plus,
              size: 46,
              iconSize: 20,
              useGlass: false,
              backgroundColor: AppleColors.lime,
              iconColor: AppleColors.obsidian,
              onTap: _addCustom,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ApplePressable(
              onTap: () => _toggleItem(item),
              scale: 0.99,
              child: EditorialCard(
                borderRadius: 18,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      item.isPacked
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: item.isPacked
                          ? AppleColors.green
                          : AppleColors.secondaryLabel(context),
                      size: 22,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        item.title,
                        style: textTheme.bodyMedium?.copyWith(
                          decoration: item.isPacked
                              ? TextDecoration.lineThrough
                              : null,
                          color: item.isPacked
                              ? AppleColors.secondaryLabel(context)
                              : AppleColors.label(context),
                        ),
                      ),
                    ),
                    if (item.isAiSuggested) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppleColors.lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'AI',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppleColors.obsidian,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    GestureDetector(
                      onTap: () => _deleteItem(item),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: AppIcon(
                          icon: RoamlyIcons.trash,
                          size: 15,
                          style: AppIconStyle.regular,
                          color: AppleColors.coral,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 3. BOOKING & TICKET VAULT TAB (Flights, Hotels, QR/Confirmation Codes — Offline-ready)
class TripBookingsTab extends ConsumerStatefulWidget {
  const TripBookingsTab({
    super.key,
    required this.trip,
    required this.isVi,
  });

  final TripDetailModel trip;
  final bool isVi;

  @override
  ConsumerState<TripBookingsTab> createState() => _TripBookingsTabState();
}

class _TripBookingsTabState extends ConsumerState<TripBookingsTab> {
  List<BookingItemModel> _bookings = [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final local = await RoamlyLocalDb.instance.loadBookings(widget.trip.tripId);
    if (mounted) setState(() => _bookings = local);
    if (widget.trip.isPersistedOnServer) {
      try {
        final remote =
            await ref.read(apiClientProvider).listBookings(widget.trip.tripId);
        if (mounted && remote.isNotEmpty) {
          setState(() => _bookings = remote);
          for (final b in remote) {
            await RoamlyLocalDb.instance.saveBooking(b);
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _openAddBookingSheet() async {
    final titleCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final timeCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String type = 'hotel';

    final created = await showModalBottomSheet<BookingItemModel>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final types = [
            ('flight', widget.isVi ? 'Máy bay' : 'Flight'),
            ('hotel', widget.isVi ? 'Khách sạn' : 'Hotel'),
            ('activity', widget.isVi ? 'Vé tham quan' : 'Ticket'),
            ('transport', widget.isVi ? 'Xe / Tàu' : 'Transport'),
          ];
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              0,
              14,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: EditorialCard(
              borderRadius: 30,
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
                    widget.isVi
                        ? 'Lưu vé / Mã đặt chỗ'
                        : 'Save Booking / Ticket',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    children: types.map((t) {
                      final active = type == t.$1;
                      return ApplePressable(
                        onTap: () => setSheetState(() => type = t.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppleColors.obsidian
                                : AppleColors.subtleField(ctx),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            t.$2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: active
                                  ? AppleColors.lime
                                  : AppleColors.label(ctx),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      hintText: widget.isVi
                          ? 'Tên (vd: Chuyến bay VN1380, Resort Bãi Kem)...'
                          : 'Title (e.g. Flight VN1380, Beach Resort)...',
                      filled: true,
                      fillColor: AppleColors.subtleField(ctx),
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
                          controller: codeCtrl,
                          decoration: InputDecoration(
                            hintText: widget.isVi
                                ? 'Mã đặt chỗ (PNR)'
                                : 'Confirmation Code',
                            filled: true,
                            fillColor: AppleColors.subtleField(ctx),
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
                          controller: timeCtrl,
                          decoration: InputDecoration(
                            hintText: widget.isVi
                                ? 'Ngày giờ check-in'
                                : 'Check-in time',
                            filled: true,
                            fillColor: AppleColors.subtleField(ctx),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: widget.isVi
                          ? 'Giá tiền (VND, tùy chọn)'
                          : 'Amount (optional)',
                      filled: true,
                      fillColor: AppleColors.subtleField(ctx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  LimePrimaryButton(
                    icon: RoamlyIcons.check,
                    label: widget.isVi ? 'Lưu vào Kho Vé' : 'Save to Vault',
                    onPressed: () {
                      if (titleCtrl.text.trim().isEmpty) return;
                      Navigator.of(ctx).pop(
                        BookingItemModel(
                          id: 'bkg-${DateTime.now().microsecondsSinceEpoch}',
                          tripId: widget.trip.tripId,
                          bookingType: type,
                          title: titleCtrl.text.trim(),
                          confirmationCode: codeCtrl.text.trim().isEmpty
                              ? null
                              : codeCtrl.text.trim().toUpperCase(),
                          startDatetime: timeCtrl.text.trim().isEmpty
                              ? null
                              : timeCtrl.text.trim(),
                          amount: double.tryParse(
                                amountCtrl.text.replaceAll(RegExp(r'[^0-9.]'), ''),
                              ) ??
                              0,
                          currency: widget.trip.currency,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (created == null || !mounted) return;
    BookingItemModel persisted = created;
    if (widget.trip.isPersistedOnServer) {
      try {
        persisted = await ref.read(apiClientProvider).createBooking(created);
      } catch (_) {}
    }
    await RoamlyLocalDb.instance.saveBooking(persisted);
    if (mounted) setState(() => _bookings = [persisted, ..._bookings]);
  }

  Future<void> _deleteBooking(BookingItemModel item) async {
    final confirm = await showRoamlyConfirmDialog(
      context: context,
      title: widget.isVi ? 'Xóa vé / đặt chỗ?' : 'Remove Booking?',
      message: widget.isVi
          ? 'Xóa "${item.title}" khỏi Kho Vé của chuyến đi này?'
          : 'Remove "${item.title}" from your Booking Vault?',
      cancelLabel: widget.isVi ? 'Hủy' : 'Cancel',
      confirmLabel: widget.isVi ? 'Xóa' : 'Remove',
      icon: RoamlyIcons.trash,
      isDestructive: true,
    );
    if (!confirm || !mounted) return;
    RoamlyHaptics.light();
    setState(() => _bookings = _bookings.where((b) => b.id != item.id).toList());
    await RoamlyLocalDb.instance.deleteBooking(item.id);
    if (widget.trip.isPersistedOnServer) {
      try {
        await ref
            .read(apiClientProvider)
            .deleteBooking(widget.trip.tripId, item.id);
      } catch (_) {}
    }
  }

  BookingItemModel _parseBookingLocally(String rawText) {
    final lower = rawText.toLowerCase();
    String type = 'hotel';
    if (lower.contains('flight') ||
        lower.contains('bay') ||
        lower.contains('vn') ||
        lower.contains('vj') ||
        lower.contains('airline')) {
      type = 'flight';
    } else if (lower.contains('xe') ||
        lower.contains('bus') ||
        lower.contains('train') ||
        lower.contains('tàu')) {
      type = 'transport';
    } else if (lower.contains('ticket') ||
        lower.contains('vé') ||
        lower.contains('cáp treo')) {
      type = 'activity';
    }

    final codeMatch = RegExp(
      r'(?:PNR|CODE|MÃ|BOOKING|REF)[:\s#-]*([A-Z0-9]{5,10})',
      caseSensitive: false,
    ).firstMatch(rawText);
    final dateMatch = RegExp(
      r'(\d{4}-\d{2}-\d{2}(?:\s+\d{2}:\d{2})?|\d{1,2}/\d{1,2}/\d{2,4}(?:\s+\d{2}:\d{2})?)',
    ).firstMatch(rawText);
    final amountMatch = RegExp(
      r'(\d{1,3}(?:[.,]\d{3})+|\d+(?:\.\d+)?)\s*(?:VND|₫|đ)',
      caseSensitive: false,
    ).firstMatch(rawText);

    double parsedAmount = 0;
    if (amountMatch != null) {
      final rawNum = amountMatch.group(1)!.replaceAll(RegExp(r'[.,]'), '');
      parsedAmount = double.tryParse(rawNum) ?? 0;
    }

    final firstLine = rawText
        .split('\n')
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => 'Booking');
    return BookingItemModel(
      id: 'bkg-${DateTime.now().microsecondsSinceEpoch}',
      tripId: widget.trip.tripId,
      bookingType: type,
      title: firstLine.length > 60 ? '${firstLine.substring(0, 60)}...' : firstLine,
      confirmationCode: codeMatch?.group(1)?.toUpperCase(),
      startDatetime: dateMatch?.group(1),
      amount: parsedAmount,
      currency: widget.trip.currency,
    );
  }

  Future<void> _openAiParseBookingSheet() async {
    final textCtrl = TextEditingController();
    bool parsing = false;

    final parsed = await showModalBottomSheet<BookingItemModel>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              0,
              14,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: EditorialCard(
              borderRadius: 30,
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
                      const AppIcon(
                        icon: RoamlyIcons.sparkle,
                        size: 19,
                        style: AppIconStyle.duotone,
                        color: AppleColors.obsidian,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.isVi
                              ? 'AI Quét xác nhận vé & phòng'
                              : 'AI Smart Booking Extractor',
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.isVi
                        ? 'Dán tin nhắn SMS hoặc email xác nhận đặt vé máy bay / khách sạn, Roamly tự tách mã PNR, giờ bay và chi phí.'
                        : 'Paste any flight or hotel confirmation email/SMS. Roamly extracts PNR, dates, and price automatically.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: widget.isVi
                          ? 'VD: Vietnam Airlines VN1380 SGN-DLI 20/12/2026 08:30 · Mã: K9M2QX · 1.450.000 VND'
                          : 'e.g. Flight VN1380 SGN-DLI 2026-12-20 08:30 · PNR: K9M2QX · 1,450,000 VND',
                      filled: true,
                      fillColor: AppleColors.subtleField(ctx),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ObsidianLimeCtaButton(
                    icon: RoamlyIcons.sparkle,
                    loading: parsing,
                    label: widget.isVi
                        ? 'Phân tích & Lưu vào Kho Vé'
                        : 'Extract & Save to Vault',
                    onPressed: parsing
                        ? null
                        : () async {
                            final raw = textCtrl.text.trim();
                            if (raw.length < 4) return;
                            RoamlyHaptics.medium();
                            setSheetState(() => parsing = true);
                            BookingItemModel result;
                            try {
                              if (widget.trip.isPersistedOnServer) {
                                result = await ref
                                    .read(apiClientProvider)
                                    .parseBookingText(
                                      tripId: widget.trip.tripId,
                                      rawText: raw,
                                    );
                              } else {
                                result = _parseBookingLocally(raw);
                              }
                            } catch (_) {
                              result = _parseBookingLocally(raw);
                            }
                            if (ctx.mounted) Navigator.of(ctx).pop(result);
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    textCtrl.dispose();
    if (parsed == null || !mounted) return;
    BookingItemModel persisted = parsed;
    if (widget.trip.isPersistedOnServer) {
      try {
        persisted = await ref.read(apiClientProvider).createBooking(parsed);
      } catch (_) {}
    }
    await RoamlyLocalDb.instance.saveBooking(persisted);
    if (mounted) {
      setState(() => _bookings = [persisted, ..._bookings]);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            widget.isVi
                ? 'Đã tự động lưu "${persisted.title}" vào Kho Vé!'
                : 'Extracted and saved "${persisted.title}" to Vault!',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final textTheme = Theme.of(context).textTheme;
    final currency = ref.watch(currencyProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LimePrimaryButton(
          icon: RoamlyIcons.plus,
          label: isVi ? 'Thêm vé máy bay / Khách sạn' : 'Add Flight / Hotel',
          onPressed: _openAddBookingSheet,
        ),
        const SizedBox(height: 10),
        ObsidianLimeCtaButton(
          icon: RoamlyIcons.sparkle,
          label: isVi
              ? 'AI Dán tin nhắn / email xác nhận vé'
              : 'AI Paste Confirmation Text',
          onPressed: _openAiParseBookingSheet,
        ),
        const SizedBox(height: 14),
        if (_bookings.isEmpty)
          EditorialCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text(
                isVi
                    ? 'Lưu mã đặt vé máy bay, khách sạn & vé cáp treo ở đây để mở xem ngay cả khi không có mạng.'
                    : 'Store flight PNRs, hotel confirmations & tickets here for instant offline access.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ),
          )
        else
          ..._bookings.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: EditorialCard(
                borderRadius: 22,
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppleColors.obsidian,
                      ),
                      child: Center(
                        child: AppIcon(
                          icon: categoryIcon(b.bookingType),
                          size: 19,
                          style: AppIconStyle.duotone,
                          color: AppleColors.lime,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.title, style: textTheme.titleMedium),
                          if (b.startDatetime != null)
                            Text(b.startDatetime!, style: textTheme.bodySmall),
                          if (b.confirmationCode != null) ...[
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: b.confirmationCode!),
                                );
                                RoamlyHaptics.light();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    behavior: SnackBarBehavior.floating,
                                    content: Text(
                                      isVi
                                          ? 'Đã sao chép mã ${b.confirmationCode}'
                                          : 'Copied code ${b.confirmationCode}',
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppleColors.lime.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${isVi ? "Mã" : "Code"}: ${b.confirmationCode}  ⧉',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppleColors.obsidian,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (b.amount > 0)
                          Text(
                            currency.formatFromVnd(b.amount, isVi: isVi),
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        GestureDetector(
                          onTap: () => _deleteBooking(b),
                          child: const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: AppIcon(
                              icon: RoamlyIcons.trash,
                              size: 15,
                              style: AppIconStyle.regular,
                              color: AppleColors.coral,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 4. ADD ACTIVITY SHEET (PostGIS Autocomplete + Manual Entry)
class AddActivitySheet extends ConsumerStatefulWidget {
  const AddActivitySheet({
    super.key,
    required this.destinationName,
    required this.isVi,
  });

  final String destinationName;
  final bool isVi;

  @override
  ConsumerState<AddActivitySheet> createState() => _AddActivitySheetState();
}

class _AddActivitySheetState extends ConsumerState<AddActivitySheet> {
  final _titleCtrl = TextEditingController();
  final _timeCtrl = TextEditingController(text: '14:00');
  final _costCtrl = TextEditingController(text: '100000');
  String _category = 'food';
  List<PlaceAutocompleteModel> _suggestions = [];
  PlaceAutocompleteModel? _selectedPlace;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _timeCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchPlaces(String q) async {
    if (q.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    try {
      final results = await ref.read(apiClientProvider).autocompletePlaces(q);
      if (mounted) setState(() => _suggestions = results);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final cats = [
      ('food', isVi ? 'Ẩm thực' : 'Food'),
      ('cafe', isVi ? 'Cà phê' : 'Cafe'),
      ('nature', isVi ? 'Thiên nhiên' : 'Nature'),
      ('culture', isVi ? 'Văn hóa' : 'Culture'),
      ('sightseeing', isVi ? 'Tham quan' : 'Sight'),
    ];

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
              Text(
                isVi ? 'Thêm điểm dừng mới' : 'Add Stop to Day',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                onChanged: (v) {
                  _selectedPlace = null;
                  unawaited(_searchPlaces(v));
                },
                decoration: InputDecoration(
                  hintText: isVi
                      ? 'Tìm địa điểm hoặc nhập tên quán...'
                      : 'Search verified place or type name...',
                  filled: true,
                  fillColor: AppleColors.subtleField(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (_suggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                ..._suggestions.take(4).map(
                      (p) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: AppIcon(
                          icon: categoryIcon(p.category),
                          size: 18,
                          style: AppIconStyle.duotone,
                        ),
                        title: Text(p.name),
                        subtitle: Text(
                          p.address ?? p.citySlug,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          setState(() {
                            _selectedPlace = p;
                            _titleCtrl.text = p.name;
                            _category = p.category;
                            _suggestions = [];
                          });
                        },
                      ),
                    ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: cats.map((c) {
                  final active = _category == c.$1;
                  return ApplePressable(
                    onTap: () => setState(() => _category = c.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppleColors.obsidian
                            : AppleColors.subtleField(context),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        c.$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: active
                              ? AppleColors.lime
                              : AppleColors.label(context),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _timeCtrl,
                      decoration: InputDecoration(
                        labelText: isVi ? 'Giờ (HH:MM)' : 'Time',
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
                      controller: _costCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isVi ? 'Dự kiến (VND)' : 'Est. Cost',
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
              const SizedBox(height: 14),
              LimePrimaryButton(
                icon: RoamlyIcons.plus,
                label: isVi ? 'Thêm vào lịch trình' : 'Add to Itinerary',
                onPressed: () {
                  if (_titleCtrl.text.trim().isEmpty) return;
                  final cost = double.tryParse(
                        _costCtrl.text.replaceAll(RegExp(r'[^0-9.]'), ''),
                      ) ??
                      0;
                  final timeStr =
                      RegExp(r'^\d{2}:\d{2}$').hasMatch(_timeCtrl.text.trim())
                          ? _timeCtrl.text.trim()
                          : '14:00';
                  Navigator.of(context).pop(
                    TripActivityModel(
                      activityId: 'act-${DateTime.now().microsecondsSinceEpoch}',
                      placeId: _selectedPlace?.placeId,
                      title: _titleCtrl.text.trim(),
                      category: _category,
                      startTime: timeStr,
                      durationMins: 90,
                      estimatedCost: cost,
                      latitude: _selectedPlace?.latitude ?? 11.9404,
                      longitude: _selectedPlace?.longitude ?? 108.4449,
                      address:
                          _selectedPlace?.address ?? widget.destinationName,
                      isVerified: _selectedPlace != null,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 5. CONVERSATIONAL MULTI-TURN AI CO-PILOT CHAT SHEET
class TripAiChatSheet extends ConsumerStatefulWidget {
  const TripAiChatSheet({
    super.key,
    required this.trip,
    required this.dayNumber,
    required this.isVi,
  });

  final TripDetailModel trip;
  final int dayNumber;
  final bool isVi;

  @override
  ConsumerState<TripAiChatSheet> createState() => _TripAiChatSheetState();
}

class _TripAiChatSheetState extends ConsumerState<TripAiChatSheet> {
  final _inputCtrl = TextEditingController();
  final List<({bool isUser, String text})> _messages = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages.add((
      isUser: false,
      text: widget.isVi
          ? 'Chào bạn! Mình là Roamly AI Co-pilot cho chuyến ${widget.trip.title}. Bạn muốn đổi lịch khi trời mưa, tối ưu quãng đường, hay thêm quán ăn/cafe nào?'
          : 'Hi! I am your Roamly AI Co-pilot for ${widget.trip.title}. Ask me to handle rain, optimize your route, or add a stop!',
    ));
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final msg = text.trim();
    if (msg.isEmpty || _sending) return;
    _inputCtrl.clear();
    RoamlyHaptics.selection();
    setState(() {
      _messages.add((isUser: true, text: msg));
      _sending = true;
    });

    try {
      if (widget.trip.isPersistedOnServer) {
        final res = await ref.read(apiClientProvider).aiChatCopilot(
              tripId: widget.trip.tripId,
              message: msg,
              dayNumber: widget.dayNumber,
              locale: widget.isVi ? 'vi-VN' : 'en-US',
            );
        if (res.updatedTrip != null) {
          ref.read(tripsStoreProvider.notifier).upsertTrip(res.updatedTrip!);
        }
        if (mounted) {
          setState(() => _messages.add((isUser: false, text: res.reply)));
        }
        return;
      }

      // Smart local execution for starter trips or offline mode
      final lower = msg.toLowerCase();
      if (lower.contains('tối ưu') || lower.contains('optimize')) {
        final saved = await ref
            .read(tripsStoreProvider.notifier)
            .optimizeDayRoute(
              tripId: widget.trip.tripId,
              dayNumber: widget.dayNumber,
            );
        if (mounted) {
          setState(
            () => _messages.add((
              isUser: false,
              text: widget.isVi
                  ? 'Đã tối ưu thứ tự các điểm Ngày ${widget.dayNumber} (tiết kiệm ~${saved.toStringAsFixed(1)} km di chuyển).'
                  : 'Optimized Day ${widget.dayNumber} route order (saved ~${saved.toStringAsFixed(1)} km).',
            )),
          );
        }
      } else {
        await ref.read(tripsStoreProvider.notifier).addActivity(
              tripId: widget.trip.tripId,
              dayNumber: widget.dayNumber,
              activity: TripActivityModel(
                activityId: 'ai-${DateTime.now().microsecondsSinceEpoch}',
                title: lower.contains('cafe') || lower.contains('cà phê')
                    ? 'Cà phê đặc sản địa phương'
                    : 'Nhà hàng đặc sản ${widget.trip.destinationName}',
                category: lower.contains('cafe') || lower.contains('cà phê')
                    ? 'cafe'
                    : 'food',
                startTime: '19:30',
                durationMins: 90,
                estimatedCost: 150000,
                latitude: widget.trip.days.first.activities.first.latitude,
                longitude: widget.trip.days.first.activities.first.longitude,
                address: widget.trip.destinationName,
                aiRationale: 'Thêm bởi Roamly AI Co-pilot theo yêu cầu "$msg".',
              ),
            );
        if (mounted) {
          setState(
            () => _messages.add((
              isUser: false,
              text: widget.isVi
                  ? 'Đã cập nhật lịch trình Ngày ${widget.dayNumber} theo yêu cầu "$msg"!'
                  : 'Updated Day ${widget.dayNumber} itinerary for "$msg"!',
            )),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _messages.add((
            isUser: false,
            text: widget.isVi
                ? 'Không kết nối được AI server lúc này. Bạn có thể chỉnh sửa trực tiếp offline!'
                : 'Could not reach AI server right now. You can still edit offline!',
          )),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final quickChips = isVi
        ? const [
            'Tối ưu đường đi cho ngắn nhất',
            'Trời mưa đổi sang quán trong nhà',
            'Thêm quán ăn tối đặc sản',
          ]
        : const [
            'Optimize route order',
            'Rainy day indoor swap',
            'Add a local dinner spot',
          ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: EditorialCard(
        borderRadius: 30,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppleColors.tertiaryLabel(context),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              children: [
                const AppIcon(
                  icon: RoamlyIcons.sparkle,
                  size: 19,
                  style: AppIconStyle.duotone,
                  color: AppleColors.obsidian,
                ),
                const SizedBox(width: 8),
                Text(
                  isVi
                      ? 'Trợ lý AI · Ngày ${widget.dayNumber}'
                      : 'AI Co-pilot · Day ${widget.dayNumber}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _messages.length,
                itemBuilder: (context, idx) {
                  final m = _messages[idx];
                  return Align(
                    alignment:
                        m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      constraints: const BoxConstraints(maxWidth: 280),
                      decoration: ShapeDecoration(
                        color: m.isUser
                            ? AppleColors.obsidian
                            : AppleColors.subtleField(context),
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        m.text,
                        style: TextStyle(
                          fontSize: 13,
                          color: m.isUser
                              ? Colors.white
                              : AppleColors.label(context),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: quickChips
                    .map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ApplePressable(
                          onTap: () => _send(c),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppleColors.lime.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              c,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppleColors.obsidian,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: isVi
                          ? 'Nhắn AI chỉnh lịch trình...'
                          : 'Ask AI to update itinerary...',
                      filled: true,
                      fillColor: AppleColors.subtleField(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: RoamlyIcons.arrowRight,
                  size: 44,
                  iconSize: 18,
                  useGlass: false,
                  backgroundColor: AppleColors.obsidian,
                  iconColor: AppleColors.lime,
                  onTap: () => _send(_inputCtrl.text),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
