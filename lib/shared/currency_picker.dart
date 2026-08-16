/// 币种选择器：底部弹层 + 搜索（支持中文名 / 代码 / 国家名，全球币种库）。
///
/// 用于：货币管理"添加货币"、设置页"默认币种"。
library;

import 'package:flutter/material.dart';

import '../core/currencies.dart';

/// 弹出币种选择。返回选中的 code，取消返回 null。
/// [excludeCodes] 已选中的币种不再出现。
Future<String?> showCurrencyPicker(
  BuildContext context, {
  List<String> excludeCodes = const [],
  String title = '选择币种',
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _CurrencyPickerSheet(
      excludeCodes: excludeCodes,
      title: title,
    ),
  );
}

class _CurrencyPickerSheet extends StatefulWidget {
  const _CurrencyPickerSheet({required this.excludeCodes, required this.title});

  final List<String> excludeCodes;
  final String title;

  @override
  State<_CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<_CurrencyPickerSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _controller.text.trim();
    final results = searchCurrencies(query)
        .where((c) => !widget.excludeCodes.contains(c.code))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                widget.title,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: '搜索国家、货币名或代码（如：新西兰 / NZD）',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? const Center(child: Text('没有匹配的货币'))
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final c = results[i];
                        final countries = c.countries.join('、');
                        return ListTile(
                          title: Text(currencyLabel(c.code)),
                          subtitle: countries.isEmpty
                              ? null
                              : Text(
                                  countries,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                          trailing: const Icon(Icons.chevron_right,
                              size: 18, color: Colors.grey),
                          onTap: () => Navigator.of(context).pop(c.code),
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
