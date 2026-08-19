import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelog/core/models.dart';
import 'package:travelog/core/report_document.dart';
import 'package:travelog/core/report_pdf.dart';
import 'package:travelog/core/report_template.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('A4 PDF is generated for all three visual templates', () async {
    final font = await rootBundle.load(
      'assets/fonts/NotoSansSC-Variable.ttf',
    );
    final categories = <int, Category>{
      1: const Category(id: 1, name: '餐饮', icon: '🍜', color: '#F59E0B'),
      2: const Category(id: 2, name: '住宿', icon: '🏨', color: '#8B5CF6'),
    };
    final expenses = [
      for (var index = 0; index < 48; index++)
        Expense(
          id: index + 1,
          tripId: 1,
          categoryId: index.isEven ? 1 : 2,
          amountMinor: 1000 + index,
          currency: 'CNY',
          exchangeRate: 1,
          totalBaseMinor: 1000 + index,
          myShareMinor: 1000 + index,
          splitMode: SplitMode.solo,
          occurredAtUtc: DateTime.utc(2026, 8, 1 + index ~/ 8, index % 8),
          note: '第 ${index + 1} 笔当地消费',
          tzOffsetMinutes: 480,
        ),
    ];
    final document = buildReportDocument(
      trip: const Trip(id: 1, title: '东京与京都漫游'),
      expenses: expenses,
      categories: categories,
      baseCurrency: 'CNY',
    );

    for (final template in ReportTemplate.values) {
      final bytes = await buildReportPdf(
        document: document,
        template: template,
        fontData: font,
      );
      final signature = ascii.decode(bytes.take(5).toList());

      expect(signature, '%PDF-');
      expect(bytes.length, greaterThan(20000));
    }
  });
}
