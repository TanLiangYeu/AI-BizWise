import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/business_category_model.dart';
import '../../models/business_record_model.dart';
import '../../services/business_category_service.dart';
import '../../services/business_record_service.dart';
import '../../utils/business_record_error_messages.dart';
import '../../utils/business_record_validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_feedback.dart';
import '../business_records/business_category_management_screen.dart';
import 'business_category_form_screen.dart';

class BusinessRecordFormScreen extends StatefulWidget {
  const BusinessRecordFormScreen({super.key, required this.type, this.record});

  final BusinessCategoryType type;
  final BusinessRecord? record;

  @override
  State<BusinessRecordFormScreen> createState() =>
      _BusinessRecordFormScreenState();
}

class _BusinessRecordFormScreenState extends State<BusinessRecordFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _recordService = BusinessRecordService();
  final _categoryService = BusinessCategoryService();
  late Stream<List<BusinessCategory>> _categoriesStream;
  String? _categoryId;
  DateTime? _recordDate;
  bool _isSaving = false;

  bool get _isEditing => widget.record != null;
  String get _type => widget.type.name;
  String get _typeLabel => widget.type.label;

  @override
  void initState() {
    super.initState();
    _categoriesStream = _categoryService.watchCategories();
    final record = widget.record;
    if (record != null) {
      _categoryId = record.categoryId;
      _amountController.text = record.amount!.toStringAsFixed(2);
      _noteController.text = record.note;
      _recordDate = record.recordDate;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final date = _recordDate;
    final categoryId = _categoryId;
    if (date == null || categoryId == null) return;

    setState(() => _isSaving = true);
    try {
      final amount = double.parse(_amountController.text.trim());
      final record = widget.record;
      if (record == null) {
        await _recordService.createRecord(
          type: _type,
          categoryId: categoryId,
          amount: amount,
          recordDate: date,
          note: _noteController.text,
        );
      } else {
        await _recordService.updateRecord(
          businessRecordId: record.businessRecordId,
          categoryId: categoryId,
          amount: amount,
          recordDate: date,
          note: _noteController.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(businessRecordErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _chooseDate(FormFieldState<DateTime> field) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _recordDate ?? today,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (selected != null) {
      setState(() => _recordDate = selected);
      field.didChange(selected);
    }
  }

  Future<void> _addCategory() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BusinessCategoryFormScreen(type: widget.type),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _categoriesStream = _categoryService.watchCategories();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${_isEditing ? 'Edit' : 'Add'} $_typeLabel Record'),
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
      body: SafeArea(
        child: StreamBuilder<List<BusinessCategory>>(
          stream: _categoriesStream,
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
              return const Center(child: CircularProgressIndicator());
            }
            final categories = (snapshot.data ?? const <BusinessCategory>[])
                .where((category) => category.type == widget.type)
                .toList(growable: false);
            if (categories.isEmpty) {
              return _NoCategories(type: widget.type, onCreate: _addCategory);
            }
            final selectedCategoryId =
                categories.any((category) => category.categoryId == _categoryId)
                ? _categoryId
                : null;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey(selectedCategoryId),
                          initialValue: selectedCategoryId,
                          decoration: InputDecoration(
                            labelText: '$_typeLabel Category',
                            prefixIcon: const Icon(Icons.category_outlined),
                          ),
                          items: [
                            for (final category in categories)
                              DropdownMenuItem(
                                value: category.categoryId,
                                child: Text(
                                  category.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          validator: (value) =>
                              value == null ? 'Select a category.' : null,
                          onChanged: _isSaving
                              ? null
                              : (value) => setState(() => _categoryId = value),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _amountController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[-0-9.]'),
                            ),
                          ],
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            prefixText: 'RM ',
                            prefixIcon: Icon(
                              widget.type == BusinessCategoryType.sales
                                  ? Icons.trending_up_outlined
                                  : Icons.receipt_long_outlined,
                            ),
                          ),
                          validator: widget.type == BusinessCategoryType.sales
                              ? BusinessRecordValidators.salesAmount
                              : BusinessRecordValidators.expenseAmount,
                        ),
                        const SizedBox(height: 16),
                        FormField<DateTime>(
                          initialValue: _recordDate,
                          validator: BusinessRecordValidators.recordDate,
                          builder: (field) => InkWell(
                            onTap: _isSaving ? null : () => _chooseDate(field),
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Date',
                                prefixIcon: const Icon(
                                  Icons.calendar_today_outlined,
                                ),
                                errorText: field.errorText,
                              ),
                              child: Text(
                                _recordDate == null
                                    ? 'Select record date'
                                    : MaterialLocalizations.of(
                                        context,
                                      ).formatMediumDate(_recordDate!),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _noteController,
                          enabled: !_isSaving,
                          maxLength: 500,
                          minLines: 2,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                            labelText: 'Note (Optional)',
                            prefixIcon: Icon(Icons.notes_outlined),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 24),
                        AppButton(
                          label: _isEditing
                              ? 'Save changes'
                              : 'Save $_typeLabel Record',
                          isLoading: _isSaving,
                          onPressed: _save,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NoCategories extends StatelessWidget {
  const _NoCategories({required this.type, required this.onCreate});

  final BusinessCategoryType type;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.category_outlined, size: 48),
            const SizedBox(height: 12),
            Text(
              'No ${type.label} Categories Available',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Create a ${type.label.toLowerCase()} category before adding this record.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: Text('Create ${type.label} Category'),
            ),
          ],
        ),
      ),
    );
  }
}
