/// Membership functions for Fuzzy Tsukamoto fuzzification and monotonic consequents.
sealed class MembershipFunction {
  const MembershipFunction();

  double evaluate(double x);
  String describe();
}

/// Left-shoulder (linear decreasing) membership function.
/// Returns 1.0 for x <= flatEnd, 0.0 for x >= zeroStart.
class LeftShoulderMF extends MembershipFunction {
  const LeftShoulderMF({required this.flatEnd, required this.zeroStart})
    : assert(zeroStart > flatEnd, 'zeroStart must be greater than flatEnd');

  final double flatEnd;
  final double zeroStart;

  @override
  double evaluate(double x) {
    if (x <= flatEnd) return 1.0;
    if (x >= zeroStart) return 0.0;
    return (zeroStart - x) / (zeroStart - flatEnd);
  }

  @override
  String describe() =>
      'Bahu Kiri (1.0 pada <= ${_fmt(flatEnd)}, turun hingga 0.0 pada ${_fmt(zeroStart)})';
}

/// Right-shoulder (linear increasing) membership function.
/// Returns 0.0 for x <= zeroEnd, 1.0 for x >= flatStart.
class RightShoulderMF extends MembershipFunction {
  const RightShoulderMF({required this.zeroEnd, required this.flatStart})
    : assert(flatStart > zeroEnd, 'flatStart must be greater than zeroEnd');

  final double zeroEnd;
  final double flatStart;

  @override
  double evaluate(double x) {
    if (x <= zeroEnd) return 0.0;
    if (x >= flatStart) return 1.0;
    return (x - zeroEnd) / (flatStart - zeroEnd);
  }

  @override
  String describe() =>
      'Bahu Kanan (0.0 pada <= ${_fmt(zeroEnd)}, naik hingga 1.0 pada ${_fmt(flatStart)})';
}

/// Triangular membership function with peak 1.0 at [peak].
class TriangularMF extends MembershipFunction {
  const TriangularMF({
    required this.left,
    required this.peak,
    required this.right,
  }) : assert(left < peak && peak < right, 'Must satisfy left < peak < right');

  final double left;
  final double peak;
  final double right;

  @override
  double evaluate(double x) {
    if (x <= left || x >= right) return 0.0;
    if (x == peak) return 1.0;
    if (x < peak) {
      return (x - left) / (peak - left);
    }
    return (right - x) / (right - peak);
  }

  @override
  String describe() =>
      'Segitiga (${_fmt(left)}, ${_fmt(peak)}, ${_fmt(right)})';
}

/// Trapezoidal membership function with plateau 1.0 on [flatStart, flatEnd].
class TrapezoidalMF extends MembershipFunction {
  const TrapezoidalMF({
    required this.left,
    required this.flatStart,
    required this.flatEnd,
    required this.right,
  }) : assert(
         left < flatStart && flatStart <= flatEnd && flatEnd < right,
         'Must satisfy left < flatStart <= flatEnd < right',
       );

  final double left;
  final double flatStart;
  final double flatEnd;
  final double right;

  @override
  double evaluate(double x) {
    if (x <= left || x >= right) return 0.0;
    if (x >= flatStart && x <= flatEnd) return 1.0;
    if (x < flatStart) {
      return (x - left) / (flatStart - left);
    }
    return (right - x) / (right - flatEnd);
  }

  @override
  String describe() =>
      'Trapesium (${_fmt(left)}, ${_fmt(flatStart)}, ${_fmt(flatEnd)}, ${_fmt(right)})';
}

/// Monotonic membership function required for Fuzzy Tsukamoto consequents.
sealed class MonotonicConsequentMF {
  const MonotonicConsequentMF({
    required this.minDomain,
    required this.maxDomain,
  }) : assert(
         maxDomain > minDomain,
         'maxDomain must be greater than minDomain',
       );

  final double minDomain;
  final double maxDomain;

  /// Computes crisp consequent value z_i from firing strength alpha in [0, 1].
  double invert(double alpha);
  String describe();
}

/// Monotonically decreasing consequent: alpha = 1 -> minDomain, alpha = 0 -> maxDomain.
class MonotonicDecreasingMF extends MonotonicConsequentMF {
  const MonotonicDecreasingMF({
    required super.minDomain,
    required super.maxDomain,
  });

  @override
  double invert(double alpha) {
    final a = alpha.clamp(0.0, 1.0);
    return maxDomain - a * (maxDomain - minDomain);
  }

  @override
  String describe() =>
      'Monoton Turun (${_fmt(maxDomain)} saat α=0 hingga ${_fmt(minDomain)} saat α=1)';
}

/// Monotonically increasing consequent: alpha = 0 -> minDomain, alpha = 1 -> maxDomain.
class MonotonicIncreasingMF extends MonotonicConsequentMF {
  const MonotonicIncreasingMF({
    required super.minDomain,
    required super.maxDomain,
  });

  @override
  double invert(double alpha) {
    final a = alpha.clamp(0.0, 1.0);
    return minDomain + a * (maxDomain - minDomain);
  }

  @override
  String describe() =>
      'Monoton Naik (${_fmt(minDomain)} saat α=0 hingga ${_fmt(maxDomain)} saat α=1)';
}

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
