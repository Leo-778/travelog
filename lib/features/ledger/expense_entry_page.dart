/// 全屏记账页：自定义数字键盘（含累加）、分类彩色圆底网格。
/// 替代系统键盘体验，对标专业记账 App 的录入流程。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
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

  /// 当前输入串（如 '400'、'12.5'）
  String _entered = '';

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
    if (e != null) _entered = formatMinor(e.amountMinor);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  // ---------- 金额逻辑 ----------

  int? get _currentMinor {
    if (_entered.isEmpty) return 0;
    final v = double.tryParse(_entered);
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

  void _append(String s) {
    setState(() {
      if (s == '.') {
        if (_entered.contains('.')) return;
        if (_entered.isEmpty) {
          _entered = '0.';
        } else {
          _entered += '.';
        }
        return;
      }
      final dot = _entered.indexOf('.');
      if (dot >= 0 && _entered.length - dot > 2) return; // 最多两位小数
      if (_entered == '0' && s != '00') {
        _entered = s;
        return;
      }
      if (_entered.replaceAll('.', '').length >= 9) return; // 上限 9 位
      _entered += s;
    });
  }

  void _press(String key) {
    switch (key) {
      case 'del':
        setState(() {
          if (_entered.isNotEmpty) {
            _entered = _entered.substring(0, _entered.length - 1);
          }
        });
      case 'plus':
        final cur = _currentMinor ?? 0;
        if (cur > 0) {
          setState(() {
            _pendingMinor = (_pendingMinor ?? 0) + cur;
            _entered = '';
          });
        }
      case 'dot':
        _append('.');
      default:
        _append(key);
    }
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
    final myShare = _myShare;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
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
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _CurrencyButton(
                    value: _currency,
                    onChanged: _onCurrencyChanged,
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 金额显示
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _pendingMinor != null && _pendingMinor! > 0
                                ? '已累加 ${formatMoney(_pendingMinor!, widget.baseCurrency)}，继续输入下一笔…'
                                : '金额',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                currencySymbols[_currency] ??
                                    '$_currency ',
                                style: theme.textTheme.headlineMedium
                                    ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  _entered.isEmpty
                                      ? '0.00'
                                      : _entered,
                                  key: const ValueKey('amount-display'),
                                  style:
                                      theme.textTheme.displayMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_split.mode != SplitMode.solo &&
                              myShare != null)
                            Text(
                              '记入我的账本 ${formatMoney(myShare, widget.baseCurrency)}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // 分类
                    Text('分类', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    _CategoryGrid(
                      selectedCategoryId: _categoryId,
                      onSelected: (id) => setState(() => _categoryId = id),
                    ),
                    const SizedBox(height: 12),
                    // 分摊 / 日期 / 备注
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _openSplit,
                            icon: const Icon(Icons.group_outlined, size: 18),
                            label: Text('AA 分摊 · $_splitSummary'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.event_outlined, size: 18),
                          label: Text(_dateLabel),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          key: const ValueKey('note-button'),
                          tooltip: '备注',
                          onPressed: _editNote,
                          icon: Icon(
                            Icons.edit_note,
                            size: 20,
                            color: _noteController.text.trim().isEmpty
                                ? Colors.grey.shade600
                                : theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // 外币汇率：无感显示（缓存/联网自动获取，不可手输）
                    if (_currency != widget.baseCurrency) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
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
                                      : Colors.grey.shade700,
                                ),
                              ),
                            ),
                            if (_rateStatus == _RateStatus.loading)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            else if (_rateStatus == _RateStatus.failed)
                              TextButton.icon(
                                onPressed: () =>
                                    _onCurrencyChanged(_currency),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('重试'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            // 数字键盘
            _Keypad(
              onKey: _press,
              onSave: myShare != null && _categoryId != null && !_saving
                  ? _save
                  : null,
              saving: _saving,
            ),
          ],
        ),
      ),
    );
  }
}

/// 自定义数字键盘：1-9 0 00 . ⌫ + 保存。
class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onKey,
    required this.onSave,
    required this.saving,
  });

  final ValueChanged<String> onKey;
  final VoidCallback? onSave;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final subtleColor = Theme.of(context)
        .colorScheme
        .surfaceContainerHighest
        .withValues(alpha: 0.7);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _keyRow(['1', '2', '3', 'del'], subtleColor),
          _keyRow(['4', '5', '6', 'plus'], subtleColor),
          _keyRow(['7', '8', '9', '00'], subtleColor),
          Row(
            children: [
              _key('dot', subtleColor),
              _key('0', subtleColor),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: FilledButton(
                    key: const ValueKey('save-button'),
                    onPressed: onSave,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            '保存',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _keyRow(List<String> keys, Color subtleColor) {
    return Row(
      children: [
        for (final k in keys) _key(k, subtleColor),
      ],
    );
  }

  Widget _key(String k, Color subtleColor) {
    final isFnKey = k == 'plus' || k == 'del';
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: isFnKey ? subtleColor : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: ValueKey('key-$k'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => onKey(k),
            child: SizedBox(
              height: 56,
              child: Center(
                child: switch (k) {
                  'del' => Icon(Icons.backspace_outlined,
                      size: 22, color: Colors.grey.shade700),
                  'plus' => Icon(Icons.add,
                      size: 22, color: Colors.grey.shade700),
                  'dot' => const Text(
                      '.',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  _ => Text(
                      k,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 币种小按钮（中文显示，候选来自设置页启用的货币列表）。
class _CurrencyButton extends ConsumerWidget {
  const _CurrencyButton({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(enabledCurrenciesProvider);
    final codes = enabled.contains(value)
        ? enabled
        : [value, ...enabled]; // 编辑旧账本时兜底当前币种
    return PopupMenuButton<String>(
      initialValue: value,
      tooltip: '币种',
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final c in codes)
          PopupMenuItem(value: c, child: Text(currencyLabel(c))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(zhNameOf(value),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: 2),
            const Icon(Icons.arrow_drop_down, size: 18),
          ],
        ),
      ),
    );
  }
}

/// 分类选择：一级分类 4 列彩色圆底图标网格 + 子分类 chips。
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
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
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
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final child in children)
                FilterChip(
                  avatar: child.icon.isNotEmpty
                      ? AppIcon(emoji: child.icon, size: 16)
                      : null,
                  label: Text(child.name),
                  selected: selectedCategoryId == child.id,
                  onSelected: (_) => onSelected(child.id),
                  visualDensity: VisualDensity.compact,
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
    final theme = Theme.of(context);
    final color = _hexColor(category.color);
    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer
          : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: theme.colorScheme.primary, width: 2)
                    : null,
              ),
              child: Center(
                child: AppIcon(emoji: category.icon, size: 24),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              category.name,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Color _hexColor(String hex) {
    var s = hex.replaceFirst('#', '');
    if (s.isEmpty) return Colors.blueGrey;
    if (s.length == 6) s = 'FF$s';
    return Color(int.tryParse(s, radix: 16) ?? 0xFF607D8B);
  }
}
