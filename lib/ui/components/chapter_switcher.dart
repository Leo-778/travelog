/// Equal-weight navigation for the three chapters inside a trip.
library;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../foundation/travel_tokens.dart';

class ChapterSwitcher extends StatefulWidget {
  const ChapterSwitcher({
    super.key,
    required this.controller,
    required this.labels,
  }) : assert(labels.length > 1);

  final TabController controller;
  final List<String> labels;

  @override
  State<ChapterSwitcher> createState() => _ChapterSwitcherState();
}

class _ChapterSwitcherState extends State<ChapterSwitcher> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleController);
  }

  @override
  void didUpdateWidget(ChapterSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleController);
      widget.controller.addListener(_handleController);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleController);
    super.dispose();
  }

  void _handleController() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.controller.length == widget.labels.length);
    final colors = appColors(context);
    return Container(
      padding: const EdgeInsets.all(TravelSpacing.xxs),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(TravelRadii.tile),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: [
          for (var index = 0; index < widget.labels.length; index++)
            Expanded(
              child: _ChapterButton(
                key: ValueKey('chapter-${widget.labels[index]}'),
                label: widget.labels[index],
                selected: widget.controller.index == index,
                onPressed: () => widget.controller.animateTo(
                  index,
                  duration: Duration.zero,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChapterButton extends StatelessWidget {
  const _ChapterButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = appColors(context);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? '$label，当前章节' : label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: disableAnimations ? Duration.zero : TravelMotion.control,
        constraints: const BoxConstraints(minHeight: TravelTouch.minimum),
        decoration: BoxDecoration(
          color: selected ? colors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(TravelRadii.control),
          border: Border.all(
            color: selected ? colors.line : Colors.transparent,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(TravelRadii.control),
            child: Center(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? colors.ink : colors.ink3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
