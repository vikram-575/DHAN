import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/models/analytics.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class BuyingLoadingBarChart extends StatelessWidget {
  const BuyingLoadingBarChart({
    super.key,
    required this.metrics,
    this.height = 170,
  });

  final List<DailyMetric> metrics;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'Add buying or loading entries to see daily trends.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ),
      );
    }

    final shown = metrics.length > 7 ? metrics.sublist(metrics.length - 7) : metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarChartPainter(shown),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendDot(AppColors.primary, 'Buying (kg)'),
            const SizedBox(width: 18),
            _legendDot(AppColors.loading, 'Loading (kg)'),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
        ],
      );
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter(this.metrics);
  final List<DailyMetric> metrics;

  @override
  void paint(Canvas canvas, Size size) {
    const bottomPad = 24.0;
    const topPad = 14.0;
    final chartH = size.height - bottomPad - topPad;
    final chartW = size.width;

    final maxVal = metrics.fold<double>(
      1.0,
      (prev, m) => math.max(prev, math.max(m.buyingKg, m.loadingKg)),
    );

    final gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;

    for (var i = 0; i <= 3; i++) {
      final y = topPad + (chartH * i / 3);
      canvas.drawLine(Offset(0, y), Offset(chartW, y), gridPaint);
    }

    final slotW = chartW / metrics.length;
    final barW = math.min(16.0, slotW * 0.28);
    final gap = math.min(4.0, slotW * 0.06);

    final buyPaint = Paint()..color = AppColors.primary;
    final loadPaint = Paint()..color = AppColors.loading;

    for (var i = 0; i < metrics.length; i++) {
      final m = metrics[i];
      final centerX = slotW * i + slotW / 2;

      final buyH = (m.buyingKg / maxVal) * chartH;
      final buyRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(centerX - barW - gap / 2, topPad + chartH - buyH, barW, buyH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      if (buyH > 0.5) canvas.drawRRect(buyRect, buyPaint);

      final loadH = (m.loadingKg / maxVal) * chartH;
      final loadRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(centerX + gap / 2, topPad + chartH - loadH, barW, loadH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      if (loadH > 0.5) canvas.drawRRect(loadRect, loadPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: AppFormat.dayMonth(m.day),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, fontWeight: FontWeight.w500),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW);
      tp.paint(canvas, Offset(centerX - tp.width / 2, size.height - bottomPad + 6));
    }

    final maxLabel = TextPainter(
      text: TextSpan(
        text: AppFormat.kg(maxVal),
        style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    maxLabel.paint(canvas, const Offset(0, 0));
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) => oldDelegate.metrics != metrics;
}

class StockDistributionBar extends StatelessWidget {
  const StockDistributionBar({super.key, required this.stocks});
  final List<VarietyStockSummary> stocks;

  static const List<Color> palette = [
    AppColors.primary,
    AppColors.amber,
    AppColors.loading,
    Color(0xFF6B5CA5),
    Color(0xFF2D8A68),
    Color(0xFFB55D2B),
  ];

  @override
  Widget build(BuildContext context) {
    final positive = stocks.where((s) => s.availableKg > 0).toList();
    final totalKg = positive.fold<double>(0.0, (sum, s) => sum + s.availableKg);
    if (totalKg <= 0) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (var i = 0; i < positive.length; i++)
                  Expanded(
                    flex: math.max(1, (positive[i].availableKg * 100 / totalKg).round()),
                    child: Container(
                      margin: EdgeInsets.only(right: i == positive.length - 1 ? 0 : 2),
                      color: palette[i % palette.length],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (var i = 0; i < positive.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: palette[i % palette.length],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${positive[i].variety.name} (${((positive[i].availableKg / totalKg) * 100).toStringAsFixed(0)}%)',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class RateTrendChart extends StatelessWidget {
  const RateTrendChart({super.key, required this.metrics, this.height = 140});
  final List<DailyMetric> metrics;
  final double height;

  @override
  Widget build(BuildContext context) {
    final points = metrics.where((m) => m.buyingWeightedRateKg > 0).toList();
    if (points.length < 2) {
      return SizedBox(
        height: 60,
        child: const Center(
          child: Text(
            'Need at least 2 days of buying records to chart rate trend.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _RateTrendPainter(points)),
    );
  }
}

class _RateTrendPainter extends CustomPainter {
  _RateTrendPainter(this.points);
  final List<DailyMetric> points;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 8.0;
    const padR = 8.0;
    const padT = 18.0;
    const padB = 22.0;
    final w = size.width - padL - padR;
    final h = size.height - padT - padB;

    var minR = points.first.buyingWeightedRateKg;
    var maxR = points.first.buyingWeightedRateKg;
    for (final p in points) {
      if (p.buyingWeightedRateKg < minR) minR = p.buyingWeightedRateKg;
      if (p.buyingWeightedRateKg > maxR) maxR = p.buyingWeightedRateKg;
    }
    final range = math.max(1.0, maxR - minR);

    final path = Path();
    final fillPath = Path();
    final offsets = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final x = padL + (w * i / (points.length - 1));
      final norm = (points[i].buyingWeightedRateKg - minR) / range;
      final y = padT + h * (1 - norm);
      offsets.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, padT + h);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(offsets.last.dx, padT + h);
    fillPath.close();

    final fillPaint = Paint()
      ..color = AppColors.amber.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = AppColors.amber
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = AppColors.amber;
    final innerPaint = Paint()..color = Colors.white;
    for (final o in offsets) {
      canvas.drawCircle(o, 4.5, dotPaint);
      canvas.drawCircle(o, 2.2, innerPaint);
    }

    final hiTp = TextPainter(
      text: TextSpan(
        text: 'High ₹${maxR.toStringAsFixed(2)}/kg',
        style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    hiTp.paint(canvas, Offset(padL, 0));

    final loTp = TextPainter(
      text: TextSpan(
        text: 'Low ₹${minR.toStringAsFixed(2)}/kg',
        style: const TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    loTp.paint(canvas, Offset(size.width - loTp.width - padR, size.height - 16));
  }

  @override
  bool shouldRepaint(covariant _RateTrendPainter oldDelegate) => oldDelegate.points != points;
}
