import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../fuzzy_tsukamoto/domain/functions/membership_function.dart';

/// Cartesian Fuzzy membership chart plotting `Rendah`, `Sedang`, and `Tinggi`
/// curves directly from [VariableFuzzySets], with optional student crisp input
/// marker and active membership intersection dots `(x, μ(x))`.
class FuzzyVariableCurveChart extends StatelessWidget {
  const FuzzyVariableCurveChart({
    super.key,
    required this.sets,
    required this.minDomain,
    required this.maxDomain,
    this.inputValue,
    this.membership,
    this.valueSuffix = '',
    this.height = 176,
  });

  final VariableFuzzySets sets;
  final double minDomain;
  final double maxDomain;
  final double? inputValue;
  final VariableMembership? membership;
  final String valueSuffix;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final isDark = theme.brightness == Brightness.dark;

    final lowColor = isDark ? const Color(0xFFE07B83) : const Color(0xFFC45B63);
    final medColor = isDark ? const Color(0xFFE5B454) : const Color(0xFFC18A24);
    final highColor = isDark
        ? const Color(0xFF6DB888)
        : const Color(0xFF4F8A63);

    return Semantics(
      label:
          'Grafik fungsi keanggotaan ${sets.variableName} rentang ${sets.domainLabel}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Kurva ${sets.variableName}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                _CurveLegendItem(label: 'Rendah', color: lowColor),
                _CurveLegendItem(label: 'Sedang', color: medColor),
                _CurveLegendItem(label: 'Tinggi', color: highColor),
                if (inputValue != null)
                  _CurveLegendItem(
                    label: 'Input (${_formatTick(inputValue!)}$valueSuffix)',
                    color: theme.colorScheme.primary,
                    isDashed: true,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: height,
              child: CustomPaint(
                painter: _VariableMembershipPainter(
                  sets: sets,
                  minDomain: minDomain,
                  maxDomain: maxDomain,
                  inputValue: inputValue,
                  membership: membership,
                  lowColor: lowColor,
                  medColor: medColor,
                  highColor: highColor,
                  axisColor: theme.colorScheme.onSurfaceVariant,
                  gridColor: colors.cardBorder,
                  markerColor: theme.colorScheme.primary,
                  labelColor: theme.colorScheme.onSurfaceVariant,
                  dotStrokeColor:
                      theme.cardTheme.color ?? theme.colorScheme.surface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cartesian Fuzzy Tsukamoto monotonic consequent chart (`0 – 100`) plotting
/// `Prioritas Rendah` (linear decreasing `0 – 50`) and `Prioritas Tinggi`
/// (linear increasing `50 – 100`), with optional active rule `(z_i, α)` markers.
class FuzzyConsequentCurveChart extends StatelessWidget {
  const FuzzyConsequentCurveChart({
    super.key,
    required this.lowConsequent,
    required this.highConsequent,
    this.activeRules = const [],
    this.finalScore,
    this.height = 176,
  });

  final MonotonicConsequentMF lowConsequent;
  final MonotonicConsequentMF highConsequent;
  final List<RuleEvaluation> activeRules;
  final double? finalScore;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final isDark = theme.brightness == Brightness.dark;

    final lowColor = isDark ? const Color(0xFF6DB888) : const Color(0xFF4F8A63);
    final highColor = isDark
        ? const Color(0xFFE07B83)
        : const Color(0xFFC45B63);

    return Semantics(
      label: 'Grafik fungsi keanggotaan output Prioritas Rendah dan Prioritas Tinggi skala 0 sampai 100',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Kurva Output Konsekuen (Skala z: 0 – 100)',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                _CurveLegendItem(label: 'Prioritas Rendah', color: lowColor),
                _CurveLegendItem(label: 'Prioritas Tinggi', color: highColor),
                if (finalScore != null)
                  _CurveLegendItem(
                    label: 'Z* = ${finalScore!.toStringAsFixed(2)}',
                    color: theme.colorScheme.primary,
                    isDashed: true,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: height,
              child: CustomPaint(
                painter: _ConsequentPainter(
                  lowConsequent: lowConsequent,
                  highConsequent: highConsequent,
                  activeRules: activeRules,
                  finalScore: finalScore,
                  lowColor: lowColor,
                  highColor: highColor,
                  axisColor: theme.colorScheme.onSurfaceVariant,
                  gridColor: colors.cardBorder,
                  markerColor: theme.colorScheme.primary,
                  labelColor: theme.colorScheme.onSurfaceVariant,
                  dotStrokeColor:
                      theme.cardTheme.color ?? theme.colorScheme.surface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurveLegendItem extends StatelessWidget {
  const _CurveLegendItem({
    required this.label,
    required this.color,
    this.isDashed = false,
  });

  final String label;
  final Color color;
  final bool isDashed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDashed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 5, height: 2.5, color: color),
              const SizedBox(width: 2),
              Container(width: 5, height: 2.5, color: color),
            ],
          )
        else
          Container(
            width: 14,
            height: 3,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _VariableMembershipPainter extends CustomPainter {
  _VariableMembershipPainter({
    required this.sets,
    required this.minDomain,
    required this.maxDomain,
    required this.inputValue,
    required this.membership,
    required this.lowColor,
    required this.medColor,
    required this.highColor,
    required this.axisColor,
    required this.gridColor,
    required this.markerColor,
    required this.labelColor,
    required this.dotStrokeColor,
  });

  final VariableFuzzySets sets;
  final double minDomain;
  final double maxDomain;
  final double? inputValue;
  final VariableMembership? membership;
  final Color lowColor;
  final Color medColor;
  final Color highColor;
  final Color axisColor;
  final Color gridColor;
  final Color markerColor;
  final Color labelColor;
  final Color dotStrokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 32.0;
    const rightPad = 12.0;
    const topPad = 12.0;
    const bottomPad = 24.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);
    final originX = leftPad;
    final originY = topPad + chartH;

    double mapX(double x) {
      final t = ((x - minDomain) / (maxDomain - minDomain)).clamp(0.0, 1.0);
      return originX + t * chartW;
    }

    double mapY(double mu) {
      return originY - mu.clamp(0.0, 1.0) * chartH;
    }

    _drawAxesAndGrid(
      canvas: canvas,
      originX: originX,
      originY: originY,
      topPad: topPad,
      chartW: chartW,
      chartH: chartH,
      axisColor: axisColor,
      gridColor: gridColor,
      labelColor: labelColor,
      xLabel: 'x',
      yLabel: 'μ(x)',
    );

    // Plot the three curves with soft translucent fills
    _drawCurvePoints(
      canvas: canvas,
      points: _verticesFor(sets.low, minDomain, maxDomain),
      mapX: mapX,
      mapY: mapY,
      originY: originY,
      color: lowColor,
    );
    _drawCurvePoints(
      canvas: canvas,
      points: _verticesFor(sets.medium, minDomain, maxDomain),
      mapX: mapX,
      mapY: mapY,
      originY: originY,
      color: medColor,
    );
    _drawCurvePoints(
      canvas: canvas,
      points: _verticesFor(sets.high, minDomain, maxDomain),
      mapX: mapX,
      mapY: mapY,
      originY: originY,
      color: highColor,
    );

    // Draw X ticks from exact config breakpoints (avoid label collisions)
    final ticks = <double>{
      minDomain,
      ..._breakpointsFor(sets.low),
      ..._breakpointsFor(sets.medium),
      ..._breakpointsFor(sets.high),
      maxDomain,
    }.toList()..sort();

    _drawXTicks(
      canvas: canvas,
      ticks: ticks,
      mapX: mapX,
      originY: originY,
      axisColor: axisColor,
      labelColor: labelColor,
    );

    // Draw crisp input marker & active intersection dots if provided
    if (inputValue != null) {
      final px = mapX(inputValue!);
      final markerPaint = Paint()
        ..color = markerColor
        ..strokeWidth = 1.6;
      _drawDashedLine(
        canvas,
        Offset(px, topPad),
        Offset(px, originY),
        markerPaint,
      );

      final m = membership;
      if (m != null) {
        final entries = <(double, Color)>[
          (m.low, lowColor),
          (m.medium, medColor),
          (m.high, highColor),
        ];
        for (final (mu, col) in entries) {
          if (mu <= 0.0) continue;
          final py = mapY(mu);
          final hPaint = Paint()
            ..color = col.withValues(alpha: 0.75)
            ..strokeWidth = 1.2;
          _drawDashedLine(canvas, Offset(originX, py), Offset(px, py), hPaint);
          _drawIntersectionDot(canvas, Offset(px, py), col, dotStrokeColor);
        }
      }
    }
  }

  List<Offset> _verticesFor(MembershipFunction mf, double minX, double maxX) {
    return switch (mf) {
      LeftShoulderMF(:final flatEnd, :final zeroStart) => [
        Offset(minX, 1),
        Offset(flatEnd, 1),
        Offset(zeroStart, 0),
        Offset(maxX, 0),
      ],
      RightShoulderMF(:final zeroEnd, :final flatStart) => [
        Offset(minX, 0),
        Offset(zeroEnd, 0),
        Offset(flatStart, 1),
        Offset(maxX, 1),
      ],
      TriangularMF(:final left, :final peak, :final right) => [
        Offset(minX, 0),
        Offset(left, 0),
        Offset(peak, 1),
        Offset(right, 0),
        Offset(maxX, 0),
      ],
      TrapezoidalMF(
        :final left,
        :final flatStart,
        :final flatEnd,
        :final right,
      ) =>
        [
          Offset(minX, 0),
          Offset(left, 0),
          Offset(flatStart, 1),
          Offset(flatEnd, 1),
          Offset(right, 0),
          Offset(maxX, 0),
        ],
    };
  }

  List<double> _breakpointsFor(MembershipFunction mf) {
    return switch (mf) {
      LeftShoulderMF(:final flatEnd, :final zeroStart) => [flatEnd, zeroStart],
      RightShoulderMF(:final zeroEnd, :final flatStart) => [zeroEnd, flatStart],
      TriangularMF(:final left, :final peak, :final right) => [
        left,
        peak,
        right,
      ],
      TrapezoidalMF(
        :final left,
        :final flatStart,
        :final flatEnd,
        :final right,
      ) =>
        [left, flatStart, flatEnd, right],
    };
  }

  @override
  bool shouldRepaint(covariant _VariableMembershipPainter oldDelegate) {
    return oldDelegate.inputValue != inputValue ||
        oldDelegate.membership != membership ||
        oldDelegate.lowColor != lowColor ||
        oldDelegate.markerColor != markerColor;
  }
}

class _ConsequentPainter extends CustomPainter {
  _ConsequentPainter({
    required this.lowConsequent,
    required this.highConsequent,
    required this.activeRules,
    required this.finalScore,
    required this.lowColor,
    required this.highColor,
    required this.axisColor,
    required this.gridColor,
    required this.markerColor,
    required this.labelColor,
    required this.dotStrokeColor,
  });

  final MonotonicConsequentMF lowConsequent;
  final MonotonicConsequentMF highConsequent;
  final List<RuleEvaluation> activeRules;
  final double? finalScore;
  final Color lowColor;
  final Color highColor;
  final Color axisColor;
  final Color gridColor;
  final Color markerColor;
  final Color labelColor;
  final Color dotStrokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 32.0;
    const rightPad = 12.0;
    const topPad = 12.0;
    const bottomPad = 24.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);
    final originX = leftPad;
    final originY = topPad + chartH;

    double mapX(double z) => originX + (z.clamp(0.0, 100.0) / 100.0) * chartW;
    double mapY(double mu) => originY - mu.clamp(0.0, 1.0) * chartH;

    _drawAxesAndGrid(
      canvas: canvas,
      originX: originX,
      originY: originY,
      topPad: topPad,
      chartW: chartW,
      chartH: chartH,
      axisColor: axisColor,
      gridColor: gridColor,
      labelColor: labelColor,
      xLabel: 'z',
      yLabel: 'μ(z)',
    );

    _drawCurvePoints(
      canvas: canvas,
      points: [
        Offset(lowConsequent.minDomain, 1),
        Offset(lowConsequent.maxDomain, 0),
        const Offset(100, 0),
      ],
      mapX: mapX,
      mapY: mapY,
      originY: originY,
      color: lowColor,
    );

    _drawCurvePoints(
      canvas: canvas,
      points: [
        const Offset(0, 0),
        Offset(highConsequent.minDomain, 0),
        Offset(highConsequent.maxDomain, 1),
      ],
      mapX: mapX,
      mapY: mapY,
      originY: originY,
      color: highColor,
    );

    _drawXTicks(
      canvas: canvas,
      ticks: const [0, 35, 50, 65, 100],
      mapX: mapX,
      originY: originY,
      axisColor: axisColor,
      labelColor: labelColor,
    );

    for (final eval in activeRules) {
      final px = mapX(eval.crispZ);
      final py = mapY(eval.alphaPredicate);
      final col = eval.rule.consequent == OutputConsequent.highPriority
          ? highColor
          : lowColor;
      final dashPaint = Paint()
        ..color = col.withValues(alpha: 0.72)
        ..strokeWidth = 1.2;
      _drawDashedLine(canvas, Offset(originX, py), Offset(px, py), dashPaint);
      _drawDashedLine(canvas, Offset(px, py), Offset(px, originY), dashPaint);
      _drawIntersectionDot(canvas, Offset(px, py), col, dotStrokeColor);
    }

    if (finalScore != null) {
      final px = mapX(finalScore!);
      final zPaint = Paint()
        ..color = markerColor
        ..strokeWidth = 1.8;
      _drawDashedLine(canvas, Offset(px, topPad), Offset(px, originY), zPaint);
      _drawIntersectionDot(
        canvas,
        Offset(px, originY),
        markerColor,
        dotStrokeColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ConsequentPainter oldDelegate) {
    return oldDelegate.activeRules != activeRules ||
        oldDelegate.finalScore != finalScore ||
        oldDelegate.lowColor != lowColor;
  }
}

void _drawAxesAndGrid({
  required Canvas canvas,
  required double originX,
  required double originY,
  required double topPad,
  required double chartW,
  required double chartH,
  required Color axisColor,
  required Color gridColor,
  required Color labelColor,
  required String xLabel,
  required String yLabel,
}) {
  final gridPaint = Paint()
    ..color = gridColor
    ..strokeWidth = 1.0;

  // Horizontal dashed gridlines at μ = 0.5 and μ = 1.0
  for (final mu in [0.5, 1.0]) {
    final y = originY - mu * chartH;
    _drawDashedLine(
      canvas,
      Offset(originX, y),
      Offset(originX + chartW, y),
      gridPaint,
    );
  }

  // Y ticks (0, 0.5, 1)
  for (final (mu, txt) in [(0.0, '0'), (0.5, '0.5'), (1.0, '1')]) {
    final y = originY - mu * chartH;
    _paintText(
      canvas,
      txt,
      Offset(originX - 6, y),
      labelColor,
      alignRight: true,
      centerY: true,
    );
  }

  // Main Cartesian axes
  final axisPaint = Paint()
    ..color = axisColor
    ..strokeWidth = 1.2;
  canvas.drawLine(
    Offset(originX, topPad - 4),
    Offset(originX, originY),
    axisPaint,
  );
  canvas.drawLine(
    Offset(originX, originY),
    Offset(originX + chartW + 4, originY),
    axisPaint,
  );

  // Small axis symbol labels
  _paintText(canvas, yLabel, Offset(originX + 4, topPad - 10), labelColor);
  _paintText(
    canvas,
    xLabel,
    Offset(originX + chartW - 2, originY - 13),
    labelColor,
  );
}

void _drawCurvePoints({
  required Canvas canvas,
  required List<Offset> points,
  required double Function(double) mapX,
  required double Function(double) mapY,
  required double originY,
  required Color color,
}) {
  if (points.isEmpty) return;

  final linePath = Path()..moveTo(mapX(points.first.dx), mapY(points.first.dy));
  final fillPath = Path()..moveTo(mapX(points.first.dx), originY);
  fillPath.lineTo(mapX(points.first.dx), mapY(points.first.dy));

  for (var i = 1; i < points.length; i++) {
    final px = mapX(points[i].dx);
    final py = mapY(points[i].dy);
    linePath.lineTo(px, py);
    fillPath.lineTo(px, py);
  }

  fillPath.lineTo(mapX(points.last.dx), originY);
  fillPath.close();

  canvas.drawPath(
    fillPath,
    Paint()
      ..color = color.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill,
  );
  canvas.drawPath(
    linePath,
    Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round,
  );
}

void _drawXTicks({
  required Canvas canvas,
  required List<double> ticks,
  required double Function(double) mapX,
  required double originY,
  required Color axisColor,
  required Color labelColor,
}) {
  final tickPaint = Paint()
    ..color = axisColor.withValues(alpha: 0.6)
    ..strokeWidth = 1.0;

  double? lastDrawnX;
  for (var i = 0; i < ticks.length; i++) {
    final val = ticks[i];
    final px = mapX(val);
    final isEndpoint = i == 0 || i == ticks.length - 1;

    canvas.drawLine(Offset(px, originY), Offset(px, originY + 3), tickPaint);

    if (!isEndpoint && lastDrawnX != null && (px - lastDrawnX).abs() < 26) {
      continue;
    }
    // Also avoid colliding with the final endpoint label
    if (!isEndpoint && (mapX(ticks.last) - px).abs() < 24) {
      continue;
    }

    _paintText(
      canvas,
      _formatTick(val),
      Offset(px, originY + 5),
      labelColor,
      centerX: true,
    );
    lastDrawnX = px;
  }
}

void _drawIntersectionDot(
  Canvas canvas,
  Offset center,
  Color fill,
  Color stroke,
) {
  canvas.drawCircle(center, 4.5, Paint()..color = stroke);
  canvas.drawCircle(center, 3.2, Paint()..color = fill);
}

void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
  const dashLength = 4.0;
  const gapLength = 3.0;
  final dx = p2.dx - p1.dx;
  final dy = p2.dy - p1.dy;
  final dist = math.sqrt(dx * dx + dy * dy);
  if (dist <= 0) return;

  final ux = dx / dist;
  final uy = dy / dist;
  var progress = 0.0;

  while (progress < dist) {
    final next = math.min(progress + dashLength, dist);
    canvas.drawLine(
      Offset(p1.dx + ux * progress, p1.dy + uy * progress),
      Offset(p1.dx + ux * next, p1.dy + uy * next),
      paint,
    );
    progress += dashLength + gapLength;
  }
}

void _paintText(
  Canvas canvas,
  String text,
  Offset pos,
  Color color, {
  bool alignRight = false,
  bool centerX = false,
  bool centerY = false,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: 9.5,
        color: color,
        fontWeight: FontWeight.w500,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  var dx = pos.dx;
  var dy = pos.dy;
  if (alignRight) dx -= tp.width;
  if (centerX) dx -= tp.width / 2;
  if (centerY) dy -= tp.height / 2;

  tp.paint(canvas, Offset(dx, dy));
}

String _formatTick(double value) {
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  final oneDec = (value * 10).roundToDouble() / 10;
  if ((value - oneDec).abs() < 1e-6) return value.toStringAsFixed(1);
  return value.toStringAsFixed(2);
}
