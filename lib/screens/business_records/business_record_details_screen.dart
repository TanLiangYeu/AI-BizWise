import 'package:flutter/material.dart';

import '../../models/business_category_model.dart';
import '../../models/business_record_model.dart';
import '../../services/business_record_service.dart';
import '../../utils/business_record_error_messages.dart';
import '../../utils/business_record_formatters.dart';
import '../../widgets/app_feedback.dart';
import '../shared/business_record_form_screen.dart';

class BusinessRecordDetailsScreen extends StatefulWidget {
  const BusinessRecordDetailsScreen({
    super.key,
    required this.businessRecordId,
  });

  final String businessRecordId;

  @override
  State<BusinessRecordDetailsScreen> createState() =>
      _BusinessRecordDetailsScreenState();
}

class _BusinessRecordDetailsScreenState
    extends State<BusinessRecordDetailsScreen> {
  final _recordService = BusinessRecordService();
  late Stream<BusinessRecord?> _recordStream;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _recordStream = _recordService.watchRecord(widget.businessRecordId);
  }

  Future<void> _edit(BusinessRecord record) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BusinessRecordFormScreen(
          type: BusinessCategoryType.fromValue(record.type),
          record: record,
        ),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          'Business Record Updated Successfully',
          FeedbackKind.success,
        ),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Business Record?'),
        content: const Text(
          'Are you sure you want to delete this business record?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await _recordService.deleteRecord(widget.businessRecordId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(businessRecordErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Record Details'),
        actions: [
          StreamBuilder<BusinessRecord?>(
            stream: _recordStream,
            builder: (context, snapshot) {
              final record = snapshot.data;
              if (record == null || record.isLegacy) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: 'Edit business record',
                onPressed: _isDeleting ? null : () => _edit(record),
                icon: const Icon(Icons.edit_outlined),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<BusinessRecord?>(
          stream: _recordStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _DetailsMessage(
                message: businessRecordErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final record = snapshot.data;
            if (record == null) {
              return const _DetailsMessage(
                message: 'This business record could not be found.',
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SizedBox(height: 8),
                CircleAvatar(
                  radius: 38,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: const Icon(Icons.receipt_long_outlined, size: 40),
                ),
                const SizedBox(height: 18),
                Text(
                  'Business Record Details',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),
                if (record.isLegacy) ...[
                  const _RecordDetail(
                    label: 'Record Type',
                    value: 'Legacy (uncategorized)',
                  ),
                  _RecordDetail(
                    label: 'Sales Amount',
                    value: formatRinggit(record.salesValue),
                  ),
                  _RecordDetail(
                    label: 'Expense Amount',
                    value: formatRinggit(record.expenseValue),
                  ),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'This older record is preserved and included in dashboard totals, but it has not been assigned a category. It cannot be edited until it is manually categorized.',
                      ),
                    ),
                  ),
                ] else ...[
                  _RecordDetail(
                    label: 'Type',
                    value: record.type == 'sales' ? 'Sales' : 'Expense',
                  ),
                  _RecordDetail(
                    label: 'Category',
                    value: record.categoryName ?? 'Uncategorized',
                  ),
                  _RecordDetail(
                    label: 'Amount',
                    value: formatRinggit(record.amount!),
                  ),
                  _RecordDetail(
                    label: 'Note',
                    value: record.note.isEmpty ? 'Not provided' : record.note,
                    secondaryValue: true,
                  ),
                ],
                _RecordDetail(
                  label: 'Record Date',
                  value: MaterialLocalizations.of(
                    context,
                  ).formatMediumDate(record.recordDate),
                  secondaryValue: true,
                ),
                if (record.createdAt != null)
                  _RecordDetail(
                    label: 'Created',
                    value: MaterialLocalizations.of(
                      context,
                    ).formatMediumDate(record.createdAt!),
                    secondaryValue: true,
                  ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: _isDeleting ? null : _delete,
                  icon: _isDeleting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline),
                  label: Text(
                    _isDeleting ? 'Deleting...' : 'Delete business record',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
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

class _RecordDetail extends StatelessWidget {
  const _RecordDetail({
    required this.label,
    required this.value,
    this.secondaryValue = false,
  });

  final String label;
  final String value;
  final bool secondaryValue;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: secondaryValue
                  ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )
                  : Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsMessage extends StatelessWidget {
  const _DetailsMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
