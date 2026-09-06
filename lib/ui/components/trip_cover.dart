import 'package:flutter/material.dart';

/// 默认装饰封面来自经确认的 AI 图集，不代表用户实际拍摄地点。
class TripCover extends StatelessWidget {
  const TripCover({super.key, required this.tripId, this.height = 112});
  final int tripId;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(17),
    child: Image.asset(
      'assets/travel/travel-covers.webp',
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      alignment: Alignment(0, const [-1.0, 0.0, 1.0][(tripId - 1).abs() % 3]),
      excludeFromSemantics: true,
    ),
  );
}
