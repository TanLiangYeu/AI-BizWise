import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'task_model.dart';

class ActionTaskDraft {
  ActionTaskDraft(this.userId, this.summaryId, this.meetingTitle, this.item);
  final String userId, summaryId, meetingTitle, item;
  String get id =>
      'action_${sha256.convert(utf8.encode(jsonEncode([userId, summaryId, item.trim().toLowerCase().replaceAll(RegExp(r"\s+"), " ")])))}';
  String get title =>
      item.length <= 120 ? item : String.fromCharCodes(item.runes.take(60));
  String get description => 'Meeting: $meetingTitle\n\n$item';
  TaskPriority get priority => TaskPriority.medium;

  DateTime? get dueDate {
    final match = RegExp(
      r'\b(?:due(?: date)?|deadline|by)\s*:?\s*(\d{4}-\d\d-\d\d)\b',
      caseSensitive: false,
    ).firstMatch(item);
    if (match == null) return null;
    final date = DateTime.tryParse(match[1]!);
    return date != null &&
            date.year >= 1900 &&
            date.year < 2100 &&
            date.toIso8601String().startsWith(match[1]!)
        ? date
        : null;
  }

  static bool actionable(String value) =>
      value.trim().isNotEmpty &&
      !RegExp(
        r'^(?:none|n/a|no specific information was provided|no action items.*|none identified|not specified)\.?$',
        caseSensitive: false,
      ).hasMatch(value.trim());
}
