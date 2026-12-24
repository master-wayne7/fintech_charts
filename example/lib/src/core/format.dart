/// Formats a change as `+12.30 (0.45%)`.
String formatChange(double diff, double pct) =>
    '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(2)} (${pct.toStringAsFixed(2)}%)';

/// Formats a volume with Indian units (`K`, `L`, `Cr`).
String formatCompactVolume(double vol) {
  if (vol >= 1e7) return '${(vol / 1e7).toStringAsFixed(2)}Cr';
  if (vol >= 1e5) return '${(vol / 1e5).toStringAsFixed(2)}L';
  if (vol >= 1e3) return '${(vol / 1e3).toStringAsFixed(1)}K';
  return vol.toStringAsFixed(0);
}
