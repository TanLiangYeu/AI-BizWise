class BusinessCategoryValidators {
  static String? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Please enter a category name.';
    if (name.length > 80) {
      return 'Category name must be 80 characters or fewer.';
    }
    return null;
  }
}
