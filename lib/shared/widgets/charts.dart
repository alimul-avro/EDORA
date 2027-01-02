import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/edora_colors.dart';
import '../../shared/models/dashboard.dart';

/// Lightweight painters instead of a chart dependency: the dashboard only needs
/// a trend line and labelled bars, and these stay crisp at any width.
class MiniLineChart extends StatelessWidget {
  const MiniLineChart({super.key, required this.points, this.height = 140});

  final List<MetricPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            MaterialLocalizations.of(context).okButtonLabel.isNotEmpty ? '' : '',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _LineChartPainter(
          points: points,
          line: EdoraColors.secondary,
          fill: EdoraColors.secondary.withValues(alpha: 0.14),
          grid: tokens.chartGrid,
          labelStyle: (Theme.of(context).textTheme.labelSmall ?? const TextStyle()).copyWith(fontSize: 10, color: tokens.mutedText),
          textDirection: Directionality.of(context),
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.points,
    required this.line,
    required this.fill,
    required this.grid,
    required this.labelStyle,
    required this.textDirection,
  });

  final List<MetricPoint> points;
  final Color line;
  final Color fill;
  final Color grid;
  final TextStyle labelStyle;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    const labelHeight = 18.0;
    final chartHeight = size.height - labelHeight;
    final maxValue = points.map((p) => p.value).fold<double>(0, math.max);
    final top = maxValue <= 0 ? 1.0 : maxValue * 1.15;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = chartHeight / 3 * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final dx = points.length == 1 ? 0.0 : size.width / (points.length - 1);
    final path = Path();
    final fillPath = Path();
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1 ? size.width / 2 : dx * i;
      final y = chartHeight - (points[i].value / top) * (chartHeight - 8) - 4;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, chartHeight);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
      if (i == points.length - 1) {
        fillPath.lineTo(x, chartHeight);
        fillPath.close();
      }
    }
    canvas.drawPath(fillPath, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1 ? size.width / 2 : dx * i;
      final y = chartHeight - (points[i].value / top) * (chartHeight - 8) - 4;
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = line);
      final painter = TextPainter(
        text: TextSpan(text: _shortLabel(points[i].label), style: labelStyle),
        textDirection: textDirection,
      )..layout();
      painter.paint(
        canvas,
        Offset((x - painter.width / 2).clamp(0, size.width - painter.width), chartHeight + 4),
      );
    }
  }

  String _shortLabel(String raw) {
    if (raw.length == 7 && raw.contains('-')) {
      const months = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      final month = int.tryParse(raw.substring(5, 7));
      if (month != null && month >= 1 && month <= 12) return months[month - 1];
    }
    return raw;
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.line != line || oldDelegate.grid != grid || oldDelegate.labelStyle != labelStyle;
}

class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.values, this.height = 160});

  final List<ClassStrength> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    if (values.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text('—', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText)),
        ),
      );
    }
    final maxValue = values.map((v) => v.students).fold<int>(0, math.max).toDouble();
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (final item in values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      '${item.students}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText, fontSize: 9),
                    ),
                    const SizedBox(height: 2),
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: maxValue == 0 ? 0.02 : (item.students / maxValue).clamp(0.02, 1),
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          // One or two classes should still look like bars, not like a wall.
                          constraints: const BoxConstraints(maxWidth: 56),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: <Color>[EdoraColors.primary, EdoraColors.secondary],
                            ),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.className,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
