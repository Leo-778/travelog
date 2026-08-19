/// 全屏快速记账：金额、分类与保存始终位于同一层级。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../core/models.dart';
import '../../core/money.dart';
import '../../core/money_format.dart';
import '../../core/split.dart';
import '../../ui/foundation/travel_tokens.dart';
import 'expense_amount_composer.dart';
import 'expense_category_picker.dart';
import 'expense_keypad.dart';
import 'split_sheet.dart';

/// 打开全屏记账页（[initial] 非空即编辑模式），返回是否保存成功。
Future<bool> showExpenseEntryPage(
  BuildContext context,
  WidgetRef ref, {
  required int tripId,
  required String baseCurrency,
  Expense? initial,
}) async {
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => ExpenseEntryPage(
        tripId: tripId,
        baseCurrency: baseCurrency,
        initial: initial,
      ),
    ),
  );
  if (saved == true) {
    ref.invalidate(expensesProvider(tripId));
    ref.invalidate(tripTotalsProvider);
  }
  return saved == true;
}

class ExpenseEntryPage extends ConsumerStatefulWidget {
  const ExpenseEntryPage({
    super.key,
    required this.tripId,
    required this.baseCurrency,
    this.initial,
  });

  final int tripId;
  final String baseCurrency;
  final Expense? initial;

  @override
  ConsumerState<ExpenseEntryPage> createState() => _ExpenseEntryPageState();
}

enum _RateStatus { hidden, loading, ready, failed }

class _ExpenseEntryPageState extends ConsumerState<ExpenseEntryPage> {
  late final TextEditingController _noteController;
  late final ExpenseAmountComposer _amountComposer;

  int? _categoryId;
  late String _currency;
  late SplitConfig _split;
  late DateTime _occurredAt;
  late _RateStatus _rateStatus;
  double? _currentRate;
  bool _saving = false;

  Expense? get _initial => widget.initial;

  @override
  void initState() {
    super.initState();
    final e = _initial;
    _noteController = TextEditingController(text: e?.note ?? '');
    _amountComposer = ExpenseAmountComposer(initialMinor: e?.amountMinor ?? 0)
      ..addListener(_onAmountChanged);
    _categoryId = e?.categoryId ?? ref.read(lastCategoryIdProvider);
    _currency = e?.currency ?? widget.baseCurrency;
    if (e != null && e.currency != widget.baseCurrency) {
      _currentRate = e.exchangeRate;
      _rateStatus = _RateStatus.ready;
    } else {
      _currentRate = null;
      _rateStatus = _RateStatus.hidden;
    }
    _split = e == null || e.splitMode == SplitMode.solo
        ? const SplitConfig.solo()
        : const SplitConfig.custom([]);
    _occurredAt = e == null
        ? DateTime.now()
        : e.occurredAtUtc.add(Duration(minutes: e.tzOffsetMinutes));
  }

  void _onAmountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _noteController.dispose();
    _amountComposer.dispose();
    super.dispose();
  }

  // ---------- 金额逻辑 ----------

  int get _currentMinor => _amountComposer.currentMinor;

  int get _amountMinor => _amountComposer.totalMinor;

  double? get _rate {
    if (_currency == widget.baseCurrency) return 1;
    return _currentRate; // 外币：仅缓存/联网成功后就绪
  }

  int? get _totalBase {
    final amount = _amountMinor;
    if (amount <= 0) return null;
    final rate = _rate;
    if (rate == null || !(rate > 0)) return null;
    return convertToBase(amount, rate);
  }

  int? get _myShare {
    final total = _totalBase;
    if (total == null) return null;
    switch (_split.mode) {
      case SplitMode.solo:
        return total;
      case SplitMode.equal:
        return splitEqual(total, _split.n).myShareMinor;
      case SplitMode.custom:
        try {
          return splitCustom(total, [
            for (final o in _split.others) o.amountMinor,
          ]);
        } on ArgumentError {
          return null;
        }
    }
  }

  // ---------- 交互 ----------

  Future<void> _openSplit() async {
    final total = _totalBase;
    if (total == null || total <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先输入金额')));
      return;
    }
    final result = await showSplitSheet(
      context,
      totalBaseMinor: total,
      initial: _split,
    );
    if (result != null) setState(() => _split = result);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() {
        _occurredAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _occurredAt.hour,
          _occurredAt.minute,
        );
      });
    }
  }

  Future<void> _editNote() async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('备注'),
        content: TextField(
          controller: _noteController,
          autofocus: true,
          decoration: const InputDecoration(hintText: '写点什么…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('ok'),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (result == 'ok') setState(() {});
  }

  /// 切换币种：缓存秒显示 + 后台静默刷新（失败才提示）。
  Future<void> _onCurrencyChanged(String currency) async {
    setState(() {
      _currency = currency;
      _currentRate = null;
      _rateStatus = currency == widget.baseCurrency
          ? _RateStatus.hidden
          : _RateStatus.loading;
    });
    if (currency == widget.baseCurrency) return;
    try {
      final rate = await ref
          .read(rateResolverProvider)
          .resolveWithRefresh(
            tripId: widget.tripId,
            from: currency,
            to: widget.baseCurrency,
            onRefresh: (newRate) {
              // 后台刷新完成，静默替换（若用户还停留在此币种）
              if (mounted && _currency == currency) {
                setState(() {
                  _currentRate = newRate;
                  _rateStatus = _RateStatus.ready;
                });
              }
            },
          );
      if (!mounted || _currency != currency) return;
      setState(() {
        _currentRate = rate;
        _rateStatus = _RateStatus.ready;
      });
    } catch (_) {
      if (!mounted || _currency != currency) return;
      setState(() => _rateStatus = _RateStatus.failed);
    }
  }

  String get _splitSummary => switch (_split.mode) {
    SplitMode.solo => '我独付',
    SplitMode.equal => '${_split.n} 人均摊',
    SplitMode.custom => '自定义 ${_split.others.length} 人',
  };

  String get _dateLabel {
    final now = DateTime.now();
    final isToday =
        _occurredAt.year == now.year &&
        _occurredAt.month == now.month &&
        _occurredAt.day == now.day;
    if (isToday) return '今天';
    return '${_occurredAt.month}.${_occurredAt.day}';
  }

  Future<void> _save() async {
    final amount = _amountMinor;
    final total = _totalBase;
    final myShare = _myShare;
    final rate = _rate;
    if (amount <= 0 ||
        total == null ||
        myShare == null ||
        rate == null ||
        _categoryId == null) {
      return;
    }
    setState(() => _saving = true);

    final repo = ref.read(expenseRepositoryProvider);
    final expense = Expense(
      id: _initial?.id ?? 0,
      tripId: widget.tripId,
      categoryId: _categoryId!,
      amountMinor: amount,
      currency: _currency,
      exchangeRate: rate,
      totalBaseMinor: total,
      myShareMinor: myShare,
      splitMode: _split.mode,
      occurredAtUtc: _occurredAt.toUtc(),
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
      tzOffsetMinutes: DateTime.now().timeZoneOffset.inMinutes,
    );

    final splits = <ExpenseSplit>[];
    switch (_split.mode) {
      case SplitMode.solo:
        break;
      case SplitMode.equal:
        final result = splitEqual(total, _split.n);
        splits.addAll([
          for (final share in result.others)
            ExpenseSplit(expenseId: 0, shareMinor: share),
        ]);
      case SplitMode.custom:
        splits.addAll([
          for (final o in _split.others)
            ExpenseSplit(
              expenseId: 0,
              memberName: o.name,
              shareMinor: o.amountMinor,
            ),
        ]);
    }

    final messenger = ScaffoldMessenger.of(context);
    try {
      if (_initial == null) {
        await repo.add(expense, splits);
      } else {
        await repo.update(expense, splits);
      }
      await rememberCategory(ref, _categoryId!);

      if (!mounted) return;
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _split.mode == SplitMode.solo
                ? '已记一笔 ${formatMoney(myShare, widget.baseCurrency)}'
                : '已记入我的账本 ${formatMoney(myShare, widget.baseCurrency)}',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
    }
  }

  Future<void> _handlePrimaryAction() async {
    if (_amountComposer.hasPending && !_amountComposer.isSummed) {
      _amountComposer.revealSum();
      return;
    }
    await _save();
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = appColors(context);
    final myShare = _myShare;
    final canSave = myShare != null && myShare > 0 && _categoryId != null;

    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TravelSpacing.sm,
                TravelSpacing.xs,
                TravelSpacing.md,
                TravelSpacing.xs,
              ),
              child: Row(
                children: [
                  _CloseButton(onPressed: () => Navigator.of(context).pop()),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '旅途编辑部',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: c.accent,
                            letterSpacing: 1.4,
                          ),
                        ),
                        Text(
                          _initial == null ? '记下这一笔' : '修改这笔开销',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _CurrencyButton(
                    value: _currency,
                    onChanged: _onCurrencyChanged,
                  ),
                ],
              ),
            ),
            Divider(color: c.line),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  TravelSpacing.md,
                  TravelSpacing.sm,
                  TravelSpacing.md,
                  TravelSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _amountComposer.isSummed ? '本次合计' : '本次开销',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: c.ink3,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: TravelSpacing.xs),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: TravelSpacing.md,
                        vertical: TravelSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(TravelRadii.panel),
                        border: Border.all(color: c.line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            currencySymbols[_currency] ?? '$_currency ',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: c.ink3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: TravelSpacing.xs),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              label:
                                  '当前金额 ${_amountComposer.displayText} $_currency',
                              excludeSemantics: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _amountComposer.displayText,
                                  key: const ValueKey('amount-display'),
                                  maxLines: 1,
                                  style: theme.textTheme.displayLarge!
                                      .copyWith(color: c.ink)
                                      .tabular,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_amountComposer.hasPending) ...[
                      const SizedBox(height: TravelSpacing.xs),
                      Wrap(
                        spacing: TravelSpacing.sm,
                        runSpacing: TravelSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Semantics(
                            button: true,
                            label: '清除已累加金额',
                            child: Material(
                              color: c.accentSoft,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  TravelRadii.control,
                                ),
                                side: BorderSide(
                                  color: c.accent.withValues(alpha: 0.42),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _amountComposer.clearPending,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: TravelTouch.minimum,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: TravelSpacing.sm,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '已累加 ${formatMoney(_amountComposer.pendingMinor, _currency)}',
                                          style: theme.textTheme.labelMedium!
                                              .copyWith(color: c.accent)
                                              .tabular,
                                        ),
                                        const SizedBox(
                                          width: TravelSpacing.xxs,
                                        ),
                                        Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: c.accent,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Text(
                            '合计 ${formatMoney(_amountMinor, _currency)}',
                            key: const ValueKey('amount-total'),
                            style: theme.textTheme.labelLarge!
                                .copyWith(color: c.ink)
                                .tabular,
                          ),
                        ],
                      ),
                    ],
                    if (_split.mode != SplitMode.solo && myShare != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '记入我的账本 ${formatMoney(myShare, widget.baseCurrency)}',
                          style: TextStyle(
                            fontSize: 13,
                            color: c.accent,
                            fontWeight: FontWeight.w700,
                          ).tabular,
                        ),
                      ),
                    const SizedBox(height: 14),
                    // 分类
                    Text(
                      '分类',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.ink2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ExpenseCategoryPicker(
                      selectedCategoryId: _categoryId,
                      onSelected: (id) => setState(() => _categoryId = id),
                    ),
                    const SizedBox(height: 12),
                    // 分摊 / 日期 / 备注
                    Row(
                      children: [
                        Expanded(
                          child: _GhostButton(
                            onPressed: _openSplit,
                            icon: Icons.group_outlined,
                            label: 'AA 分摊 · $_splitSummary',
                          ),
                        ),
                        const SizedBox(width: 8),
                        _GhostButton(
                          onPressed: _pickDate,
                          icon: Icons.event_outlined,
                          label: _dateLabel,
                        ),
                        const SizedBox(width: 8),
                        _GhostIconButton(
                          key: const ValueKey('note-button'),
                          tooltip: '备注',
                          onPressed: _editNote,
                          icon: Icons.edit_note,
                          active: _noteController.text.trim().isNotEmpty,
                        ),
                      ],
                    ),
                    // 外币汇率：无感显示（缓存/联网自动获取，不可手输）
                    if (_currency != widget.baseCurrency) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface2,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                switch (_rateStatus) {
                                  _RateStatus.loading => '汇率获取中…',
                                  _RateStatus.ready =>
                                    '汇率 1 $_currency = ${formatRate(_currentRate!)} ${widget.baseCurrency}',
                                  _RateStatus.failed => '汇率获取失败',
                                  _RateStatus.hidden => '',
                                },
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: _rateStatus == _RateStatus.failed
                                      ? theme.colorScheme.error
                                      : c.ink3,
                                ),
                              ),
                            ),
                            if (_rateStatus == _RateStatus.loading)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else if (_rateStatus == _RateStatus.failed)
                              TextButton.icon(
                                onPressed: () => _onCurrencyChanged(_currency),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('重试'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                TravelSpacing.md,
                TravelSpacing.sm,
                TravelSpacing.md,
                TravelSpacing.md,
              ),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: ExpenseKeypad(
                onDigit: _amountComposer.pressDigit,
                onDecimal: _amountComposer.pressDecimal,
                onBackspace: _amountComposer.backspace,
                onAccumulate: _amountComposer.accumulate,
                onSave: _handlePrimaryAction,
                canAccumulate: _currentMinor > 0,
                canSave: canSave,
                saving: _saving,
                saveLabel: _amountComposer.isSummed ? '记录支出' : '记下',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return Semantics(
      button: true,
      label: '关闭',
      child: Material(
        color: colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TravelRadii.control),
          side: BorderSide(color: colors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: TravelTouch.minimum,
            child: Icon(Icons.close_rounded, size: 20, color: colors.ink2),
          ),
        ),
      ),
    );
  }
}

/// 幽灵按钮：发丝边框 + 文字（分摊/日期）。
class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TravelRadii.control),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TravelTouch.minimum),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: TravelSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: c.ink2),
                const SizedBox(width: TravelSpacing.xxs),
                Flexible(
                  fit: FlexFit.loose,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 幽灵图标按钮（备注）。
class _GhostIconButton extends StatelessWidget {
  const _GhostIconButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
    required this.active,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TravelRadii.control),
          side: BorderSide(color: active ? c.accent : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: TravelTouch.minimum,
            child: Icon(icon, size: 20, color: active ? c.accent : c.ink2),
          ),
        ),
      ),
    );
  }
}

/// 币种小按钮（中文显示，候选来自设置页启用的货币列表）。
/// 弹出自定义底部选择面板（无原生 PopupMenu 外观）。
class _CurrencyButton extends ConsumerWidget {
  const _CurrencyButton({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _openSheet(BuildContext context, WidgetRef ref) async {
    final c = appColors(context);
    final enabled = ref.read(enabledCurrenciesProvider);
    final codes = enabled.contains(value)
        ? enabled
        : [value, ...enabled]; // 编辑旧账本时兜底当前币种
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Text(
                  '选择币种',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Divider(color: c.line),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final code in codes)
                      InkWell(
                        onTap: () => Navigator.of(context).pop(code),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: TravelTouch.minimum,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: TravelSpacing.lg,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    currencyLabel(code),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (code == value)
                                  Icon(
                                    Icons.check_rounded,
                                    size: 20,
                                    color: c.accent,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: TravelSpacing.sm),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != value) onChanged(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = appColors(context);
    return Tooltip(
      message: '币种',
      child: InkWell(
        onTap: () => _openSheet(context, ref),
        borderRadius: BorderRadius.circular(TravelRadii.control),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TravelTouch.minimum),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: TravelSpacing.sm),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(TravelRadii.control),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  zhNameOf(value),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.arrow_drop_down, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
