import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/activity_report.dart';

const _labelStyle = TextStyle(
  color: AppColors.muted,
  fontSize: 12,
  height: 1.4,
);

/// Histogramme des maquettes : la dernière barre est mise en avant.
class BarChart extends StatelessWidget {
  const BarChart({
    required this.points,
    required this.format,
    this.height = 124,
    super.key,
  });

  final List<ReportPoint> points;
  final String Function(int value) format;

  /// Hauteur de la barre la plus haute.
  final double height;

  @override
  Widget build(BuildContext context) {
    final highest = points.fold(0, (value, item) => max(value, item.value));
    // Trop de barres : seules les hauteurs et quelques dates restent lisibles.
    final dense = points.length > 8;
    return SizedBox(
      height: height + 56,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (index, point) in points.indexed)
            Expanded(
              child: Semantics(
                label: '${point.label} : ${format(point.value)}',
                excludeSemantics: true,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!dense && point.value > 0)
                      FittedBox(
                        child: Text(format(point.value), style: _labelStyle),
                      ),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: dense ? .7 : .52,
                      child: Container(
                        height: highest == 0
                            ? 4
                            : max(4, height * point.value / highest),
                        decoration: BoxDecoration(
                          color: index == points.length - 1
                              ? AppColors.primary
                              : AppColors.surfaceTint,
                          borderRadius: BorderRadius.circular(dense ? 2 : 4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(height: 17, child: _AxisLabel(point.label)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Courbe des ventes quotidiennes.
class LineChart extends StatelessWidget {
  const LineChart({required this.points, required this.format, super.key});

  final List<ReportPoint> points;
  final String Function(int value) format;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 136,
        child: CustomPaint(
          painter: _LinePainter([for (final point in points) point.value]),
        ),
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          for (final point in points)
            Expanded(
              child: SizedBox(
                height: 17,
                child: _AxisLabel(
                  points.length > 8
                      ? point.label
                      : '${point.label} ${format(point.value)}',
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Libellé centré qui peut dépasser la largeur de sa barre.
class _AxisLabel extends StatelessWidget {
  const _AxisLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => OverflowBox(
    minWidth: 0,
    maxWidth: 120,
    child: Text(label, maxLines: 1, style: _labelStyle),
  );
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.values);

  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = 4.0;
    final bottom = size.height - margin;
    final highest = values.fold(0, max);
    final step = size.width / values.length;
    Offset at(int index) => Offset(
      step * (index + .5),
      highest == 0
          ? bottom
          : bottom - (bottom - margin) * values[index] / highest,
    );
    final grid = Paint()..color = AppColors.border;
    for (final height in const [0.0, 60.0, 120.0]) {
      canvas.drawLine(
        Offset(at(0).dx, bottom - height),
        Offset(at(values.length - 1).dx, bottom - height),
        grid,
      );
    }
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.primary
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    final dot = Paint()..color = AppColors.primary;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), values.length > 8 ? 3 : 4, dot);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values;
}

/// Deux cartes côte à côte de même hauteur, empilées si la place manque.
class ChartRow extends StatelessWidget {
  const ChartRow({
    required this.main,
    required this.side,
    required this.sideWidth,
    required this.height,
    required this.stacked,
    super.key,
  });

  final Widget main;
  final Widget side;
  final double sideWidth;
  final double height;
  final bool stacked;

  @override
  Widget build(BuildContext context) => stacked
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [main, const SizedBox(height: 24), side],
        )
      : ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: main),
                const SizedBox(width: 24),
                SizedBox(width: sideWidth, child: side),
              ],
            ),
          ),
        );
}

/// Indicateurs sur une ligne, ou deux par ligne si la place manque.
class StatGrid extends StatelessWidget {
  const StatGrid({
    required this.children,
    required this.columns,
    required this.gap,
    this.runGap,
    super.key,
  });

  final List<Widget> children;
  final int columns;
  final double gap;
  final double? runGap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var start = 0; start < children.length; start += columns) ...[
        if (start > 0) SizedBox(height: runGap ?? gap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child)
                  in children.skip(start).take(columns).indexed) ...[
                if (index > 0) SizedBox(width: gap),
                Expanded(child: child),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}
