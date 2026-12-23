import 'package:flutter/material.dart' show DateTimeRange;

import '../models/business_analysis_model.dart';
import '../models/business_record_model.dart';
import 'business_record_service.dart';

class BusinessAnalysisService {
  BusinessAnalysisService({BusinessRecordService? recordService})
    : _recordService = recordService;

  final BusinessRecordService? _recordService;

  Stream<List<BusinessRecord>> watchRecords() {
    try {
      return (_recordService ?? BusinessRecordService()).watchRecords();
    } on BusinessRecordServiceException catch (error, stackTrace) {
      return Stream<List<BusinessRecord>>.error(error, stackTrace);
    }
  }

  BusinessAnalysis analyze(
    List<BusinessRecord> records,
    BusinessAnalysisPeriod period, {
    required DateTime now,
    DateTimeRange? customRange,
    String categoryType = 'sales',
    String? categoryId,
  }) {
    if (categoryType != 'sales' && categoryType != 'expense') {
      throw const FormatException('Business analysis type is invalid.');
    }
    for (final record in records) {
      if (!record.salesValue.isFinite ||
          record.salesValue < 0 ||
          !record.expenseValue.isFinite ||
          record.expenseValue < 0 ||
          !_isValidDate(record.recordDate)) {
        throw const FormatException(
          'Business records contain invalid analysis data.',
        );
      }
    }

    final range = _periodRange(period, now, customRange);
    final currentRecords = _filterRecords(records, range.start, range.end);
    final totals = _sumRecords(currentRecords);
    final previousRange = range.start == null || range.end == null
        ? null
        : _previousRange(period, range);
    final previousRecords = previousRange == null
        ? null
        : _filterRecords(records, previousRange.start, previousRange.end);
    final previousTotals = previousRecords == null
        ? null
        : _sumRecords(previousRecords);
    final categoryTypeTotal = categoryType == 'sales'
        ? totals.sales
        : totals.expenses;

    return BusinessAnalysis(
      period: period,
      periodStart: range.start,
      periodEnd: range.end,
      totalSales: totals.sales,
      totalExpenses: totals.expenses,
      netProfit: totals.sales - totals.expenses,
      recordCount: currentRecords.length,
      periodComparison: previousTotals == null || previousRecords == null
          ? null
          : BusinessPeriodComparison(
              currentRecordCount: currentRecords.length,
              previousRecordCount: previousRecords.length,
              sales: _compare(totals.sales, previousTotals.sales),
              expenses: _compare(totals.expenses, previousTotals.expenses),
              profit: _compare(
                totals.sales - totals.expenses,
                previousTotals.sales - previousTotals.expenses,
              ),
            ),
      hasDetailedData: currentRecords.length >= 2,
      categoryType: categoryType,
      categoryTypeTotal: categoryTypeTotal,
      categoryBreakdown: _categoryBreakdown(
        currentRecords,
        categoryType,
        categoryTypeTotal,
        categoryId,
      ),
      salesCategoryBreakdown: _categoryBreakdown(
        currentRecords,
        'sales',
        totals.sales,
        null,
      ),
      expenseCategoryBreakdown: _categoryBreakdown(
        currentRecords,
        'expense',
        totals.expenses,
        null,
      ),
    );
  }

  // Records are dated by calendar day. Limit both monthly samples to
  // the same number of days, including when last month was shorter.
  ({BusinessPeriodComparison data, String label})? overviewComparison(
    List<BusinessRecord> records,
    BusinessAnalysis analysis,
    DateTime now,
  ) {
    final period = analysis.period;
    if (period == BusinessAnalysisPeriod.allTime) return null;
    if (period != BusinessAnalysisPeriod.thisMonth) {
      final label = switch (period) {
        BusinessAnalysisPeriod.custom => 'Previous Equal Period',
        BusinessAnalysisPeriod.last7Days => 'Previous 7 Days',
        BusinessAnalysisPeriod.last30Days => 'Previous 30 Days',
        _ => 'Month Before Last',
      };
      return (data: analysis.periodComparison!, label: label);
    }
    final days = now.day.clamp(1, DateTime(now.year, now.month, 0).day);
    List<BusinessRecord> sample(int month) => _filterRecords(
      records,
      DateTime(now.year, month),
      DateTime(now.year, month, days + 1),
    );
    final current = sample(now.month);
    final previous = sample(now.month - 1);
    final a = _sumRecords(current);
    final b = _sumRecords(previous);
    return (
      data: BusinessPeriodComparison(
        currentRecordCount: current.length,
        previousRecordCount: previous.length,
        sales: _compare(a.sales, b.sales),
        expenses: _compare(a.expenses, b.expenses),
        profit: _compare(a.sales - a.expenses, b.sales - b.expenses),
      ),
      label: 'Last Month (First $days ${days == 1 ? "Day" : "Days"} of Each)',
    );
  }

  List<BusinessRecord> _filterRecords(
    List<BusinessRecord> records,
    DateTime? start,
    DateTime? end,
  ) {
    return records
        .where((record) {
          final date = record.recordDate;
          return (start == null || !date.isBefore(start)) &&
              (end == null || date.isBefore(end));
        })
        .toList(growable: false);
  }

  _Totals _sumRecords(List<BusinessRecord> records) {
    var sales = 0.0;
    var expenses = 0.0;
    for (final record in records) {
      sales += record.salesValue;
      expenses += record.expenseValue;
    }
    return _Totals(sales, expenses);
  }

  List<BusinessCategoryTotal> _categoryBreakdown(
    List<BusinessRecord> records,
    String type,
    double typeTotal,
    String? selectedCategoryId,
  ) {
    final totals = <String, _CategoryTotal>{};
    for (final record in records) {
      final amount = type == 'sales' ? record.salesValue : record.expenseValue;
      if (amount == 0) continue;
      if (!record.isLegacy && record.type != type) continue;
      final id =
          record.categoryId ??
          (record.isLegacy
              ? 'legacy-uncategorized-$type'
              : 'uncategorized-$type');
      if (selectedCategoryId != null && id != selectedCategoryId) continue;
      final defaultName = record.isLegacy
          ? 'Uncategorized legacy records'
          : 'Uncategorized';
      final category = totals.putIfAbsent(
        id,
        () => _CategoryTotal(
          record.categoryName?.trim().isNotEmpty == true
              ? record.categoryName!
              : defaultName,
        ),
      );
      category.amount += amount;
    }

    final breakdown = totals.entries.map((entry) {
      final total = entry.value.amount;
      return BusinessCategoryTotal(
        categoryId: entry.key,
        categoryName: entry.value.name,
        amount: total,
        contributionPercentage: typeTotal <= 0 ? null : total / typeTotal * 100,
      );
    }).toList();
    breakdown.sort((first, second) => second.amount.compareTo(first.amount));
    return List.unmodifiable(breakdown);
  }

  BusinessTrendMetric _compare(double current, double previous) {
    final difference = current - previous;
    return BusinessTrendMetric(
      currentValue: current,
      previousValue: previous,
      direction: difference > 0
          ? BusinessTrendDirection.increased
          : difference < 0
          ? BusinessTrendDirection.decreased
          : BusinessTrendDirection.unchanged,
      percentageChange: previous <= 0 ? null : difference / previous * 100,
    );
  }

  _DateRange _periodRange(
    BusinessAnalysisPeriod period,
    DateTime now,
    DateTimeRange? range,
  ) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (period) {
      BusinessAnalysisPeriod.custom => _customRange(range),
      BusinessAnalysisPeriod.allTime => const _DateRange(null, null),
      BusinessAnalysisPeriod.thisMonth => _DateRange(
        DateTime(now.year, now.month),
        DateTime(now.year, now.month + 1),
      ),
      BusinessAnalysisPeriod.lastMonth => _DateRange(
        DateTime(now.year, now.month - 1),
        DateTime(now.year, now.month),
      ),
      BusinessAnalysisPeriod.last7Days => _DateRange(
        today.subtract(const Duration(days: 6)),
        today.add(const Duration(days: 1)),
      ),
      BusinessAnalysisPeriod.last30Days => _DateRange(
        today.subtract(const Duration(days: 29)),
        today.add(const Duration(days: 1)),
      ),
    };
  }

  _DateRange _customRange(DateTimeRange? range) {
    if (range == null || range.start.isAfter(range.end)) {
      throw const FormatException('Select a valid date range.');
    }
    final start = range.start;
    final end = range.end;
    return _DateRange(
      DateTime(start.year, start.month, start.day),
      DateTime(end.year, end.month, end.day + 1),
    );
  }

  _DateRange _previousRange(BusinessAnalysisPeriod period, _DateRange current) {
    final start = current.start!;
    final end = current.end!;
    // Count calendar days independently of daylight saving transitions.
    DateTime utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    return switch (period) {
      BusinessAnalysisPeriod.custom => _DateRange(
        DateTime(
          start.year,
          start.month,
          start.day - utcDay(end).difference(utcDay(start)).inDays,
        ),
        start,
      ),
      BusinessAnalysisPeriod.allTime => _DateRange(
        start.subtract(const Duration(days: 365)),
        start,
      ),
      BusinessAnalysisPeriod.thisMonth => _DateRange(
        DateTime(start.year, start.month - 1),
        start,
      ),
      BusinessAnalysisPeriod.lastMonth => _DateRange(
        DateTime(start.year, start.month - 1),
        start,
      ),
      BusinessAnalysisPeriod.last7Days || BusinessAnalysisPeriod.last30Days =>
        _DateRange(start.subtract(end.difference(start)), start),
    };
  }

  bool _isValidDate(DateTime date) => date.year >= 1 && date.year <= 9999;
}

class _DateRange {
  const _DateRange(this.start, this.end);

  final DateTime? start;
  final DateTime? end;
}

class _Totals {
  const _Totals(this.sales, this.expenses);

  final double sales;
  final double expenses;
}

class _CategoryTotal {
  _CategoryTotal(this.name);

  final String name;
  double amount = 0;
}
