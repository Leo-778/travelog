import 'package:flutter/material.dart';

/// 设置与报告的共用导航栏，使用实际可访问的原生返回控件。
class TravelPageHeader extends StatelessWidget {
  const TravelPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.showBackButton = true,
    this.action,
    this.actionLabel,
  });
  final String title;
  final VoidCallback? onBack;
  final bool showBackButton;
  final Widget? action;
  final String? actionLabel;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (onBack != null && showBackButton) BackButton(onPressed: onBack),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (action != null)
            Semantics(button: true, label: actionLabel, child: action!),
        ],
      ),
    ),
  );
}
