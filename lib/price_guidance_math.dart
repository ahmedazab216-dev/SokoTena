/// Robust statistics for indicative asking-price samples.
class PriceGuidanceStats {
  const PriceGuidanceStats({
    required this.median,
    required this.low,
    required this.high,
    required this.sampleCount,
  });

  final int median;
  final int low;
  final int high;
  final int sampleCount;

  static double _percentile(List<int> sorted, double p) {
    final position = (sorted.length - 1) * p;
    final lower = position.floor();
    final upper = position.ceil();
    if (lower == upper) return sorted[lower].toDouble();
    final fraction = position - lower;
    return sorted[lower] + (sorted[upper] - sorted[lower]) * fraction;
  }

  /// Requires at least five raw observations, trims Tukey IQR outliers,
  /// and refuses to return guidance if fewer than four credible samples remain.
  static PriceGuidanceStats? fromPrices(List<int> values) {
    final sorted = values.where((v) => v > 0 && v <= 1000000000).toList()..sort();
    if (sorted.length < 5) return null;

    final q1 = _percentile(sorted, .25);
    final q3 = _percentile(sorted, .75);
    final iqr = q3 - q1;
    final lowerFence = q1 - 1.5 * iqr;
    final upperFence = q3 + 1.5 * iqr;
    final filtered = sorted.where((v) => v >= lowerFence && v <= upperFence).toList();
    if (filtered.length < 4) return null;

    final middle = filtered.length ~/ 2;
    final median = filtered.length.isOdd
        ? filtered[middle]
        : ((filtered[middle - 1] + filtered[middle]) / 2).round();
    return PriceGuidanceStats(
      median: median,
      low: filtered.first,
      high: filtered.last,
      sampleCount: filtered.length,
    );
  }
}
