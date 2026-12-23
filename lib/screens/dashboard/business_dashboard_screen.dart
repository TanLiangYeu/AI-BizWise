import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/ai_business_insight_model.dart';
import '../../models/appointment_model.dart';
import '../../models/business_analysis_model.dart';
import '../../models/business_category_model.dart';
import '../../models/business_record_model.dart';
import '../../models/customer_model.dart';
import '../../models/task_model.dart';
import '../../services/appointment_service.dart';
import '../../services/business_analysis_service.dart';
import '../../services/business_category_service.dart';
import '../../services/customer_service.dart';
import '../../services/gemini_service.dart';
import '../../services/task_service.dart';
import '../../utils/business_record_error_messages.dart';
import '../../utils/business_record_formatters.dart';
import '../../widgets/analysis_period_filter.dart';
import '../../widgets/appointment_status.dart';
import '../../widgets/task_badges.dart';
import '../ai/ai_insight_screen.dart';
import '../appointments/appointment_list_screen.dart';
import '../business_records/business_record_list_screen.dart';
import '../tasks/task_list_screen.dart';

class BusinessDashboardScreen extends StatefulWidget {
  const BusinessDashboardScreen({super.key});

  @override
  State<BusinessDashboardScreen> createState() =>
      _BusinessDashboardScreenState();
}

class _BusinessDashboardScreenState extends State<BusinessDashboardScreen> {
  final _analysisService = BusinessAnalysisService();
  final _categoryService = BusinessCategoryService();
  final _customerService = CustomerService();
  final _appointmentService = AppointmentService();
  final _taskService = TaskService();
  final GeminiService _geminiService = GeminiService();
  late final Stream<List<BusinessRecord>> _recordsStream;
  late final Stream<List<BusinessCategory>> _categoriesStream;
  late final Stream<List<Appointment>> _appointmentsStream;
  late final Stream<List<BusinessTask>> _tasksStream;
  late final Stream<List<Customer>> _customersStream;
  BusinessAnalysisPeriod _period = BusinessAnalysisPeriod.thisMonth;
  BusinessCategoryType _categoryType = BusinessCategoryType.sales;
  String? _categoryId;
  DateTimeRange? _customRange;
  int _insightVersion = 0;
  bool _isGeneratingInsight = false;
  AiBusinessInsight? _aiInsight;
  String? _aiInsightError;

  @override
  void initState() {
    super.initState();
    _recordsStream = _analysisService.watchRecords();
    _categoriesStream = _categoryService.watchCategories();
    _appointmentsStream = _appointmentService.watchAppointments();
    _tasksStream = _taskService.watchTasks();
    _customersStream = _customerService.watchCustomers();
  }

  Future<void> _addRecord() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const BusinessRecordListScreen()),
    );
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
    } catch (error) {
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
      appBar: AppBar(title: const Text('Business Dashboard')),
      body: SafeArea(
        child: StreamBuilder<List<BusinessRecord>>(
          stream: _recordsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _DashboardError(
                message: businessRecordErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Loading business analysis...'),
                  ],
                ),
              );
            }

            final records = snapshot.data ?? const <BusinessRecord>[];
            return StreamBuilder<List<BusinessCategory>>(
              stream: _categoriesStream,
              builder: (context, categorySnapshot) {
                if (categorySnapshot.hasError) {
                  return _DashboardError(
                    message: businessRecordErrorMessage(
                      categorySnapshot.error!,
                    ),
                  );
                }
                if (categorySnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Loading business analysis...'),
                      ],
                    ),
                  );
                }
                final categories =
                    categorySnapshot.data ?? const <BusinessCategory>[];
                final selectedCategories = categories
                    .where((category) => category.type == _categoryType)
                    .toList(growable: false);
                final selectedCategoryId =
                    selectedCategories.any(
                      (category) => category.categoryId == _categoryId,
                    )
                    ? _categoryId
                    : null;
                final now = DateTime.now();
                late final BusinessAnalysis analysis;
                try {
                  analysis = _analysisService.analyze(
                    records,
                    _period,
                    customRange: _customRange,
                    now: now,
                    categoryType: _categoryType.name,
                    categoryId: selectedCategoryId,
                  );
                } on FormatException catch (error) {
                  return _DashboardError(
                    message: businessRecordErrorMessage(error),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    UpcomingAppointmentsSection(
                      appointmentsStream: _appointmentsStream,
                      customersStream: _customersStream,
                    ),
                    const SizedBox(height: 18),
                    _PendingTasksSection(tasksStream: _tasksStream),
                    const SizedBox(height: 20),
                    Text(
                      'Business Overview',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnalysisPeriodFilter(
                      period: _period,
                      range: _customRange,
                      showLabel: true,
                      onChanged: (period, range) => setState(() {
                        _period = period;
                        _customRange = range;
                        _clearAiInsight();
                      }),
                    ),
                    const SizedBox(height: 14),
                    if (analysis.recordCount > 0) ...[
                      _SummaryGrid(
                        analysis: analysis,
                        comparison: _analysisService.overviewComparison(
                          records,
                          analysis,
                          now,
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    _MiniAiBusinessInsightCard(
                      analysis: analysis,
                      insight: _aiInsight,
                      errorMessage: _aiInsightError,
                      isGenerating: _isGeneratingInsight,
                      onGenerate: () => _generateAiInsight(analysis),
                      onViewFullInsight: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AIInsightScreen(initialRange: _customRange),
                        ),
                      ),
                      onReset: () => setState(_clearAiInsight),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: AppFilterStyles.padding,
                      decoration: AppFilterStyles.decoration,
                      child: SegmentedButton<BusinessCategoryType>(
                        segments: const [
                          ButtonSegment(
                            value: BusinessCategoryType.sales,
                            label: Text('Sales'),
                            icon: Icon(Icons.trending_up_outlined),
                          ),
                          ButtonSegment(
                            value: BusinessCategoryType.expense,
                            label: Text('Expense'),
                            icon: Icon(Icons.receipt_long_outlined),
                          ),
                        ],
                        selected: {_categoryType},
                        onSelectionChanged: (selection) {
                          setState(() {
                            _categoryType = selection.first;
                            _categoryId = null;
                            _clearAiInsight();
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String?>(
                      key: ValueKey(
                        '${_categoryType.name}:$selectedCategoryId',
                      ),
                      initialValue: selectedCategoryId,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All Categories'),
                        ),
                        for (final category in selectedCategories)
                          DropdownMenuItem<String?>(
                            value: category.categoryId,
                            child: Text(category.name),
                          ),
                      ],
                      onChanged: (id) {
                        setState(() {
                          _categoryId = id;
                          _clearAiInsight();
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    _SelectedCategoryResultCard(
                      type: _categoryType,
                      categoryName: selectedCategoryId == null
                          ? 'All Categories'
                          : selectedCategories
                                .firstWhere(
                                  (category) =>
                                      category.categoryId == selectedCategoryId,
                                )
                                .name,
                      amount: selectedCategoryId == null
                          ? analysis.categoryTypeTotal
                          : analysis.categoryBreakdown.fold<double>(
                              0,
                              (total, category) => total + category.amount,
                            ),
                      hasSelectedCategoryWithoutAmounts:
                          selectedCategoryId != null &&
                          analysis.categoryBreakdown.isEmpty,
                    ),
                    const SizedBox(height: 16),
                    if (analysis.recordCount == 0) ...[
                      const _SufficiencyNotice(
                        text:
                            'No business records exist in this period. Choose another period or add a record.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _addRecord,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Business Record'),
                      ),
                    ] else ...[
                      _CategoryBreakdownCard(
                        analysis: analysis,
                        categories: categories,
                      ),
                      const SizedBox(height: 16),
                      _PerformanceCard(analysis: analysis),
                      const SizedBox(height: 16),
                      _TrendCard(analysis: analysis),
                      const SizedBox(height: 16),
                      if (!analysis.hasDetailedData)
                        const _SufficiencyNotice(
                          text:
                              'Insufficient business data for detailed analysis. Please add more business records.',
                        )
                      else if (analysis.periodComparison != null &&
                          !analysis.periodComparison!.hasSufficientData)
                        const _SufficiencyNotice(
                          text:
                              'There are no records in both periods, so trend comparison is unavailable.',
                        ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class UpcomingAppointmentsSection extends StatelessWidget {
  const UpcomingAppointmentsSection({
    super.key,
    this.now = DateTime.now,
    required this.appointmentsStream,
    required this.customersStream,
  });

  final DateTime Function() now;
  final Stream<List<Appointment>> appointmentsStream;
  final Stream<List<Customer>> customersStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Appointment>>(
      stream: appointmentsStream,
      builder: (context, appointmentSnapshot) {
        final items = appointmentSnapshot.data ?? const <Appointment>[];
        return AppointmentClock(
          now: now,
          starts: items
              .where((a) => a.status == AppointmentStatus.scheduled)
              .map((a) => a.startTime)
              .whereType<DateTime>(),
          builder: (now) {
            final upcomingAppointments =
                items
                    .where((appointment) => appointment.isUpcoming(now))
                    .toList()
                  ..sort(
                    (first, second) => _appointmentDateTime(
                      first,
                    ).compareTo(_appointmentDateTime(second)),
                  );
            return _HomeSectionCard(
              title:
                  appointmentSnapshot.hasData && !appointmentSnapshot.hasError
                  ? 'Upcoming Appointments (${upcomingAppointments.length})'
                  : 'Upcoming Appointments',
              icon: Icons.calendar_month_rounded,
              onViewAll: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppointmentListScreen(),
                ),
              ),
              loading:
                  appointmentSnapshot.connectionState ==
                  ConnectionState.waiting,
              children: appointmentSnapshot.hasError
                  ? const [Text('Unable to load appointments right now.')]
                  : [
                      StreamBuilder<List<Customer>>(
                        stream: customersStream,
                        builder: (context, customerSnapshot) {
                          if (customerSnapshot.hasError) {
                            return const Text(
                              'Unable to load appointment customer details right now.',
                            );
                          }
                          if (customerSnapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const LinearProgressIndicator();
                          }

                          final customers = {
                            for (final customer
                                in customerSnapshot.data ?? const <Customer>[])
                              customer.customerId: customer.name,
                          };
                          final visibleAppointments = upcomingAppointments
                              .take(3)
                              .toList();

                          if (visibleAppointments.isEmpty) {
                            return const _HomeSectionEmptyState(
                              text: 'No upcoming appointments',
                            );
                          }
                          return Column(
                            children: [
                              for (final appointment in visibleAppointments)
                                _HomeListItem(
                                  icon: Icons.event_outlined,
                                  color: AppColors.primaryContainer,
                                  title:
                                      customers[appointment.customerId] ??
                                      'Customer unavailable',
                                  subtitle: [
                                    if (appointment.location.trim().isNotEmpty)
                                      appointment.location.trim(),
                                    _appointmentDateLabel(context, appointment),
                                  ].join(' · '),
                                  badge: AppointmentBadge(appointment),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
            );
          },
        );
      },
    );
  }
}

class _PendingTasksSection extends StatelessWidget {
  const _PendingTasksSection({required this.tasksStream});

  final Stream<List<BusinessTask>> tasksStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<BusinessTask>>(
      stream: tasksStream,
      builder: (context, snapshot) {
        final pendingTasks =
            (snapshot.data ?? const <BusinessTask>[])
                .where((task) => !task.completionStatus)
                .toList()
              ..sort(BusinessTask.compareDueDate);
        final visibleTasks = pendingTasks.take(3).toList();

        return _HomeSectionCard(
          title: snapshot.hasData && !snapshot.hasError
              ? 'Pending Tasks (${pendingTasks.length})'
              : 'Pending Tasks',
          icon: Icons.task_alt_rounded,
          onViewAll: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const TaskListScreen()),
          ),
          loading: snapshot.connectionState == ConnectionState.waiting,
          children: snapshot.hasError
              ? const [Text('Unable to load tasks right now.')]
              : [
                  if (visibleTasks.isEmpty)
                    const _HomeSectionEmptyState(text: 'No pending tasks')
                  else
                    for (final task in visibleTasks)
                      _HomeListItem(
                        icon: Icons.check_circle_outline_rounded,
                        color: AppColors.warningContainer,
                        title: task.title,
                        badge: OverdueBadge(task: task),
                        subtitle:
                            '${_taskDueDateLabel(context, task.dueDate)} · ${task.priority.label}',
                      ),
                ],
        );
      },
    );
  }
}

class _HomeSectionCard extends StatelessWidget {
  const _HomeSectionCard({
    required this.title,
    required this.icon,
    required this.onViewAll,
    required this.children,
    required this.loading,
  });

  final String title;
  final IconData icon;
  final VoidCallback onViewAll;
  final List<Widget> children;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary, size: 21),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(onPressed: onViewAll, child: const Text('View All')),
          ],
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.standard,
              vertical: AppSpacing.small,
            ),
            child: loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
          ),
        ),
      ],
    );
  }
}

class _HomeListItem extends StatelessWidget {
  const _HomeListItem({
    this.badge,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                ?badge,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSectionEmptyState extends StatelessWidget {
  const _HomeSectionEmptyState({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

DateTime _appointmentDateTime(Appointment appointment) {
  final parts = appointment.time.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
  if (hour == null || minute == null || hour > 23 || minute > 59) {
    return DateTime(
      appointment.date.year,
      appointment.date.month,
      appointment.date.day,
    );
  }
  return DateTime(
    appointment.date.year,
    appointment.date.month,
    appointment.date.day,
    hour,
    minute,
  );
}

String _appointmentDateLabel(BuildContext context, Appointment appointment) {
  final localizations = MaterialLocalizations.of(context);
  final date = DateTime(
    appointment.date.year,
    appointment.date.month,
    appointment.date.day,
  );
  final today = DateTime.now();
  final difference = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  final dateLabel = switch (difference) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => localizations.formatShortDate(date),
  };
  final time = _appointmentDateTime(appointment);
  return '$dateLabel · ${localizations.formatTimeOfDay(TimeOfDay(hour: time.hour, minute: time.minute))}';
}

String _taskDueDateLabel(BuildContext context, DateTime? dueDate) {
  if (dueDate == null) return 'No Due Date';
  final localizations = MaterialLocalizations.of(context);
  final date = DateTime(dueDate.year, dueDate.month, dueDate.day);
  final now = DateTime.now();
  final difference = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return switch (difference) {
    0 => 'Due today',
    1 => 'Due tomorrow',
    _ => 'Due ${localizations.formatShortDate(date)}',
  };
}

class _SelectedCategoryResultCard extends StatelessWidget {
  const _SelectedCategoryResultCard({
    required this.type,
    required this.categoryName,
    required this.amount,
    required this.hasSelectedCategoryWithoutAmounts,
  });

  final BusinessCategoryType type;
  final String categoryName;
  final double amount;
  final bool hasSelectedCategoryWithoutAmounts;

  @override
  Widget build(BuildContext context) {
    final typeLabel = type == BusinessCategoryType.sales ? 'Sales' : 'Expense';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$typeLabel Result',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(categoryName, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatRinggit(amount),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            if (hasSelectedCategoryWithoutAmounts) ...[
              const SizedBox(height: 8),
              Text(
                'No $typeLabel amount was recorded for this category in the selected period.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.analysis, required this.comparison});
  final ({BusinessPeriodComparison data, String label})? comparison;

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
                trend: comparison?.data.sales,
                baseline: comparison?.label,
                expense: false,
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
                trend: comparison?.data.expenses,
                baseline: comparison?.label,
                expense: true,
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
                trend: comparison?.data.profit,
                baseline: comparison?.label,
                expense: false,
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
                color: AppColors.primaryContainer,
                foregroundColor: AppColors.primary,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MiniAiBusinessInsightCard extends StatelessWidget {
  const _MiniAiBusinessInsightCard({
    required this.analysis,
    required this.insight,
    required this.errorMessage,
    required this.isGenerating,
    required this.onGenerate,
    required this.onViewFullInsight,
    required this.onReset,
  });

  final BusinessAnalysis analysis;
  final AiBusinessInsight? insight;
  final String? errorMessage;
  final bool isGenerating;
  final VoidCallback onGenerate;
  final VoidCallback onViewFullInsight;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final canGenerate = analysis.recordCount >= 2 && !isGenerating;
    final animationDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Card(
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
                    'Mini AI Business Insight',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (insight != null)
                  IconButton(
                    onPressed: onReset,
                    tooltip: 'Clear insight',
                    icon: const Icon(Icons.refresh_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Period: ${analysis.periodLabel}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              key: ValueKey(analysis.periodLabel),
              duration: animationDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInOut,
              child: isGenerating
                  ? const Row(
                      key: ValueKey('mini-insight-loading'),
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
                          child: Text('Analyzing your business data...'),
                        ),
                      ],
                    )
                  : errorMessage != null
                  ? Padding(
                      key: const ValueKey('mini-insight-error'),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : analysis.recordCount == 0
                  ? const Text(
                      'No business records exist in this period. Choose another period or add a record.',
                      key: ValueKey('mini-insight-empty'),
                    )
                  : insight == null
                  ? const Text(
                      'Generate an AI summary using the current business analysis data.',
                      key: ValueKey('mini-insight-prompt'),
                    )
                  : _InsightSection(
                      key: ValueKey('mini-insight-result-${insight.hashCode}'),
                      title: 'Key Insight',
                      text: insight!.keyInsight,
                    ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: canGenerate ? onGenerate : null,
              icon: isGenerating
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
                isGenerating ? 'Generating...' : 'Generate AI Insight',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.aiAccent,
                foregroundColor: AppColors.surface,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onViewFullInsight,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('View Full Insight'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.aiAccent,
                side: const BorderSide(color: AppColors.aiBorder),
              ),
            ),
            if (!canGenerate && !isGenerating && analysis.recordCount < 2)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Not enough business data to generate a meaningful AI insight. Please add more business records first.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InsightSection extends StatelessWidget {
  const _InsightSection({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppColors.aiAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.primaryText,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({
    required this.analysis,
    required this.categories,
  });

  final BusinessAnalysis analysis;
  final List<BusinessCategory> categories;

  @override
  Widget build(BuildContext context) {
    final categoryNames = {
      for (final category in categories) category.categoryId: category.name,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${analysis.categoryType == 'sales' ? 'Sales' : 'Expense'} By Category',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            if (analysis.categoryBreakdown.isEmpty)
              const Text(
                'No amounts recorded for these categories in this period.',
              )
            else
              for (final category in analysis.categoryBreakdown) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        categoryNames[category.categoryId] ??
                            category.categoryName,
                      ),
                    ),
                    Text(formatRinggit(category.amount)),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 48,
                      child: Text(
                        category.contributionPercentage == null
                            ? '—'
                            : '${category.contributionPercentage!.toStringAsFixed(1)}%',
                        textAlign: TextAlign.end,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: category.contributionPercentage == null
                        ? 0
                        : (category.contributionPercentage! / 100).clamp(
                            0.0,
                            1.0,
                          ),
                    minHeight: 7,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 12),
              ],
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total ${analysis.categoryType == 'sales' ? 'Sales' : 'Expenses'}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  formatRinggit(analysis.categoryTypeTotal),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    this.trend,
    this.baseline,
    this.expense = false,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.foregroundColor,
  });

  final String label;
  final BusinessTrendMetric? trend;
  final String? baseline;
  final bool expense;
  Widget _change(BuildContext context, BusinessTrendMetric metric) {
    final change = metric.overviewPercentage;
    final valid = change != null;
    final neutral = !valid || change == 0;
    final up = valid && change > 0;
    final color = neutral
        ? AppColors.neutralText
        : up != expense
        ? AppColors.successText
        : AppColors.error;
    final value = !valid
        ? 'N/A'
        : !neutral && change.abs() < 0.05
        ? '<0.1%'
        : '${change.abs().toStringAsFixed(1)}%';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text:
                  '${neutral
                      ? "-"
                      : up
                      ? "\u2191"
                      : "\u2193"} $value ',
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
            TextSpan(text: 'vs. $baseline'),
          ],
        ),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }

  final String value;
  final IconData icon;
  final Color color;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.standard),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color,
              child: Icon(icon, size: 20, color: foregroundColor),
            ),
            const SizedBox(height: 12),
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: foregroundColor,
                ),
              ),
            ),
            if (trend != null) _change(context, trend!),
          ],
        ),
      ),
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({required this.analysis});

  final BusinessAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final maximum = [
      analysis.totalSales.abs(),
      analysis.totalExpenses.abs(),
      analysis.netProfit.abs(),
    ].reduce((first, second) => first > second ? first : second);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Business Performance',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            _PerformanceBar(
              label: 'Sales',
              amount: analysis.totalSales,
              maximum: maximum,
              color: AppColors.success,
            ),
            const SizedBox(height: 14),
            _PerformanceBar(
              label: 'Expenses',
              amount: analysis.totalExpenses,
              maximum: maximum,
              color: AppColors.error,
            ),
            const SizedBox(height: 14),
            _PerformanceBar(
              label: 'Profit',
              amount: analysis.netProfit,
              maximum: maximum,
              color: analysis.netProfit < 0
                  ? Theme.of(context).colorScheme.error
                  : AppColors.success,
            ),
          ],
        ),
      ),
    );
  }
}

class _PerformanceBar extends StatelessWidget {
  const _PerformanceBar({
    required this.label,
    required this.amount,
    required this.maximum,
    required this.color,
  });

  final String label;
  final double amount;
  final double maximum;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = maximum == 0 ? 0.0 : amount.abs() / maximum;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            Text(formatRinggit(amount)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 9,
            color: color,
            backgroundColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.analysis});

  final BusinessAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final comparison = analysis.periodComparison;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Period Comparison',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Compared with the period immediately before ${analysis.periodLabel.toLowerCase()}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            if (comparison == null)
              const Text(
                'Insufficient data for trend comparison. Choose a bounded period to compare.',
              )
            else if (!comparison.hasSufficientData)
              const Text(
                'Insufficient data for trend comparison. Records are needed in both periods.',
              )
            else ...[
              _TrendRow(label: 'Sales', metric: comparison.sales),
              _TrendRow(label: 'Expenses', metric: comparison.expenses),
              _TrendRow(label: 'Profit', metric: comparison.profit),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.label, required this.metric});

  final String label;
  final BusinessTrendMetric metric;

  @override
  Widget build(BuildContext context) {
    final isCostMetric = label == 'Expenses';
    final isFavorable =
        metric.direction == BusinessTrendDirection.unchanged ||
        (isCostMetric
            ? metric.direction == BusinessTrendDirection.decreased
            : metric.direction == BusinessTrendDirection.increased);
    final directionLabel = switch (metric.direction) {
      BusinessTrendDirection.increased => 'Increased',
      BusinessTrendDirection.decreased => 'Decreased',
      BusinessTrendDirection.unchanged => 'No change',
    };
    final percentage = metric.percentageChange;
    final valueText = percentage == null
        ? '$directionLabel from ${formatRinggit(metric.previousValue)}'
        : '$directionLabel ${percentage.abs().toStringAsFixed(1)}%';
    final color = isFavorable
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Flexible(
            child: Text(
              valueText,
              textAlign: TextAlign.end,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SufficiencyNotice extends StatelessWidget {
  const _SufficiencyNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(padding: const EdgeInsets.all(16), child: Text(text)),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
