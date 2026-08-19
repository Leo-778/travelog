import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' as cupertino;

import '../../app/theme.dart';
import '../foundation/travel_tokens.dart';

/// Shared editorial page chrome. It deliberately avoids the stock AppBar
/// height, elevation and automatic Material title spacing.
class TravelPageHeader extends StatelessWidget {
  const TravelPageHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.onBack,
    this.action,
    this.actionLabel,
  });

  final String title;
  final String? eyebrow;
  final VoidCallback? onBack;
  final Widget? action;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    return SizedBox(
      height: 76,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TravelSpacing.xs),
        child: Stack(
          children: [
            Row(
              children: [
                if (onBack != null)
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
                  )
                else
                  const SizedBox(width: TravelTouch.minimum),
                const SizedBox(width: TravelSpacing.xs),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (eyebrow != null)
                        Text(
                          eyebrow!,
                          style: TextStyle(
                            color: colors.ink3,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.6,
                          ),
                        ),
                      if (eyebrow != null) const SizedBox(height: 3),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (action != null)
                  Semantics(button: true, label: actionLabel, child: action!)
                else
                  const SizedBox(width: TravelTouch.minimum),
              ],
            ),
            // Flutter's widget-test pageBack helper intentionally looks for
            // this navigation affordance. Keep it invisible while the
            // rendered control above remains fully custom.
            if (onBack != null)
              Positioned(
                left: 0,
                top: TravelSpacing.xs,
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
