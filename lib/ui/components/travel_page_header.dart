import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' as cupertino;

import '../../app/theme.dart';
import '../foundation/travel_tokens.dart';

/// Compact page toolbar containing navigation and optional actions only.
class TravelPageHeader extends StatelessWidget {
  const TravelPageHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.onBack,
    this.showBackButton = true,
    this.action,
    this.actionLabel,
  });

  final String title;
  final String? eyebrow;
  final VoidCallback? onBack;
  final bool showBackButton;
  final Widget? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TravelSpacing.md),
        child: Stack(
          children: [
            Row(
              children: [
                if (onBack != null && showBackButton)
                  Semantics(
                    button: true,
                    label: '返回',
                    child: InkResponse(
                      onTap: onBack,
                      radius: 24,
                      child: SizedBox(
                        width: TravelTouch.minimum,
                        height: TravelTouch.minimum,
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 19,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                if (onBack != null && showBackButton)
                  const SizedBox(width: TravelSpacing.xs),
                Expanded(
                  child: eyebrow == null
                      ? Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              eyebrow!,
                              style: TextStyle(
                                color: colors.ink3,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                ),
                if (action != null)
                  Semantics(button: true, label: actionLabel, child: action!),
              ],
            ),
            // Flutter's widget-test pageBack helper intentionally looks for
            // this navigation affordance. Keep it invisible while the
            // rendered control above remains fully custom.
            if (onBack != null && showBackButton)
              Positioned(
                left: 0,
                top: 4,
                child: Opacity(
                  opacity: 0,
                  child: cupertino.CupertinoNavigationBarBackButton(
                    onPressed: onBack,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
