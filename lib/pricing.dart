/// Pricing helpers: one hour of play time costs [kHourlyRateEgp] Egyptian
/// pounds, and the app shows the resulting totals in several places.

/// Price of one hour of play time in Egyptian pounds.
const double kHourlyRateEgp = 20;

/// Cost of [seconds] of play time.
double egpForSeconds(num seconds) => seconds * kHourlyRateEgp / 3600;

/// Cost of [minutes] of play time.
double egpForMinutes(num minutes) => minutes * kHourlyRateEgp / 60;

/// Formats an amount in Egyptian pounds, e.g. «20 جنيه» or «12.50 جنيه».
String formatEgp(num amount) {
  final double value = amount.isFinite && amount > 0 ? amount.toDouble() : 0.0;
  final double rounded = (value * 100).roundToDouble() / 100;
  final bool whole = rounded == rounded.roundToDouble();
  final String number =
      whole ? rounded.round().toString() : rounded.toStringAsFixed(2);
  return '$number جنيه';
}
