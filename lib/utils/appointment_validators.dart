import 'package:flutter/material.dart';

class AppointmentValidators {
  static String? customer(String? value) {
    if (value == null || value.isEmpty) return 'Select a customer.';
    return null;
  }

  static String? date(DateTime? value) {
    if (value == null) return 'Select an appointment date.';
    return null;
  }

  static String? time(TimeOfDay? value) {
    if (value == null) return 'Select an appointment time.';
    return null;
  }

  static String? location(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Location is required.';
    }
    if (value.trim().length > 200) {
      return 'Location must be 200 characters or fewer.';
    }
    return null;
  }
}
