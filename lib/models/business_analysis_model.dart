enum BusinessAnalysisPeriod {
  allTime,
  thisMonth,
  lastMonth,
  last7Days,
  last30Days,
  custom;

  String get label => switch (this) {
    BusinessAnalysisPeriod.allTime => 'All Time',
    BusinessAnalysisPeriod.thisMonth => 'This Month',
    BusinessAnalysisPeriod.lastMonth => 'Last Month',
    BusinessAnalysisPeriod.last7Days => 'Last 7 Days',
    BusinessAnalysisPeriod.custom => 'Custom Date Range',
    BusinessAnalysisPeriod.last30Days => 'Last 30 Days',
  };
}

enum BusinessTrendDirection { increased, decreased, unchanged }

class BusinessTrendMetric {
  const BusinessTrendMetric({
    required this.currentValue,
    required this.previousValue,
    required this.direction,
    required this.percentageChange,
  });

  final double currentValue;
  final double previousValue;
  final BusinessTrendDirection direction;

  /// Null when the previous value is zero, so no misleading percentage is shown.
  final double? percentageChange;

  // Use the magnitude of a loss as the base so an improving loss is positive.
  double? get overviewPercentage {
    if (previousValue == 0) return null;
    final change = (currentValue - previousValue) / previousValue.abs() * 100;
    return change.isFinite ? change : null;
  }
}

class BusinessPeriodComparison {
  const BusinessPeriodComparison({
    required this.currentRecordCount,
    required this.previousRecordCount,
    required this.sales,
    required this.expenses,
    required this.profit,
  });

  final int currentRecordCount;
  final int previousRecordCount;
  final BusinessTrendMetric sales;
  final BusinessTrendMetric expenses;
  final BusinessTrendMetric profit;

  bool get hasSufficientData =>
      currentRecordCount > 0 && previousRecordCount > 0;
}

class BusinessAnalysis {
  const BusinessAnalysis({
    required this.period,
    required this.periodStart,
    required this.periodEnd,
    required this.totalSales,
    required this.totalExpenses,
    required this.netProfit,
    required this.recordCount,
    required this.periodComparison,
    required this.hasDetailedData,
    required this.categoryType,
    required this.categoryTypeTotal,
    required this.categoryBreakdown,
    required this.salesCategoryBreakdown,
    required this.expenseCategoryBreakdown,
  });

  final BusinessAnalysisPeriod period;

  String get periodLabel {
    if (period != BusinessAnalysisPeriod.custom) return period.label;
    final end = periodEnd!;
    return formatRange(
      periodStart!,
      DateTime(end.year, end.month, end.day - 1),
    );
  }

  static String formatRange(DateTime start, DateTime end) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String date(DateTime d) =>
        '${d.day.toString().padLeft(2, "0")} ${months[d.month - 1]} ${d.year}';
    return '${date(start)} \u2013 ${date(end)}';
  }

  final DateTime? periodStart;
  final DateTime? periodEnd;
  final double totalSales;
  final double totalExpenses;
  final double netProfit;
  final int recordCount;
  final BusinessPeriodComparison? periodComparison;
  final bool hasDetailedData;
  final String categoryType;
  final double categoryTypeTotal;
  final List<BusinessCategoryTotal> categoryBreakdown;
  final List<BusinessCategoryTotal> salesCategoryBreakdown;
  final List<BusinessCategoryTotal> expenseCategoryBreakdown;
}

class BusinessCategoryTotal {
  const BusinessCategoryTotal({
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.contributionPercentage,
  });

  final String categoryId;
  final String categoryName;
  final double amount;
  final double? contributionPercentage;
}
