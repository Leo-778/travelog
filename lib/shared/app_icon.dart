/// 统一风格图标组件：Twemoji 图片（全设备渲染一致）。
///
/// emoji 字符 → twemoji 文件名（码点十六进制，剥离变体选择器）。
/// 图片缺失时回退为系统 emoji 文本。
library;

import 'package:flutter/material.dart';

String emojiToTwemojiFilename(String emoji) {
  final runes = emoji.runes.where((r) => r != 0xFE0F).toList();
  if (runes.isEmpty) return '';
  return '${runes.map((r) => r.toRadixString(16)).join()}.png';
}

class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.emoji, this.size = 24});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = emojiToTwemojiFilename(emoji);
    if (name.isEmpty) return const SizedBox.shrink();
    return Image.asset(
      'assets/icons/$name',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stack) => Text(
        emoji,
        style: TextStyle(fontSize: size * 0.85),
      ),
    );
  }
}
