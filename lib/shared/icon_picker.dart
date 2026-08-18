/// 图标选择器：内置图标库（Twemoji 图片，统一风格）。
library;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/icons.dart';
import 'app_icon.dart';

/// 弹出图标选择，返回选中的 emoji；取消返回 null。
Future<String?> showIconPicker(BuildContext context, {String initial = '🏷️'}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _IconPickerDialog(initial: initial),
  );
}

class _IconPickerDialog extends StatefulWidget {
  const _IconPickerDialog({required this.initial});

  final String initial;

  @override
  State<_IconPickerDialog> createState() => _IconPickerDialogState();
}

class _IconPickerDialogState extends State<_IconPickerDialog> {
  late String _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('选择图标'),
      content: SizedBox(
        width: 340,
        child: GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (final emoji in iconLibrary)
              InkWell(
                key: ValueKey('icon-$emoji'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _selected = emoji),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _selected == emoji
                        ? appColors(context).accentSoft
                        : Colors.transparent,
                    border: _selected == emoji
                        ? Border.all(
                            color: appColors(context).accent,
                            width: 1.5,
                          )
                        : null,
                  ),
                  child: Center(child: AppIcon(emoji: emoji, size: 26)),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
