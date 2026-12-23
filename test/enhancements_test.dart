import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/action_task_draft.dart';
import 'package:fyp2/models/ai_meeting_summary_model.dart';
import 'package:fyp2/models/business_analysis_model.dart';
import 'package:fyp2/models/business_record_model.dart';
import 'package:fyp2/models/meeting_summary_model.dart';
import 'package:fyp2/models/task_model.dart';
import 'package:fyp2/screens/ai/ai_insight_screen.dart';
import 'package:fyp2/screens/meeting_summaries/meeting_summary_details_screen.dart';
import 'package:fyp2/screens/shared/task_form_screen.dart';
import 'package:fyp2/services/business_analysis_service.dart';
import 'package:fyp2/services/gemini_service.dart';
import 'package:fyp2/services/task_service.dart';
import 'package:fyp2/widgets/analysis_period_filter.dart';
import 'package:fyp2/widgets/app_feedback.dart';
import 'package:fyp2/widgets/category_breakdown.dart';

class _Tasks extends Fake implements TaskService {
  final stream = StreamController<List<BusinessTask>>.broadcast();
  final saved = <BusinessTask>[];
  TaskPriority? edited;
  @override
  Future<void> updateTask({
    required String taskId,
    required String title,
    required String description,
    required DateTime dueDate,
    required TaskPriority priority,
    required bool completionStatus,
  }) async {
    edited = priority;
  }

  @override
  Stream<List<BusinessTask>> watchTasks() => stream.stream;
  @override
  Future<String> createTask({
    required String title,
    required String description,
    required DateTime dueDate,
    required TaskPriority priority,
    bool completionStatus = false,
    String? actionId,
  }) async {
    saved.add(
      BusinessTask(
        taskId: actionId!,
        userId: 'u',
        title: title,
        description: description,
        dueDate: dueDate,
        priority: priority,
        completionStatus: completionStatus,
      ),
    );
    stream.add([...saved]);
    return actionId;
  }
}

void main() {
  testWidgets('long insight cards and unsplit fallback preserve text', (
    tester,
  ) async {
    Future<void> render(String response) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 220,
              child: InsightCards(
                insight: GeminiService.presentInsight(response),
              ),
            ),
          ),
        ),
      ),
    );
    final long = List.filled(200, 'Sales increased.').join(' ');
    await render(
      '**Key Insight** A\nSales Insight: $long\nExpense Insight: C\nProfit Insight: D\nRecommendation: E',
    );
    expect(find.byType(Card), findsNWidgets(5));
    expect(find.text(long), findsOneWidget);
    expect(tester.takeException(), isNull);
    await render('Unstructured response');
    expect(find.byType(Card), findsOneWidget);
    expect(find.text('Unstructured response'), findsOneWidget);
  });

  testWidgets('review, save once, relink after deletion', (tester) async {
    final tasks = _Tasks();
    addTearDown(tasks.stream.close);
    const action = 'Call Sam due 2026-12-31 Priority: High';
    final meeting = MeetingSummary(
      summaryId: 'm',
      userId: 'u',
      title: 'Planning',
      meetingDate: DateTime(2026),
      meetingNotes: '',
      aiSummary: const AiMeetingSummary(
        summary: '',
        keyDiscussionPoints: [],
        decisions: [],
        actionItems: [action],
        followUpItems: [],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MeetingActions(meeting: meeting, service: tasks),
        ),
      ),
    );
    tasks.stream.add([]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create Task'));
    await tester.pumpAndSettle();
    expect(tasks.saved, isEmpty);
    expect(find.text(action), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Call Sam');
    await tester.ensureVisible(find.text('Save Task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Task'));
    await tester.pumpAndSettle();
    expect(tasks.saved.single.title, 'Call Sam');
    expect(tasks.saved.single.priority, TaskPriority.medium);
    expect(tasks.saved.single.description, contains('Planning'));
    expect(find.text('Task Created'), findsOneWidget);
    expect(find.text('Create Task'), findsNothing);
    tasks.stream.add([]);
    await tester.pumpAndSettle();
    expect(find.text('Create Task'), findsOneWidget);
  });

  testWidgets('edit a task priority and save the selection', (tester) async {
    final tasks = _Tasks();
    addTearDown(tasks.stream.close);
    await tester.pumpWidget(
      MaterialApp(
        home: TaskFormScreen(
          service: tasks,
          task: BusinessTask(
            taskId: 't',
            userId: 'u',
            title: 'Call Sam',
            description: 'Follow up',
            dueDate: DateTime(2027),
            priority: TaskPriority.low,
            completionStatus: false,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Low'));
    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(tasks.edited, TaskPriority.high);
  });

  testWidgets('cancelling custom dates preserves the prior period', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalysisPeriodFilter(
            period: BusinessAnalysisPeriod.last7Days,
            range: null,
            onChanged: (_, _) => fail('Cancelled picker changed period'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Last 7 Days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom Date Range').last);
    await tester.pumpAndSettle();
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Last 7 Days'), findsOneWidget);
  });

  final service = BusinessAnalysisService();
  final now = DateTime(2026, 3, 31);
  BusinessRecord record(int month, int day, double sales, double expenses) =>
      BusinessRecord(
        businessRecordId: '$month-$day',
        userId: 'u',
        recordDate: DateTime(2026, month, day),
        legacySalesAmount: sales,
        legacyExpenseAmount: expenses,
      );
  test('custom days include both endpoints and isolate AI data', () {
    final records = [
      record(11, 15, 999, 999),
      record(11, 16, 30, 3),
      record(11, 30, 20, 7),
      record(12, 1, 100, 10),
      BusinessRecord(
        businessRecordId: 'end',
        userId: 'u',
        recordDate: DateTime(2026, 12, 15, 23, 59, 59),
        type: 'expense',
        categoryName: 'Rent',
        categoryId: 'rent',
        amount: 20,
      ),
      record(12, 16, 999, 999),
    ];
    final result = service.analyze(
      records,
      BusinessAnalysisPeriod.custom,
      now: now,
      customRange: DateTimeRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 15),
      ),
    );
    expect(result.recordCount, 2);
    expect(result.totalSales, 100);
    expect(result.totalExpenses, 30);
    expect(result.netProfit, 70);
    expect(result.salesCategoryBreakdown.single.amount, 100);
    expect(result.expenseCategoryBreakdown.map((c) => c.amount), [20, 10]);
    final comparison = service.overviewComparison(records, result, now)!.data;
    expect(comparison.previousRecordCount, 2);
    expect(comparison.sales.overviewPercentage, 100);
    expect(comparison.expenses.overviewPercentage, 200);
    expect(comparison.profit.overviewPercentage, 75);
    final prompt = GeminiService().buildInsightPrompt(result);
    expect(prompt, contains('01 Dec 2026 \u2013 15 Dec 2026'));
    expect(prompt, contains('Total Sales: RM 100.00'));
    expect(prompt, contains('Rent'));
    expect(prompt, isNot(contains('Sales change:')));
    expect(prompt, isNot(contains('999')));
    final day = service.analyze(
      records,
      BusinessAnalysisPeriod.custom,
      now: now,
      customRange: DateTimeRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 1),
      ),
    );
    expect(day.recordCount, 1);
    expect(day.periodComparison!.sales.previousValue, 20);
  });
  test('matched calendar days, losses, missing and zero bases', () {
    for (final (before, after, expected) in <(double, double, double?)>[
      (50, 100, 100),
      (-50, -25, 50),
      (-50, 50, 200),
      (50, -50, -200),
      (0, 50, null),
      (20, 20, 0),
    ]) {
      final records = [
        record(2, 1, 100 + before, 100),
        record(3, 1, 100 + after, 100),
        record(3, 31, 300, 0),
      ];
      final a = service.analyze(
        records,
        BusinessAnalysisPeriod.thisMonth,
        now: now,
      );
      expect(a.totalSales, 400 + after);
      expect(
        service
            .overviewComparison(records, a, now)!
            .data
            .profit
            .overviewPercentage,
        expected,
      );
    }
    final records = [record(3, 31, 30, 0)];
    for (final period in BusinessAnalysisPeriod.values) {
      final comparison = service.overviewComparison(
        records,
        service.analyze(
          records,
          period,
          now: now,
          customRange: period == BusinessAnalysisPeriod.custom
              ? DateTimeRange(start: now, end: now)
              : null,
        ),
        now,
      );
      if (period == BusinessAnalysisPeriod.allTime) {
        expect(comparison, isNull);
      } else {
        expect(comparison!.data.sales.overviewPercentage, isNull);
      }
    }
  });
  test('insight fallback and numbered sections', () {
    const raw = 'Overview with no headings';
    expect(GeminiService.presentInsight(raw).keyInsight, raw);
    expect(
      GeminiService.presentInsight(
        '1. Key Insight: A\n2. Sales Insight: B\n3. Expense Insight: C\n4. Profit Insight: D\n5. Recommendations: E',
      ).recommendation,
      'E',
    );
  });
  test('action identity and explicit fields', () {
    ActionTaskDraft draft(String text, [String id = 'm']) =>
        ActionTaskDraft('u', id, 'Review', text);
    expect(draft('Call Sam').id, draft('call  sam').id);
    expect(draft('Call Sam').id, isNot(draft('Call Sam', 'other').id));
    expect(draft('Call Sam').priority, TaskPriority.medium);
    expect(draft('Call Sam').dueDate, isNull);
    final explicit = draft('Call Sam due 2026-12-31 Priority: High');
    expect(explicit.dueDate, DateTime(2026, 12, 31));
    expect(explicit.priority, TaskPriority.medium);
    expect(
      ActionTaskDraft.actionable('No specific information was provided.'),
      isFalse,
    );
  });
  testWidgets('empty and renamed categories wrap on narrow screens', (
    tester,
  ) async {
    Future<void> render(int count) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 235,
              child: CategoryChart(
                type: 'Sales',
                total: count * 10.0,
                items: [
                  for (var i = 0; i < count; i++)
                    BusinessCategoryTotal(
                      categoryId: '$i',
                      categoryName: 'Custom $i',
                      amount: 10,
                      contributionPercentage: 100 / count,
                    ),
                ],
                names: {'0': 'Renamed category with a very long title'},
              ),
            ),
          ),
        ),
      ),
    );
    await render(0);
    expect(find.textContaining('No sales'), findsOneWidget);
    await render(12);
    expect(find.textContaining('Renamed'), findsOneWidget);
    expect(find.text('Custom 11'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('feedback uses shared timing and shape', () {
    for (final kind in FeedbackKind.values) {
      final bar = appFeedback('Saved', kind);
      expect(bar.duration, const Duration(seconds: 3));
      expect(bar.shape, isA<RoundedRectangleBorder>());
    }
  });
}
