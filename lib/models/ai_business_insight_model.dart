class AiBusinessInsight {
  const AiBusinessInsight({
    required this.keyInsight,
    required this.salesInsight,
    required this.expenseInsight,
    required this.profitInsight,
    required this.recommendation,
    this.generatedAt,
  });

  final String keyInsight;
  final String salesInsight;
  final String expenseInsight;
  final String profitInsight;
  final String recommendation;
  final DateTime? generatedAt;
}
