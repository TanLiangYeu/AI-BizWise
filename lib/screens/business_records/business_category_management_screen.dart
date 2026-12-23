import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/business_category_model.dart';
import '../../services/business_category_service.dart';
import '../../utils/business_record_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../shared/business_category_form_screen.dart';

class BusinessCategoryManagementScreen extends StatefulWidget {
  const BusinessCategoryManagementScreen({super.key});

  @override
  State<BusinessCategoryManagementScreen> createState() =>
      _BusinessCategoryManagementScreenState();
}

class _BusinessCategoryManagementScreenState
    extends State<BusinessCategoryManagementScreen> {
  final _categoryService = BusinessCategoryService();
  late Stream<List<BusinessCategory>> _categoriesStream;
  final Set<String> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    _categoriesStream = _categoryService.watchCategories();
  }

  void _reload() {
    setState(() => _categoriesStream = _categoryService.watchCategories());
  }

  Future<void> _openForm(
    BusinessCategoryType type, [
    BusinessCategory? category,
  ]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            BusinessCategoryFormScreen(type: type, category: category),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          category == null
              ? '${type.label} Category Added Successfully'
              : '${type.label} Category Updated Successfully',
          FeedbackKind.success,
        ),
      );
    }
  }

  Future<void> _delete(BusinessCategory category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text('Are you sure you want to delete "${category.name}"?'),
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
    setState(() => _deletingIds.add(category.categoryId));
    try {
      await _categoryService.deleteCategory(category.categoryId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback('Category Deleted Successfully', FeedbackKind.success),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(businessRecordErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _deletingIds.remove(category.categoryId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Categories')),
      body: SafeArea(
        child: StreamBuilder<List<BusinessCategory>>(
          stream: _categoriesStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _CategoryError(
                message: businessRecordErrorMessage(snapshot.error!),
                onRetry: _reload,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final categories = snapshot.data ?? const <BusinessCategory>[];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final type in BusinessCategoryType.values)
                  _CategorySection(
                    type: type,
                    categories: categories
                        .where((category) => category.type == type)
                        .toList(),
                    deletingIds: _deletingIds,
                    onAdd: () => _openForm(type),
                    onEdit: (category) => _openForm(type, category),
                    onDelete: _delete,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.type,
    required this.categories,
    required this.deletingIds,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final BusinessCategoryType type;
  final List<BusinessCategory> categories;
  final Set<String> deletingIds;
  final VoidCallback onAdd;
  final ValueChanged<BusinessCategory> onEdit;
  final ValueChanged<BusinessCategory> onDelete;

  @override
  Widget build(BuildContext context) {
    final title = '${type.label} Categories';
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            if (categories.isEmpty)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text('No ${type.label} categories yet.'),
              )
            else
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: type == BusinessCategoryType.sales
                                ? AppColors.successContainer
                                : AppColors.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.category_outlined,
                            color: type == BusinessCategoryType.sales
                                ? AppColors.success
                                : AppColors.error,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            category.name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Edit category',
                          onPressed: deletingIds.contains(category.categoryId)
                              ? null
                              : () => onEdit(category),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete category',
                          onPressed: deletingIds.contains(category.categoryId)
                              ? null
                              : () => onDelete(category),
                          icon: deletingIds.contains(category.categoryId)
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text('Add $title'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryError extends StatelessWidget {
  const _CategoryError({required this.message, required this.onRetry});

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
