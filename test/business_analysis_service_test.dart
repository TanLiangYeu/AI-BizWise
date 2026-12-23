import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/business_analysis_model.dart';
import 'package:fyp2/models/business_record_model.dart';
import 'package:fyp2/services/business_analysis_service.dart';

void main() {
  final service = BusinessAnalysisService();
  final now = DateTime(2026, 10, 11, 12);

  BusinessRecord legacyRecord(
    String id,
    DateTime date,
    double sales,
    double expenses,
  ) {
    return BusinessRecord(
      businessRecordId: id,
      userId: 'test-user',
      recordDate: date,
      legacySalesAmount: sales,
      legacyExpenseAmount: expenses,
    );
  }

  BusinessRecord transaction(
    String id,
    DateTime date,
    String type,
    String categoryId,
    String categoryName,
    double amount,
  ) {
    return BusinessRecord(
      businessRecordId: id,
      userId: 'test-user',
      type: type,
      categoryId: categoryId,
      categoryName: categoryName,
      amount: amount,
      recordDate: date,
    );
  }

  group('BusinessAnalysisService', () {
    test('keeps legacy totals, count, and uncategorized breakdown', () {
      final analysis = service.analyze(
        [
          legacyRecord('oct-a', DateTime(2026, 10, 1), 100, 40),
          legacyRecord('oct-b', DateTime(2026, 10, 11), 250, 80),
          legacyRecord('sep', DateTime(2026, 9, 30), 900, 500),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );

      expect(analysis.totalSales, 350);
      expect(analysis.totalExpenses, 120);
      expect(analysis.netProfit, 230);
      expect(analysis.recordCount, 2);
      expect(analysis.hasDetailedData, isTrue);
      expect(
        analysis.categoryBreakdown.single.categoryName,
        'Uncategorized legacy records',
      );
    });

    test('supports all time and last month date filtering', () {
      final records = [
        legacyRecord('oct', DateTime(2026, 10, 1), 100, 10),
        legacyRecord('sep', DateTime(2026, 9, 30), 200, 20),
        legacyRecord('aug', DateTime(2026, 8, 31), 300, 30),
      ];

      final allTime = service.analyze(
        records,
        BusinessAnalysisPeriod.allTime,
        now: now,
      );
      final lastMonth = service.analyze(
        records,
        BusinessAnalysisPeriod.lastMonth,
        now: now,
      );

      expect(allTime.recordCount, 3);
      expect(allTime.totalSales, 600);
      expect(allTime.periodComparison, isNull);
      expect(lastMonth.recordCount, 1);
      expect(lastMonth.totalSales, 200);
      expect(lastMonth.periodComparison!.previousRecordCount, 1);
      expect(lastMonth.periodComparison!.sales.previousValue, 300);
    });

    test('compares selected period against the preceding period', () {
      final analysis = service.analyze(
        [
          legacyRecord('current-1', DateTime(2026, 10, 1), 150, 70),
          legacyRecord('current-2', DateTime(2026, 10, 10), 150, 50),
          legacyRecord('previous', DateTime(2026, 9, 15), 200, 80),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );
      final comparison = analysis.periodComparison!;

      expect(comparison.hasSufficientData, isTrue);
      expect(comparison.sales.currentValue, 300);
      expect(comparison.sales.previousValue, 200);
      expect(comparison.sales.direction, BusinessTrendDirection.increased);
      expect(comparison.sales.percentageChange, 50);
      expect(comparison.expenses.direction, BusinessTrendDirection.increased);
      expect(comparison.profit.currentValue, 180);
      expect(comparison.profit.previousValue, 120);
    });

    test('zero previous values do not produce infinite growth', () {
      final analysis = service.analyze(
        [
          legacyRecord('current', DateTime(2026, 10, 1), 100, 40),
          legacyRecord('previous', DateTime(2026, 9, 10), 0, 0),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );
      final comparison = analysis.periodComparison!;

      expect(comparison.sales.direction, BusinessTrendDirection.increased);
      expect(comparison.sales.percentageChange, isNull);
      expect(comparison.expenses.percentageChange, isNull);
      expect(comparison.profit.percentageChange, isNull);
    });

    test(
      'negative previous profit does not produce misleading growth percent',
      () {
        final analysis = service.analyze(
          [
            legacyRecord('current', DateTime(2026, 10, 1), 50, 20),
            legacyRecord('previous', DateTime(2026, 9, 10), 20, 100),
          ],
          BusinessAnalysisPeriod.thisMonth,
          now: now,
        );
        final profit = analysis.periodComparison!.profit;

        expect(profit.previousValue, -80);
        expect(profit.currentValue, 30);
        expect(profit.direction, BusinessTrendDirection.increased);
        expect(profit.percentageChange, isNull);
      },
    );

    test('marks sparse and missing comparison data as insufficient', () {
      final oneRecord = service.analyze(
        [legacyRecord('current', DateTime(2026, 10, 1), 100, 40)],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );
      final noPrevious = service.analyze(
        [
          legacyRecord('current', DateTime(2026, 10, 1), 100, 40),
          legacyRecord('current-2', DateTime(2026, 10, 2), 20, 10),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );

      expect(oneRecord.hasDetailedData, isFalse);
      expect(oneRecord.periodComparison!.hasSufficientData, isFalse);
      expect(noPrevious.hasDetailedData, isTrue);
      expect(noPrevious.periodComparison!.hasSufficientData, isFalse);
    });

    test(
      'filters recent-day periods using inclusive start and end-exclusive dates',
      () {
        final analysis = service.analyze(
          [
            legacyRecord('inside', DateTime(2026, 10, 5), 100, 10),
            legacyRecord('today', DateTime(2026, 10, 11), 50, 5),
            legacyRecord('outside', DateTime(2026, 10, 4), 500, 50),
          ],
          BusinessAnalysisPeriod.last7Days,
          now: now,
        );

        expect(analysis.recordCount, 2);
        expect(analysis.totalSales, 150);
      },
    );

    test('aggregates separate sales and expense records by category', () {
      final records = [
        transaction(
          'food-sales',
          DateTime(2026, 10, 1),
          'sales',
          'food',
          'Food',
          500,
        ),
        transaction(
          'beverage-sales',
          DateTime(2026, 10, 2),
          'sales',
          'beverage',
          'Beverage',
          300,
        ),
        transaction(
          'materials-expense',
          DateTime(2026, 10, 3),
          'expense',
          'materials',
          'Materials',
          200,
        ),
        transaction(
          'utilities-expense',
          DateTime(2026, 10, 4),
          'expense',
          'utilities',
          'Utilities',
          100,
        ),
      ];
      final salesAnalysis = service.analyze(
        records,
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );
      final expenseAnalysis = service.analyze(
        records,
        BusinessAnalysisPeriod.thisMonth,
        now: now,
        categoryType: 'expense',
      );

      expect(salesAnalysis.totalSales, 800);
      expect(salesAnalysis.totalExpenses, 300);
      expect(salesAnalysis.netProfit, 500);
      expect(salesAnalysis.recordCount, 4);
      expect(salesAnalysis.categoryBreakdown.first.categoryId, 'food');
      expect(salesAnalysis.categoryBreakdown.first.amount, 500);
      expect(
        salesAnalysis.categoryBreakdown.first.contributionPercentage,
        62.5,
      );
      expect(expenseAnalysis.categoryTypeTotal, 300);
      expect(expenseAnalysis.categoryBreakdown.first.categoryId, 'materials');
      expect(
        expenseAnalysis.categoryBreakdown.first.contributionPercentage,
        closeTo(66.6667, 0.001),
      );
    });

    test('category filter narrows category analysis, not overall profit', () {
      final analysis = service.analyze(
        [
          transaction(
            'food',
            DateTime(2026, 10, 1),
            'sales',
            'food',
            'Food',
            500,
          ),
          transaction(
            'beverage',
            DateTime(2026, 10, 1),
            'sales',
            'beverage',
            'Beverage',
            300,
          ),
          transaction(
            'rent',
            DateTime(2026, 10, 1),
            'expense',
            'rent',
            'Rent',
            250,
          ),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
        categoryId: 'food',
      );

      expect(analysis.totalSales, 800);
      expect(analysis.totalExpenses, 250);
      expect(analysis.netProfit, 550);
      expect(analysis.categoryTypeTotal, 800);
      expect(analysis.categoryBreakdown.single.amount, 500);
      expect(analysis.categoryBreakdown.single.contributionPercentage, 62.5);
    });

    test('provides both category breakdowns for the selected period', () {
      final analysis = service.analyze(
        [
          transaction(
            'current-food',
            DateTime(2026, 10, 1),
            'sales',
            'food',
            'Food',
            500,
          ),
          transaction(
            'current-beverage',
            DateTime(2026, 10, 2),
            'sales',
            'beverage',
            'Beverage',
            300,
          ),
          transaction(
            'current-utilities',
            DateTime(2026, 10, 3),
            'expense',
            'utilities',
            'Utilities',
            100,
          ),
          transaction(
            'previous-sales',
            DateTime(2026, 9, 15),
            'sales',
            'food',
            'Food',
            900,
          ),
          transaction(
            'previous-expense',
            DateTime(2026, 9, 16),
            'expense',
            'utilities',
            'Utilities',
            400,
          ),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
        categoryId: 'food',
      );

      expect(analysis.totalSales, 800);
      expect(analysis.totalExpenses, 100);
      expect(analysis.categoryBreakdown.single.categoryId, 'food');
      expect(
        analysis.salesCategoryBreakdown.map((category) => category.categoryId),
        ['food', 'beverage'],
      );
      expect(
        analysis.expenseCategoryBreakdown.map(
          (category) => category.categoryId,
        ),
        ['utilities'],
      );
      expect(analysis.periodStart, DateTime(2026, 10));
      expect(analysis.periodEnd, DateTime(2026, 11));
    });

    test('zero type totals do not produce category percentages', () {
      final analysis = service.analyze(
        [
          transaction(
            'zero-sale',
            DateTime(2026, 10, 1),
            'sales',
            'food',
            'Food',
            0,
          ),
        ],
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );

      expect(analysis.totalSales, 0);
      expect(analysis.categoryBreakdown, isEmpty);
    });
  });
}
