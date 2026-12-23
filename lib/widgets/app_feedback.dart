import 'package:flutter/material.dart';
import '../app/theme.dart';

enum FeedbackKind { success, error, warning, info }

SnackBar appFeedback(String message, FeedbackKind kind) {
  final (background, icon) = switch (kind) {
    FeedbackKind.success => (AppColors.successText, Icons.check_circle),
    FeedbackKind.error => (AppColors.error, Icons.error),
    FeedbackKind.warning => (Colors.amber, Icons.warning_rounded),
    FeedbackKind.info => (AppColors.primary, Icons.info),
  };
  final foreground = kind == FeedbackKind.warning
      ? AppColors.primaryText
      : Colors.white;
  return SnackBar(
    backgroundColor: background,
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 3),
    margin: const EdgeInsets.all(16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    content: Row(
      children: [
        Icon(icon, color: foreground, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: foreground,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}
