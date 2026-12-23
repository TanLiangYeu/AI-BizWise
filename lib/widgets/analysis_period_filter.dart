import 'package:flutter/material.dart';

import '../models/business_analysis_model.dart';

class AnalysisPeriodFilter extends StatelessWidget {
  const AnalysisPeriodFilter({
    super.key,
    required this.period,
    required this.range,
    required this.onChanged,
    this.showLabel = true,
  });

  final BusinessAnalysisPeriod period;
  final DateTimeRange? range;
  final void Function(BusinessAnalysisPeriod, DateTimeRange?) onChanged;
  final bool showLabel;

  Future<void> _select(
    BuildContext context,
    BusinessAnalysisPeriod? value,
  ) async {
    if (value == null) return;
    if (value != BusinessAnalysisPeriod.custom) {
      if (value != period) onChanged(value, null);
      return;
    }
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: range,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Custom Date Range',
      fieldStartLabelText: 'Start Date',
      fieldEndLabelText: 'End Date',
    );
    if (context.mounted && picked != null && picked != range) {
      onChanged(value, picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InputDecorator(
          decoration: InputDecoration(
            labelText: showLabel ? 'Analysis Period' : null,
            prefixIcon: const Icon(Icons.date_range_outlined),
            border: showLabel ? null : const OutlineInputBorder(),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<BusinessAnalysisPeriod>(
              value: period,
              isExpanded: true,
              isDense: true,
              items: [
                for (final option in BusinessAnalysisPeriod.values)
                  DropdownMenuItem(value: option, child: Text(option.label)),
              ],
              onChanged: (value) => _select(context, value),
            ),
          ),
        ),
        if (range != null)
          TextButton.icon(
            onPressed: () => _select(context, BusinessAnalysisPeriod.custom),
            icon: const Icon(Icons.edit_calendar_outlined),
            label: Text(BusinessAnalysis.formatRange(range!.start, range!.end)),
          ),
      ],
    );
  }
}
