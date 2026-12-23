import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/ai_business_insight_model.dart';
import '../../models/business_analysis_model.dart';
import '../../models/business_record_model.dart';
import '../../services/business_analysis_service.dart';
import '../../services/gemini_service.dart';
import '../../utils/business_record_error_messages.dart';
import '../../utils/business_record_formatters.dart';
import '../../widgets/analysis_period_filter.dart';
import '../../widgets/category_breakdown.dart';

class AIInsightScreen extends StatefulWidget {
  const AIInsightScreen({super.key, this.initialRange});

  final DateTimeRange? initialRange;

  @override
  State<AIInsightScreen> createState() => _AIInsightScreenState();
}

class _AIInsightScreenState extends State<AIInsightScreen> {
  final BusinessAnalysisService _analysisService = BusinessAnalysisService();
  final GeminiService _geminiService = GeminiService();
  late final Stream<List<BusinessRecord>> _recordsStream;

  BusinessAnalysisPeriod _period = BusinessAnalysisPeriod.thisMonth;
  DateTimeRange? _customRange;
  int _insightVersion = 0;
  bool _isGeneratingInsight = false;
  AiBusinessInsight? _aiInsight;
  String? _aiInsightError;

  @override
  void initState() {
    super.initState();
    _customRange = widget.initialRange;
    if (_customRange != null) _period = BusinessAnalysisPeriod.custom;
    _recordsStream = _analysisService.watchRecords();
  }

  void _clearAiInsight() {
    _insightVersion++;
    _isGeneratingInsight = false;
    _aiInsight = null;
    _aiInsightError = null;
  }

  Future<void> _generateAiInsight(BusinessAnalysis analysis) async {
    final version = ++_insightVersion;
    if (analysis.recordCount < 2) {
      setState(() {
        _aiInsight = null;
        _aiInsightError =
            'Not enough business data to generate a meaningful AI insight. Please add more business records first.';
      });
      return;
    }

    setState(() {
      _isGeneratingInsight = true;
      _aiInsightError = null;
    });

    try {
      final insight = await _geminiService.generateBusinessInsight(
        analysis: analysis,
      );
      if (!mounted || version != _insightVersion) return;
      setState(() {
        _aiInsight = insight;
        _aiInsightError = null;
      });
    } on GeminiServiceException catch (error) {
      if (!mounted || version != _insightVersion) return;
      setState(() {
        _aiInsight = null;
        _aiInsightError = error.message;
      });
    } catch (_) {
      if (!mounted || version != _insightVersion) return;
      setState(() {
        _aiInsight = null;
        _aiInsightError =
            'Unable to generate an AI insight right now. Please try again.';
      });
    } finally {
      if (mounted && version == _insightVersion) {
        setState(() => _isGeneratingInsight = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Insight')),
      body: SafeArea(
        child: StreamBuilder<List<BusinessRecord>>(
          stream: _recordsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    businessRecordErrorMessage(snapshot.error!),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Loading business data...'),
                  ],
                ),
              );
            }

            final records = snapshot.data ?? const <BusinessRecord>[];
            final analysis = _analysisService.analyze(
              records,
              _period,
              customRange: _customRange,
              now: DateTime.now(),
            );
            final animationDuration = MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Text(
                  'AI Insight',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Analysis Period',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                AnalysisPeriodFilter(
                  period: _period,
                  range: _customRange,
                  showLabel: false,
                  onChanged: (period, range) => setState(() {
                    _period = period;
                    _customRange = range;
                    _clearAiInsight();
                  }),
                ),
                const SizedBox(height: 18),
                _SummaryGrid(analysis: analysis),
                const SizedBox(height: 20),
                CategoryBreakdown(analysis: analysis),
                const SizedBox(height: 22),
                Card(
                  color: AppColors.aiContainer,
                  shape: AppCardStyles.ai,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.aiIconContainer,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.auto_awesome_outlined,
                                color: AppColors.aiAccent,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'AI Business Insight',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            if (_aiInsight != null)
                              IconButton(
                                onPressed: () => setState(_clearAiInsight),
                                tooltip: 'Clear insight',
                                icon: const Icon(Icons.refresh_outlined),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Period: ${analysis.periodLabel}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.secondaryText),
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          key: ValueKey(analysis.periodLabel),
                          duration: animationDuration,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInOut,
                          child: _isGeneratingInsight
                              ? const Row(
                                  key: ValueKey('ai-insight-loading'),
                                  children: [
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.aiAccent,
                                      ),
                                    ),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Analyzing your business data...',
                                      ),
                                    ),
                                  ],
                                )
                              : _aiInsightError != null
                              ? Text(
                                  _aiInsightError!,
                                  key: const ValueKey('ai-insight-error'),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              : analysis.recordCount == 0
                              ? const Text(
                                  'No business records exist for this period. Choose another period or add a record to generate an AI insight.',
                                  key: ValueKey('ai-insight-empty'),
                                )
                              : _aiInsight == null
                              ? const Text(
                                  'Generate an AI summary using the current business analysis data.',
                                  key: ValueKey('ai-insight-prompt'),
                                )
                              : InsightCards(insight: _aiInsight!),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed:
                              analysis.recordCount >= 2 && !_isGeneratingInsight
                              ? () => _generateAiInsight(analysis)
                              : null,
                          icon: _isGeneratingInsight
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.surface,
                                  ),
                                )
                              : const Icon(Icons.auto_awesome_outlined),
                          label: Text(
                            _isGeneratingInsight
                                ? 'Generating...'
                                : 'Generate AI Insight',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.aiAccent,
                            foregroundColor: AppColors.surface,
                          ),
                        ),
                        if (analysis.recordCount < 2 && !_isGeneratingInsight)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              'Not enough business data to generate a meaningful AI insight. Please add more business records first.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.analysis});

  final BusinessAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              child: _SummaryCard(
                label: 'Total Sales',
                value: formatRinggit(analysis.totalSales),
                icon: Icons.trending_up_outlined,
                color: AppColors.successContainer,
                foregroundColor: AppColors.success,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryCard(
                label: 'Total Expenses',
                value: formatRinggit(analysis.totalExpenses),
                icon: Icons.receipt_long_outlined,
                color: AppColors.errorContainer,
                foregroundColor: AppColors.error,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryCard(
                label: 'Net Profit',
                value: formatRinggit(analysis.netProfit),
                icon: Icons.account_balance_wallet_outlined,
                color: analysis.netProfit < 0
                    ? AppColors.errorContainer
                    : AppColors.successContainer,
                foregroundColor: analysis.netProfit < 0
                    ? AppColors.error
                    : AppColors.success,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _SummaryCard(
                label: 'Records',
                value: '${analysis.recordCount}',
                icon: Icons.receipt_outlined,
                color: AppColors.aiContainer,
                foregroundColor: AppColors.aiAccent,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.foregroundColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: foregroundColor),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InsightCards extends StatelessWidget {
  const InsightCards({super.key, required this.insight});
  final AiBusinessInsight insight;
  @override
  Widget build(BuildContext context) {
    final sections = {
      if (insight.salesInsight.isEmpty)
        'Business Insight': insight.keyInsight
      else
        'Key Insight': insight.keyInsight,
      'Sales Insight': insight.salesInsight,
      'Expense Insight': insight.expenseInsight,
      'Profit Insight': insight.profitInsight,
      'Recommendation': insight.recommendation,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections.entries)
          if (section.value.isNotEmpty)
            _InsightSection(title: section.key, text: section.value),
      ],
    );
  }
}

class _InsightSection extends StatelessWidget {
  const _InsightSection({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (title) {
      'Sales Insight' => (Icons.trending_up, AppColors.successText),
      'Expense Insight' => (Icons.receipt_long, AppColors.error),
      'Profit Insight' => (
        Icons.account_balance_wallet_outlined,
        AppColors.primary,
      ),
      'Recommendation' => (Icons.lightbulb_outline, AppColors.aiAccent),
      _ => (Icons.auto_awesome, AppColors.aiAccent),
    };
    return Card(
      color: AppColors.surface,
      elevation: 1,
      shadowColor: Colors.black26,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 21, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
