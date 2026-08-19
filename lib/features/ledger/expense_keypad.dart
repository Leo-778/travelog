/// Branded, semantic keypad for one-screen expense entry.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../ui/foundation/travel_tokens.dart';

class ExpenseKeypad extends StatelessWidget {
  const ExpenseKeypad({
    super.key,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onAccumulate,
    required this.onSave,
    required this.canAccumulate,
    required this.canSave,
    required this.saving,
    this.saveLabel = '记下',
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback onAccumulate;
  final VoidCallback onSave;
  final bool canAccumulate;
  final bool canSave;
  final bool saving;
  final String saveLabel;

  static const _keyHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _row([
          _digit('1'),
          _digit('2'),
          _digit('3'),
          _action(
            keyName: 'expense-key-backspace',
            semanticLabel: '删除一位',
            onPressed: onBackspace,
            child: const Icon(Icons.backspace_outlined, size: 22),
          ),
        ]),
        const SizedBox(height: TravelSpacing.xs),
        _row([
          _digit('4'),
          _digit('5'),
          _digit('6'),
          _action(
            keyName: 'expense-key-accumulate',
            semanticLabel: '连加当前金额',
            onPressed: onAccumulate,
            enabled: canAccumulate,
            child: const Icon(Icons.add_rounded, size: 28),
          ),
        ]),
        const SizedBox(height: TravelSpacing.xs),
        _row([_digit('7'), _digit('8'), _digit('9'), _digit('00')]),
        const SizedBox(height: TravelSpacing.xs),
        _row([
          _action(
            keyName: 'expense-key-decimal',
            semanticLabel: '小数点',
            onPressed: onDecimal,
            child: const Text('.'),
          ),
          _digit('0'),
          _action(
            keyName: 'save-button',
            semanticLabel: saving ? '正在保存' : saveLabel,
            onPressed: onSave,
            enabled: canSave && !saving,
            prominent: true,
            flex: 2,
            child: saving
                ? const SizedBox.square(
                    key: ValueKey('expense-save-progress'),
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : Text(saveLabel),
          ),
        ]),
      ],
    );
  }

  Widget _digit(String digit) {
    return _action(
      keyName: 'expense-key-$digit',
      semanticLabel: digit == '00' ? '两个零' : '数字 $digit',
      onPressed: () => onDigit(digit),
      child: Text(digit),
    );
  }

  Widget _action({
    required String keyName,
    required String semanticLabel,
    required VoidCallback onPressed,
    required Widget child,
    bool enabled = true,
    bool prominent = false,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: SizedBox(
        height: _keyHeight,
        child: _KeySurface(
          key: ValueKey(keyName),
          semanticLabel: semanticLabel,
          onPressed: onPressed,
          enabled: enabled,
          prominent: prominent,
          child: child,
        ),
      ),
    );
  }

  Widget _row(List<Widget> keys) {
    return Row(
      children: [
        for (var index = 0; index < keys.length; index++) ...[
          if (index > 0) const SizedBox(width: TravelSpacing.xs),
          keys[index],
        ],
      ],
    );
  }
}

class _KeySurface extends StatelessWidget {
  const _KeySurface({
    super.key,
    required this.semanticLabel,
    required this.onPressed,
    required this.enabled,
    required this.prominent,
    required this.child,
  });

  final String semanticLabel;
  final VoidCallback onPressed;
  final bool enabled;
  final bool prominent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final background = prominent
        ? colors.accentStrong
        : enabled
        ? colors.surface2
        : colors.surface2.withValues(alpha: 0.52);
    final foreground = prominent
        ? Theme.of(context).colorScheme.onPrimary
        : enabled
        ? colors.ink
        : colors.ink3;
    final borderColor = prominent ? colors.accentStrong : colors.line;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TravelRadii.control),
      side: BorderSide(color: borderColor),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: disableAnimations ? Duration.zero : TravelMotion.press,
        decoration: ShapeDecoration(color: background, shape: shape),
        child: Material(
          type: MaterialType.transparency,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkResponse(
            containedInkWell: true,
            highlightShape: BoxShape.rectangle,
            onTap: enabled
                ? () {
                    if (prominent) {
                      HapticFeedback.lightImpact();
                    } else {
                      HapticFeedback.selectionClick();
                    }
                    onPressed();
                  }
                : null,
            child: Center(
              child: IconTheme(
                data: IconThemeData(color: foreground),
                child: DefaultTextStyle(
                  style: Theme.of(context).textTheme.titleLarge!.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
