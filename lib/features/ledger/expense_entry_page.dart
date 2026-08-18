/// 全屏记账页：系统数字键盘 + 大等宽金额输入 + 分类橙点网格。
/// 录入路径：金额 → 分类 → 保存（3 步内）；连加（累加）保留为按钮。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/currencies.dart';
import '../../core/models.dart';
import '../../shared/app_icon.dart';
import '../../core/money.dart';
import '../../core/money_format.dart';
import '../../core/split.dart';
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

/// 金额输入格式化：数字 + 一个小数点 + 最多两位小数，整数最多 9 位。
class _AmountInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.replaceAll(',', '');
    if (text.isEmpty) return newValue.copyWith(text: '');
    if (!RegExp(r'^\d*\.?\d{0,2}$').hasMatch(text)) return oldValue;
    if (text.replaceAll('.', '').length > 9) return oldValue;
    return newValue.copyWith(text: text);
  }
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
  late final TextEditingController _amountController;

  /// 已累加金额（分），null 表示未使用累加
  int? _pendingMinor;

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
    _amountController =
        TextEditingController(text: e == null ? '' : formatMinor(e.amountMinor))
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
    _amountController.dispose();
    super.dispose();
  }

  // ---------- 金额逻辑 ----------

  int? get _currentMinor {
    final text = _amountController.text.trim().replaceAll(',', '');
    if (text.isEmpty) return 0;
    final v = double.tryParse(text);
    if (v == null) return null;
    return (v * 100).round();
  }

  /// 最终金额 = 已累加 + 当前输入
  int? get _amountMinor {
    final cur = _currentMinor;
    if (cur == null) return null;
    return (_pendingMinor ?? 0) + cur;
  }

  double? get _rate {
    if (_currency == widget.baseCurrency) return 1;
    return _currentRate; // 外币：仅缓存/联网成功后就绪
  }

  int? get _totalBase {
    final amount = _amountMinor;
    if (amount == null || amount <= 0) return null;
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
          return splitCustom(
            total,
            [for (final o in _split.others) o.amountMinor],
          );
        } on ArgumentError {
          return null;
        }
    }
  }

  void _accumulate() {
    final cur = _currentMinor ?? 0;
    if (cur <= 0) return;
    setState(() {
      _pendingMinor = (_pendingMinor ?? 0) + cur;
      _amountController.clear();
    });
  }

  // ---------- 交互 ----------

  Future<void> _openSplit() async {
    final total = _totalBase;
    if (total == null || total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先输入金额')),
      );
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
      final rate = await ref.read(rateResolverProvider).resolveWithRefresh(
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
    final isToday = _occurredAt.year == now.year &&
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
    if (amount == null ||
        amount <= 0 ||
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

    if (_initial == null) {
      await repo.add(expense, splits);
    } else {
      await repo.update(expense, splits);
    }
    await rememberCategory(ref, _categoryId!);

    if (!mounted) return;
    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _split.mode == SplitMode.solo
              ? '已记一笔 ${formatMoney(myShare, widget.baseCurrency)}'
              : '已记入我的账本 ${formatMoney(myShare, widget.baseCurrency)}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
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
            // 顶部
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      _initial == null ? '记一笔' : '编辑账目',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  _CurrencyButton(
                    value: _currency,
                    onChanged: _onCurrencyChanged,
                  ),
                ],
              ),
            ),
            // 金额 + 分类（系统键盘打开时滚动区自适应）
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 金额读数块
                    Text(
                      '金额',
                      style: TextStyle(fontSize: 12, color: c.ink3),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          currencySymbols[_currency] ?? '$_currency ',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.ink3,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('amount-input'),
                            controller: _amountController,
                            autofocus: true,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [_AmountInputFormatter()],
                            style: TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: c.ink,
                            ).tabular,
                            decoration: const InputDecoration(
                              hintText: '0.00',
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                        if ((_currentMinor ?? 0) > 0)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: TextButton.icon(
                              onPressed: _accumulate,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('累加'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: c.accent,
                              ),
                            ),
                          ),
                      ],
                    ),
                    // 已累加：可点掉的 chip + 醒目合计（消除"显示 0.00 但金额已累加"的割裂）
                    if (_pendingMinor != null && _pendingMinor! > 0) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Material(
                            color: c.accentSoft,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                              side: BorderSide(
                                color: c.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _pendingMinor = null),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '已累加 ${formatMoney(_pendingMinor!, widget.baseCurrency)}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.accent,
                                      ).tabular,
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(Icons.close, size: 14, color: c.accent),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '合计 ${formatMoney(_amountMinor ?? 0, widget.baseCurrency)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ).tabular,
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
                    _CategoryGrid(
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
                                child: CircularProgressIndicator(strokeWidth: 2),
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
            // 保存栏（系统键盘上方）
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: FilledButton(
                key: const ValueKey('save-button'),
                onPressed: canSave && !_saving ? _save : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        '保存',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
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
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: c.ink2),
              const SizedBox(width: 5),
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
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: active ? c.accent : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 46,
            height: 44,
            child: Icon(
              icon,
              size: 20,
              color: active ? c.accent : c.ink2,
            ),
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
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                '选择币种',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final code in codes)
              InkWell(
                onTap: () => Navigator.of(context).pop(code),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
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
                        Icon(Icons.check, size: 20, color: c.accent),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
          ],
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
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(10),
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
    );
  }
}

/// 分类选择：一级分类 4 列圆底图标网格 + 子分类 pills。
class _CategoryGrid extends ConsumerWidget {
  const _CategoryGrid({
    required this.selectedCategoryId,
    required this.onSelected,
  });

  final int? selectedCategoryId;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    final tops = categories.where((c) => c.parentId == null).toList();
    final children = categories
        .where((c) =>
            c.parentId != null &&
            (selectedCategoryId == null || c.parentId == selectedCategoryId))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 8,
          childAspectRatio: 1.0,
          children: [
            for (final top in tops)
              _CategoryButton(
                key: ValueKey('cat-${top.name}'),
                category: top,
                selected: selectedCategoryId == top.id,
                onTap: () => onSelected(top.id),
              ),
          ],
        ),
        if (children.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final child in children)
                _SubCategoryChip(
                  category: child,
                  selected: selectedCategoryId == child.id,
                  onTap: () => onSelected(child.id),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    final raw = category.color.isEmpty
        ? const Color(0xFF64748B)
        : colorFromHex(category.color);
    final tint = raw.withValues(alpha: 0.10);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : tint,
          borderRadius: BorderRadius.circular(16),
          border: selected
              ? Border.all(color: c.accent, width: 1.5)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(emoji: category.icon, size: 26),
            const SizedBox(height: 6),
            Text(
              category.name,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? c.accent : c.ink2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// 子分类 pill：选中 = 橙边框 + 橙字。
class _SubCategoryChip extends StatelessWidget {
  const _SubCategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = appColors(context);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: selected ? c.accent : c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (category.icon.isNotEmpty) ...[
                AppIcon(emoji: category.icon, size: 14),
                const SizedBox(width: 4),
              ],
              Text(
                category.name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? c.accent : c.ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
