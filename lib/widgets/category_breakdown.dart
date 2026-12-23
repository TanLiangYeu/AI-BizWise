import 'dart:math';
import 'package:flutter/material.dart';

import '../models/business_analysis_model.dart';
import '../models/business_category_model.dart';
import '../services/business_category_service.dart';
import '../utils/business_record_formatters.dart';

class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({super.key, required this.analysis});
  final BusinessAnalysis analysis;
  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  late final categories = BusinessCategoryService().watchCategories();
  @override
  Widget build(BuildContext context) => StreamBuilder<List<BusinessCategory>>(
    stream: categories,
    builder: (context, snapshot) {
      final names = {
        for (final c in snapshot.data ?? <BusinessCategory>[])
          c.categoryId: c.name,
      };
      final a = widget.analysis;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Category Breakdown',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          CategoryChart(
            type: 'Sales',
            total: a.totalSales,
            items: a.salesCategoryBreakdown,
            names: names,
          ),
          const SizedBox(height: 12),
          CategoryChart(
            type: 'Expense',
            total: a.totalExpenses,
            items: a.expenseCategoryBreakdown,
            names: names,
          ),
        ],
      );
    },
  );
}

Color _color(int i) =>
    HSLColor.fromAHSL(1, (220 + i * 137.508) % 360, .66, .43).toColor();

class CategoryChart extends StatelessWidget {
  const CategoryChart({
    super.key,
    required this.type,
    required this.total,
    required this.items,
    required this.names,
  });
  final String type;
  final double total;
  final List<BusinessCategoryTotal> items;
  final Map<String, String> names;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$type Category Breakdown',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          if (items.isEmpty || total <= 0)
            Text('No ${type.toLowerCase()} records for this period.')
          else ...[
            Center(
              child: SizedBox(
                width: 200,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: CustomPaint(
                    painter: _Ring(items),
                    child: Center(
                      child: FractionallySizedBox(
                        widthFactor: .62,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatRinggit(total),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final (i, item) in items.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 16, color: _color(i)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            names[item.categoryId] ?? item.categoryName,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${formatRinggit(item.amount)}  (${item.contributionPercentage?.toStringAsFixed(1)}%)',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    ),
  );
}

class _Ring extends CustomPainter {
  _Ring(this.items);
  final List<BusinessCategoryTotal> items;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .12;
    final rect = (Offset.zero & size).deflate(pen.strokeWidth / 2);
    var angle = -pi / 2;
    for (final (i, item) in items.indexed) {
      final arc = (item.contributionPercentage ?? 0) * pi / 50;
      canvas.drawArc(rect, angle, arc, false, pen..color = _color(i));
      angle += arc;
    }
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => items != oldDelegate.items;
}
