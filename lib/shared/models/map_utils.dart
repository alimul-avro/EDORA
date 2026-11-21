import '../../core/utils/formatters.dart';

/// Lenient converters for SQLite rows. SQLite may return `int` or `double` for
/// the same REAL column depending on the value, so repositories map through
/// these instead of casting.
int asInt(Object? value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}

int? asIntOrNull(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

double asDouble(Object? value, [double fallback = 0]) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? fallback;
}

double? asDoubleOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

String asString(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  return '$value';
}

String? asStringOrNull(Object? value) {
  if (value == null) return null;
  final text = '$value';
  return text.isEmpty ? null : text;
}

bool asBool(Object? value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = '$value'.toLowerCase();
  if (text == 'true' || text == '1') return true;
  if (text == 'false' || text == '0') return false;
  return fallback;
}

DateTime? asDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return Formatters.tryParseDate('$value');
}

DateTime? asDateTime(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return Formatters.tryParseDateTime('$value') ?? Formatters.tryParseDate('$value');
}

/// Rounds money to 2 decimals at the boundary so stored totals never drift.
double roundMoney(num value) => (value * 100).roundToDouble() / 100;
