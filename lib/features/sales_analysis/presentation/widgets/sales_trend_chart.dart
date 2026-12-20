import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/sales_analysis_entities.dart';
import '../utils/sales_analysis_formatters.dart';

/// Graphique combiné (barres + courbe de tendance) pour visualiser l'évolution
/// du chiffre d'affaires par intervalle sans dépendance externe.
class SalesTrendChart extends StatefulWidget {
  const SalesTrendChart({
    super.key,
    required this.trends,
    this.height = 220,
  });

  final SalesTrendSummary trends;
  final double height;

  @override
  State<SalesTrendChart> createState() => _SalesTrendChartState();
}

class _SalesTrendChartState extends State<SalesTrendChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant SalesTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trends != widget.trends) {
      _selectedIndex = null;
    }
  }

  int _defaultSelectedIndex(List<SalesTrendPoint> points) {
    var bestIdx = 0;
    for (var i = 1; i < points.length; i++) {
      if (points[i].revenue >= points[bestIdx].revenue) {
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.trends.points;
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final activeIdx =
        (_selectedIndex != null && _selectedIndex! < points.length)
            ? _selectedIndex!
            : _defaultSelectedIndex(points);
    final activePoint = points[activeIdx];
    final maxRevenue = points.map((p) => p.revenue).reduce(math.max);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.show_chart_rounded,
                      size: 18,
                      color: cs.primary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Évolution du chiffre d\'affaires',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${activePoint.label} · ${formatFcfa(activePoint.revenue)} '
                    '(${activePoint.saleCount} v. · '
                    '${formatQuantitySold(activePoint.quantitySold)} u)',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: widget.height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _YAxisLabels(maxRevenue: maxRevenue),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const minSlotWidth = 42.0;
                        final contentWidth = math.max(
                          constraints.maxWidth,
                          points.length * minSlotWidth,
                        );
                        final needsScroll = contentWidth > constraints.maxWidth;

                        final chartBody = SizedBox(
                          width: contentWidth,
                          height: constraints.maxHeight,
                          child: _TrendPlotArea(
                            points: points,
                            maxRevenue: maxRevenue,
                            activeIndex: activeIdx,
                            onSelect: (idx) => setState(() {
                              _selectedIndex = idx;
                            }),
                          ),
                        );

                        if (!needsScroll) return chartBody;
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: chartBody,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _YAxisLabels extends StatelessWidget {
  const _YAxisLabels({required this.maxRevenue});

  final int maxRevenue;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 10,
        );
    final mid = (maxRevenue / 2).round();

    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(_compactFcfa(maxRevenue), style: style),
          Text(_compactFcfa(mid), style: style),
          Text('0', style: style),
        ],
      ),
    );
  }

  String _compactFcfa(int amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(0)}k';
    }
    return '$amount';
  }
}

class _TrendPlotArea extends StatelessWidget {
  const _TrendPlotArea({
    required this.points,
    required this.maxRevenue,
    required this.activeIndex,
    required this.onSelect,
  });

  final List<SalesTrendPoint> points;
  final int maxRevenue;
  final int activeIndex;
  final ValueChanged<int> onSelect;

  static const double _labelHeight = 26;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Positioned.fill(
          bottom: _labelHeight,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _TrendGridAndLinePainter(
                points: points,
                maxRevenue: maxRevenue,
                activeIndex: activeIndex,
                gridColor: cs.outlineVariant.withValues(alpha: 0.45),
                lineColor: cs.tertiary,
                dotFillColor: cs.surface,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < points.length; i++)
                Expanded(
                  child: _BarSlot(
                    point: points[i],
                    fraction: maxRevenue > 0
                        ? (points[i].revenue / maxRevenue).clamp(0.0, 1.0)
                        : 0.0,
                    isSelected: i == activeIndex,
                    labelHeight: _labelHeight,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarSlot extends StatelessWidget {
  const _BarSlot({
    required this.point,
    required this.fraction,
    required this.isSelected,
    required this.labelHeight,
    required this.onTap,
  });

  final SalesTrendPoint point;
  final double fraction;
  final bool isSelected;
  final double labelHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Tooltip(
      message: '${point.label} : ${formatFcfa(point.revenue)}\n'
          '${point.saleCount} vente(s) · '
          '${formatQuantitySold(point.quantitySold)} u',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final rawH = c.maxHeight * fraction;
                      final barH = point.revenue > 0
                          ? math.max(rawH, 4.0)
                          : 2.0;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: isSelected ? 20 : 16,
                        height: barH,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? cs.primary
                              : cs.primary.withValues(alpha: 0.35),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              SizedBox(
                height: labelHeight,
                child: Center(
                  child: Text(
                    point.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w400,
                      color: isSelected
                          ? cs.primary
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendGridAndLinePainter extends CustomPainter {
  const _TrendGridAndLinePainter({
    required this.points,
    required this.maxRevenue,
    required this.activeIndex,
    required this.gridColor,
    required this.lineColor,
    required this.dotFillColor,
  });

  final List<SalesTrendPoint> points;
  final int maxRevenue;
  final int activeIndex;
  final Color gridColor;
  final Color lineColor;
  final Color dotFillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (final ratio in [0.0, 0.5, 1.0]) {
      final y = size.height * (1 - ratio);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.length < 2 || maxRevenue <= 0) return;

    final slotWidth = size.width / points.length;
    final offsets = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = slotWidth * (i + 0.5);
      final frac = (points[i].revenue / maxRevenue).clamp(0.0, 1.0);
      final y = size.height * (1 - frac);
      offsets.add(Offset(x, y));
    }

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 1; i < offsets.length; i++) {
      path.lineTo(offsets[i].dx, offsets[i].dy);
    }
    canvas.drawPath(path, linePaint);

    final fillPaint = Paint()..color = dotFillColor;
    final strokeDotPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < offsets.length; i++) {
      final radius = i == activeIndex ? 4.5 : 3.0;
      canvas.drawCircle(offsets[i], radius, fillPaint);
      canvas.drawCircle(offsets[i], radius, strokeDotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendGridAndLinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.maxRevenue != maxRevenue ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.lineColor != lineColor;
  }
}
