/// 分摊弹层：我独付 / 均摊 N 人 / 自定义。
/// 只负责"算出我的份额"，不涉及付款人与债权（PRD §1.2 决策）。
library;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/money_format.dart';
import '../../core/models.dart';
import '../../core/split.dart';

/// 其他成员的份额（自定义模式）。
class OtherShare {
  OtherShare({this.name, required this.amountMinor});

  String? name;
  int amountMinor;
}

class SplitConfig {
  const SplitConfig.solo()
      : mode = SplitMode.solo,
        n = 1,
        others = const [];
  const SplitConfig.equal(this.n)
      : mode = SplitMode.equal,
        others = const [];
  const SplitConfig.custom(this.others)
      : mode = SplitMode.custom,
        n = 1;

  final SplitMode mode;
  final int n;
  final List<OtherShare> others;
}

/// 弹出分摊设置，返回 [SplitConfig]；取消返回 null。
Future<SplitConfig?> showSplitSheet(
  BuildContext context, {
  required int totalBaseMinor,
  SplitConfig? initial,
}) {
  return showModalBottomSheet<SplitConfig>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _SplitSheet(
      totalBaseMinor: totalBaseMinor,
      initial: initial ?? const SplitConfig.solo(),
    ),
  );
}

class _SplitSheet extends StatefulWidget {
  const _SplitSheet({required this.totalBaseMinor, required this.initial});

  final int totalBaseMinor;
  final SplitConfig initial;

  @override
  State<_SplitSheet> createState() => _SplitSheetState();
}

class _SplitSheetState extends State<_SplitSheet> {
  late SplitMode _mode = widget.initial.mode;
  late int _n = widget.initial.mode == SplitMode.equal ? widget.initial.n : 2;
  late final List<_CustomRow> _customRows = [
    for (final other in widget.initial.others)
      _CustomRow.fromShare(other),
  ];
  late final TextEditingController _customNameController;

  @override
  void initState() {
    super.initState();
    _customNameController = TextEditingController();
  }

  @override
  void dispose() {
    _customNameController.dispose();
    for (final row in _customRows) {
      row.dispose();
    }
    super.dispose();
  }

  int? _parseMinor(String text) {
    final v = double.tryParse(text);
    if (v == null) return null;
    return (v * 100).round();
  }

  /// 当前配置下"我的份额"，null 表示自定义金额不合法。
  int? get _myShare {
    switch (_mode) {
      case SplitMode.solo:
        return widget.totalBaseMinor;
      case SplitMode.equal:
        return splitEqual(widget.totalBaseMinor, _n).myShareMinor;
      case SplitMode.custom:
        final others = <int>[];
        for (final row in _customRows) {
          final v = _parseMinor(row.amountController.text);
          if (v == null) return null;
          others.add(v);
        }
        try {
          return splitCustom(widget.totalBaseMinor, others);
        } on ArgumentError {
          return null;
        }
    }
  }

  SplitConfig _buildResult() {
    switch (_mode) {
      case SplitMode.solo:
        return const SplitConfig.solo();
      case SplitMode.equal:
        return SplitConfig.equal(_n);
      case SplitMode.custom:
        return SplitConfig.custom([
          for (final row in _customRows)
            OtherShare(
              name: row.nameController.text.trim().isEmpty
                  ? null
                  : row.nameController.text.trim(),
              amountMinor: _parseMinor(row.amountController.text) ?? 0,
            ),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myShare = _myShare;
    final valid = myShare != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('这笔钱怎么分？', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            '总额 ${formatMinor(widget.totalBaseMinor)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          SegmentedButton<SplitMode>(
            segments: const [
              ButtonSegment(
                value: SplitMode.solo,
                label: Text('我独付'),
                icon: Icon(Icons.person),
              ),
              ButtonSegment(
                value: SplitMode.equal,
                label: Text('均摊'),
                icon: Icon(Icons.group),
              ),
              ButtonSegment(
                value: SplitMode.custom,
                label: Text('自定义'),
                icon: Icon(Icons.tune),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 16),
          if (_mode == SplitMode.equal) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _n > 2 ? () => setState(() => _n--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$_n 人', style: theme.textTheme.headlineSmall),
                IconButton(
                  onPressed: _n < 99 ? () => setState(() => _n++) : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '每份 ${formatMinor(splitEqual(widget.totalBaseMinor, _n).perPersonMinor)}',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ] else if (_mode == SplitMode.custom) ...[
            for (var i = 0; i < _customRows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _customRows[i].nameController,
                        decoration: InputDecoration(
                          labelText: '成员名（可选）',
                          isDense: true,
                          filled: true,
                          fillColor: appColors(context).surface2,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _customRows[i].amountController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          prefixText: '¥ ',
                          isDense: true,
                          filled: true,
                          fillColor: appColors(context).surface2,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() {
                        _customRows[i].dispose();
                        _customRows.removeAt(i);
                      }),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: () => setState(() => _customRows.add(_CustomRow())),
              icon: const Icon(Icons.add),
              label: const Text('添加成员'),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: appColors(context).accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('我的份额'),
                Text(
                  myShare == null ? '金额超出总额' : formatMinor(myShare),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: valid
                        ? appColors(context).accent
                        : theme.colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ).tabular,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: valid
                ? () => Navigator.of(context).pop(_buildResult())
                : null,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('确定'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomRow {
  _CustomRow()
      : nameController = TextEditingController(),
        amountController = TextEditingController();

  _CustomRow.fromShare(OtherShare share)
      : nameController = TextEditingController(text: share.name),
        amountController =
            TextEditingController(text: formatMinor(share.amountMinor));

  final TextEditingController nameController;
  final TextEditingController amountController;

  void dispose() {
    nameController.dispose();
    amountController.dispose();
  }
}
