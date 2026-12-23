import 'package:flutter/material.dart';

import '../../models/business_category_model.dart';
import '../../services/business_category_service.dart';
import '../../utils/business_category_validators.dart';
import '../../utils/business_record_error_messages.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_feedback.dart';

class BusinessCategoryFormScreen extends StatefulWidget {
  const BusinessCategoryFormScreen({
    super.key,
    required this.type,
    this.category,
  });

  final BusinessCategoryType type;
  final BusinessCategory? category;

  @override
  State<BusinessCategoryFormScreen> createState() =>
      _BusinessCategoryFormScreenState();
}

class _BusinessCategoryFormScreenState
    extends State<BusinessCategoryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _categoryService = BusinessCategoryService();
  bool _isSaving = false;

  bool get _isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.category?.name ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final category = widget.category;
      if (category == null) {
        await _categoryService.createCategory(
          name: _nameController.text,
          type: widget.type,
        );
      } else {
        await _categoryService.updateCategory(
          categoryId: category.categoryId,
          name: _nameController.text,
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

  @override
  Widget build(BuildContext context) {
    final typeLabel = widget.type.label;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Edit $typeLabel Category' : 'Add $typeLabel Category',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '$typeLabel Category',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nameController,
                      enabled: !_isSaving,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Category Name',
                        prefixIcon: Icon(Icons.label_outline),
                      ),
                      validator: BusinessCategoryValidators.name,
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: _isEditing
                          ? 'Save changes'
                          : 'Save $typeLabel Category',
                      isLoading: _isSaving,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
