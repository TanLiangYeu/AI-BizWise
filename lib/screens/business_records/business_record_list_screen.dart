import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/business_category_model.dart';
import '../../models/business_record_model.dart';
import '../../services/business_record_service.dart';
import '../../utils/business_record_error_messages.dart';
import '../../utils/business_record_formatters.dart';
import '../../widgets/app_feedback.dart';
import '../shared/business_record_form_screen.dart';
import 'business_category_management_screen.dart';
import 'business_record_details_screen.dart';

enum _BusinessRecordFilter {
  both,
  sales,
  expense;

  String get label => switch (this) {
    both => 'Both',
    sales => 'Sales',
    expense => 'Expense',
  };
}

enum _BusinessRecordSortBy {
  date,
  price;

  String get label => switch (this) {
    date => 'Date',
    price => 'Price',
  };
}

enum _BusinessRecordSortDirection { descending, ascending }

class BusinessRecordListScreen extends StatefulWidget {
  const BusinessRecordListScreen({super.key});

  @override
  State<BusinessRecordListScreen> createState() =>
      _BusinessRecordListScreenState();
}

class _BusinessRecordListScreenState extends State<BusinessRecordListScreen> {
  final _recordService = BusinessRecordService();
  late Stream<List<BusinessRecord>> _recordsStream;
  _BusinessRecordFilter _filter = _BusinessRecordFilter.both;
  _BusinessRecordSortBy _sortBy = _BusinessRecordSortBy.date;
  _BusinessRecordSortDirection _sortDirection =
      _BusinessRecordSortDirection.descending;

  @override
  void initState() {
    super.initState();
    _recordsStream = _recordService.watchRecords();
  }

  void _reload() {
    setState(() => _recordsStream = _recordService.watchRecords());
  }

  Future<void> _addRecord() async {
    final type = await showModalBottomSheet<BusinessCategoryType>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            runSpacing: 8,
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'What Type Of Record Do You Want To Add?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.trending_up_outlined),
                title: const Text('Sales'),
                onTap: () =>
                    Navigator.of(context).pop(BusinessCategoryType.sales),
              ),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('Expense'),
                onTap: () =>
                    Navigator.of(context).pop(BusinessCategoryType.expense),
              ),
            ],
          ),
        ),
      ),
    );
    if (type == null || !mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BusinessRecordFormScreen(type: type),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Business Record Added Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _openRecord(BusinessRecord record) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BusinessRecordDetailsScreen(
          businessRecordId: record.businessRecordId,
        ),
      ),
    );
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          'Business Record Deleted Successfully',
          FeedbackKind.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Records'),
        actions: [
          IconButton(
            tooltip: 'Manage categories',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const BusinessCategoryManagementScreen(),
              ),
            ),
            icon: const Icon(Icons.category_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addRecord,
        icon: const Icon(Icons.add),
        label: const Text('Add record'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: Container(
                  padding: AppFilterStyles.padding,
                  decoration: AppFilterStyles.decoration,
                  child: SegmentedButton<_BusinessRecordFilter>(
                    segments: [
                      for (final filter in _BusinessRecordFilter.values)
                        ButtonSegment(value: filter, label: Text(filter.label)),
                    ],
                    selected: {_filter},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) {
                      setState(() => _filter = selection.first);
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 6),
                    child: Text(
                      'Sort By',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  Container(
                    padding: AppFilterStyles.padding,
                    decoration: AppFilterStyles.decoration,
                    child: SegmentedButton<_BusinessRecordSortBy>(
                      segments: [
                        for (final sortBy in _BusinessRecordSortBy.values)
                          ButtonSegment(
                            value: sortBy,
                            label: Text(sortBy.label),
                          ),
                      ],
                      selected: {_sortBy},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) {
                        setState(() {
                          _sortBy = selection.first;
                          _sortDirection =
                              _BusinessRecordSortDirection.descending;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<_BusinessRecordSortDirection>(
                    key: ValueKey('$_sortBy:$_sortDirection'),
                    initialValue: _sortDirection,
                    decoration: const InputDecoration(labelText: 'Direction'),
                    items: [
                      DropdownMenuItem(
                        value: _BusinessRecordSortDirection.descending,
                        child: Text(
                          _sortBy == _BusinessRecordSortBy.date
                              ? 'Nearest to Farthest'
                              : 'Highest to Lowest',
                        ),
                      ),
                      DropdownMenuItem(
                        value: _BusinessRecordSortDirection.ascending,
                        child: Text(
                          _sortBy == _BusinessRecordSortBy.date
                              ? 'Farthest to Nearest'
                              : 'Lowest to Highest',
                        ),
                      ),
                    ],
                    onChanged: (direction) {
                      if (direction != null) {
                        setState(() => _sortDirection = direction);
                      }
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<List<BusinessRecord>>(
                stream: _recordsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _LoadError(
                      message: businessRecordErrorMessage(snapshot.error!),
                      onRetry: _reload,
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text('Loading business records...'),
                        ],
                      ),
                    );
                  }
                  final allRecords = snapshot.data ?? const <BusinessRecord>[];
                  final records = allRecords
                      .where(
                        (record) => switch (_filter) {
                          _BusinessRecordFilter.both => true,
                          _BusinessRecordFilter.sales => record.type == 'sales',
                          _BusinessRecordFilter.expense =>
                            record.type == 'expense',
                        },
                      )
                      .toList();
                  records.sort(_compareRecords);
                  if (records.isEmpty) {
                    return _EmptyState(
                      onAdd: _addRecord,
                      title: switch (_filter) {
                        _BusinessRecordFilter.both => null,
                        _BusinessRecordFilter.sales =>
                          'No Sales Records Found.',
                        _BusinessRecordFilter.expense =>
                          'No Expense Records Found.',
                      },
                      description: switch (_filter) {
                        _BusinessRecordFilter.both => null,
                        _BusinessRecordFilter.sales =>
                          'Add a sales record to get started.',
                        _BusinessRecordFilter.expense =>
                          'Add an expense record to get started.',
                      },
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [
                      for (final record in records)
                        Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: AppCardStyles.standard,
                          elevation: AppCardStyles.elevation,
                          shadowColor: AppCardStyles.shadowColor,
                          clipBehavior: AppCardStyles.clipBehavior,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: record.type == 'expense'
                                    ? AppColors.errorContainer
                                    : AppColors.successContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                record.type == 'expense'
                                    ? Icons.receipt_long_outlined
                                    : Icons.trending_up_outlined,
                                color: record.type == 'expense'
                                    ? AppColors.error
                                    : AppColors.success,
                              ),
                            ),
                            title: Text(
                              record.isLegacy
                                  ? 'Uncategorized legacy record'
                                  : record.categoryName ?? 'Uncategorized',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (record.isLegacy) ...[
                                    Text(
                                      'Legacy record',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: AppColors.secondaryText,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          'Sales ${formatRinggit(record.salesValue)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                color: AppColors.successText,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        Text(
                                          'Expenses ${formatRinggit(record.expenseValue)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                color: AppColors.errorText,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ] else
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            record.type == 'sales'
                                                ? 'Sales'
                                                : 'Expense',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color:
                                                      AppColors.secondaryText,
                                                ),
                                          ),
                                        ),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerRight,
                                            child: Text(
                                              formatRinggit(record.amount!),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    color:
                                                        record.type == 'expense'
                                                        ? AppColors.error
                                                        : AppColors.success,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  const SizedBox(height: 4),
                                  Text(
                                    MaterialLocalizations.of(
                                      context,
                                    ).formatMediumDate(record.recordDate),
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: AppColors.secondaryText,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _openRecord(record),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _compareRecords(BusinessRecord first, BusinessRecord second) {
    final comparison = switch (_sortBy) {
      _BusinessRecordSortBy.date => first.recordDate.compareTo(
        second.recordDate,
      ),
      _BusinessRecordSortBy.price => _recordPrice(
        first,
      ).compareTo(_recordPrice(second)),
    };
    return _sortDirection == _BusinessRecordSortDirection.descending
        ? -comparison
        : comparison;
  }

  double _recordPrice(BusinessRecord record) =>
      record.amount ?? (record.salesValue + record.expenseValue);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd, this.title, this.description});

  final VoidCallback onAdd;
  final String? title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              title ?? 'No Business Records Yet.',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              description ?? 'Add your first business record.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add record'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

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
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
