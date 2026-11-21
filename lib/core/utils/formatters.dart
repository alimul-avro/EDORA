import 'package:flutter/widgets.dart';

/// Locale-aware number, currency, date and telephone formatting.
///
/// All formatting is instance based so tests can pin a locale without touching
/// global state. Bangla numerals, lakh/crore grouping and currency symbol are
/// configuration, not hard-coded Bangladesh assumptions.
@immutable
class Formatters {
  const Formatters({
    this.languageCode = 'en',
    this.currencySymbol = '৳',
    this.currencyCode = 'BDT',
    this.datePattern = 'dd MMM yyyy',
    this.useBanglaNumerals = false,
    this.lakhCroreGrouping = true,
  });

  final String languageCode;
  final String currencySymbol;
  final String currencyCode;
  final String datePattern;
  final bool useBanglaNumerals;
  final bool lakhCroreGrouping;

  static const _banglaDigits = <String>['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
  static const _monthShortEn = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _monthShortBn = <String>[
    'জানু', 'ফেব', 'মার্চ', 'এপ্রি', 'মে', 'জুন', 'জুলা', 'আগ', 'সেপ্ট', 'অক্টো', 'নভে', 'ডিসে',
  ];
  static const _weekdayShortEn = <String>['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
  static const _weekdayShortBn = <String>['শনি', 'রবি', 'সোম', 'মঙ্গল', 'বুধ', 'বৃহ', 'শুক্র'];

  bool get isBangla => languageCode == 'bn';

  /// Converts ASCII digits to Bangla digits.
  static String toBanglaDigits(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x30 && rune <= 0x39) {
        buffer.write(_banglaDigits[rune - 0x30]);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Converts Bangla digits back to ASCII (used by imports and search).
  static String toAsciiDigits(String input) {
    var out = input;
    for (var i = 0; i < _banglaDigits.length; i++) {
      out = out.replaceAll(_banglaDigits[i], '$i');
    }
    return out;
  }

  /// Groups an integer string in the Indian numbering system (1,20,500).
  static String groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final last3 = digits.substring(digits.length - 3);
    final rest = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    var i = rest.length;
    while (i > 0) {
      final start = i - 2 < 0 ? 0 : i - 2;
      parts.insert(0, rest.substring(start, i));
      i = start;
    }
    return '${parts.join(',')},$last3';
  }

  static String groupWestern(String digits) =>
      digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

  /// Formats a number with optional decimals and grouping.
  String number(num value, {int decimals = 0, bool? group}) {
    final negative = value < 0;
    final abs = value.abs();
    final fixed = abs.toStringAsFixed(decimals);
    final dot = fixed.indexOf('.');
    var intPart = dot == -1 ? fixed : fixed.substring(0, dot);
    final fracPart = dot == -1 ? '' : fixed.substring(dot);
    final shouldGroup = group ?? true;
    if (shouldGroup) {
      intPart = (lakhCroreGrouping && intPart.length > 3)
          ? groupIndian(intPart)
          : groupWestern(intPart);
    }
    final text = '$intPart$fracPart';
    final signed = negative ? '-$text' : text;
    return useBanglaNumerals ? toBanglaDigits(signed) : signed;
  }

  /// Money with the configured symbol, e.g. `৳ 1,20,500.00`.
  String money(num value, {int decimals = 2, bool withSymbol = true, bool compact = false}) {
    if (compact && value.abs() >= 10000000) {
      return '${withSymbol ? '$currencySymbol ' : ''}${number(value / 10000000, decimals: 2)} Cr';
    }
    if (compact && value.abs() >= 100000) {
      return '${withSymbol ? '$currencySymbol ' : ''}${number(value / 100000, decimals: 2)} L';
    }
    final body = number(value, decimals: decimals);
    return withSymbol ? '$currencySymbol $body' : body;
  }

  /// Ratio (0..1) as a percentage label.
  String percent(num ratio, {int decimals = 1}) =>
      '${number(ratio * 100, decimals: decimals)}%';

  String get monthNames => isBangla ? _monthShortBn.join(',') : _monthShortEn.join(',');

  String date(DateTime? value) {
    if (value == null) return '—';
    final months = isBangla ? _monthShortBn : _monthShortEn;
    // Longest tokens first so `yyyy` is not eaten by `yy` and `MMM` by `MM`.
    final text = datePattern
        .replaceAll('yyyy', '${value.year}')
        .replaceAll('yy', '${value.year % 100}'.padLeft(2, '0'))
        .replaceAll('MMM', months[value.month - 1])
        .replaceAll('MM', value.month.toString().padLeft(2, '0'))
        .replaceAll('dd', value.day.toString().padLeft(2, '0'))
        .replaceAll('d', '${value.day}');
    return useBanglaNumerals ? toBanglaDigits(text) : text;
  }

  String dateTime(DateTime? value) {
    if (value == null) return '—';
    final hh = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final suffix = value.hour < 12 ? 'AM' : 'PM';
    final time = '${hh.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')} $suffix';
    return '${date(value)} · $time';
  }

  /// Short weekday label, index 0 = Saturday (Bangladeshi working week).
  String weekdayShort(int dayIndex) {
    final labels = isBangla ? _weekdayShortBn : _weekdayShortEn;
    return labels[dayIndex % 7];
  }

  /// Normalises user input: localises digits out, trims and collapses spaces.
  static String normaliseInput(String raw) => toAsciiDigits(raw).trim().replaceAll(RegExp(r'\s+'), ' ');

  /// ISO date (yyyy-MM-dd) used by the database.
  static String isoDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  static String isoDateTime(DateTime value) =>
      '${isoDate(value)}T${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:${value.second.toString().padLeft(2, '0')}';

  static DateTime? tryParseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final normalised = toAsciiDigits(raw.trim());
    final parsed = DateTime.tryParse(normalised);
    if (parsed != null) return DateTime(parsed.year, parsed.month, parsed.day);
    // dd/MM/yyyy fallback for imports.
    final parts = normalised.split(RegExp(r'[/\-.]'));
    if (parts.length == 3) {
      final a = int.tryParse(parts[0]);
      final b = int.tryParse(parts[1]);
      final c = int.tryParse(parts[2]);
      if (a != null && b != null && c != null) {
        if (c > 31) return DateTime(c, b, a);
        return DateTime(a, b, c);
      }
    }
    return null;
  }

  static DateTime? tryParseDateTime(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(toAsciiDigits(raw.trim()));
  }

  /// Formats bytes as KB/MB for the backup screens.
  String bytes(int value) {
    if (value < 1024) return '${number(value)} B';
    if (value < 1024 * 1024) return '${number(value / 1024, decimals: 1)} KB';
    return '${number(value / (1024 * 1024), decimals: 2)} MB';
  }

  /// `YYYY-MM` period label used by payroll and monthly fee invoices.
  String monthPeriod(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}';

  Formatters copyWith({
    String? languageCode,
    String? currencySymbol,
    String? currencyCode,
    String? datePattern,
    bool? useBanglaNumerals,
    bool? lakhCroreGrouping,
  }) {
    return Formatters(
      languageCode: languageCode ?? this.languageCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      currencyCode: currencyCode ?? this.currencyCode,
      datePattern: datePattern ?? this.datePattern,
      useBanglaNumerals: useBanglaNumerals ?? this.useBanglaNumerals,
      lakhCroreGrouping: lakhCroreGrouping ?? this.lakhCroreGrouping,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Formatters &&
      other.languageCode == languageCode &&
      other.currencySymbol == currencySymbol &&
      other.currencyCode == currencyCode &&
      other.datePattern == datePattern &&
      other.useBanglaNumerals == useBanglaNumerals &&
      other.lakhCroreGrouping == lakhCroreGrouping;

  @override
  int get hashCode => Object.hash(
        languageCode,
        currencySymbol,
        currencyCode,
        datePattern,
        useBanglaNumerals,
        lakhCroreGrouping,
      );
}

/// Exposes [Formatters] to the widget tree without threading it through every
/// constructor. Installed once by `EdoraApp`.
class FormattersScope extends InheritedWidget {
  const FormattersScope({required this.formatters, required super.child, super.key});

  final Formatters formatters;

  static Formatters of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FormattersScope>();
    assert(scope != null, 'FormattersScope is missing above this widget');
    return scope?.formatters ?? const Formatters();
  }

  @override
  bool updateShouldNotify(FormattersScope oldWidget) => oldWidget.formatters != formatters;
}

extension FormattersX on BuildContext {
  Formatters get fmt => FormattersScope.of(this);
}
