/// Formats 50.0 as "50" and 52.5 as "52.5".
String fmt(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
