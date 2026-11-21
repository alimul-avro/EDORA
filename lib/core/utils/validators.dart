import 'package:flutter/services.dart';

import '../utils/app_exceptions.dart';
import 'formatters.dart';

/// Field validators. Each returns a localization key (or null when valid) so
/// messages stay bilingual.
abstract final class Validators {
  static String? required(String? value) {
    if (value == null || value.trim().isEmpty) return ValidationMsgs.required;
    return null;
  }

  static String? minLength(String? value, int min) {
    if (value == null || value.trim().isEmpty) return ValidationMsgs.required;
    if (value.trim().length < min) return ValidationMsgs.range;
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return ValidationMsgs.required;
    final digits = Formatters.toAsciiDigits(value).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7 || digits.length > 15) return ValidationMsgs.invalidPhone;
    return null;
  }

  static String? optionalPhone(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return phone(value);
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final ok = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]{2,}$').hasMatch(value.trim());
    return ok ? null : ValidationMsgs.invalidEmail;
  }

  static String? amount(
    String? value, {
    bool allowZero = false,
    double max = 9999999999,
  }) {
    if (value == null || value.trim().isEmpty) return ValidationMsgs.required;
    final parsed = parseAmount(value);
    if (parsed == null) return ValidationMsgs.invalidNumber;
    if (parsed < 0) return ValidationMsgs.negative;
    if (!allowZero && parsed == 0) return ValidationMsgs.range;
    if (parsed > max) return ValidationMsgs.amountTooLarge;
    return null;
  }

  static String? optionalAmount(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = parseAmount(value);
    if (parsed == null) return ValidationMsgs.invalidNumber;
    if (parsed < 0) return ValidationMsgs.negative;
    return null;
  }

  static String? integer(String? value, {int? min, int? max}) {
    if (value == null || value.trim().isEmpty) return ValidationMsgs.required;
    final parsed = int.tryParse(Formatters.toAsciiDigits(value.trim()));
    if (parsed == null) return ValidationMsgs.invalidNumber;
    if (min != null && parsed < min) return ValidationMsgs.range;
    if (max != null && parsed > max) return ValidationMsgs.range;
    return null;
  }

  static String? decimal(String? value, {double? min, double? max}) {
    if (value == null || value.trim().isEmpty) return ValidationMsgs.required;
    final parsed = parseAmount(value);
    if (parsed == null) return ValidationMsgs.invalidNumber;
    if (min != null && parsed < min) return ValidationMsgs.range;
    if (max != null && parsed > max) return ValidationMsgs.range;
    return null;
  }

  static String? dateOrder(DateTime? start, DateTime? end) {
    if (start == null || end == null) return null;
    if (end.isBefore(start)) return ValidationMsgs.dateOrder;
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return ValidationMsgs.required;
    if (value.length < 8) return ValidationMsgs.passwordTooShort;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(value);
    final hasDigit = RegExp(r'\d').hasMatch(value);
    if (!hasLetter || !hasDigit) return ValidationMsgs.passwordTooShort;
    return null;
  }

  static String? passwordConfirmation(String? value, String original) {
    if (value == null || value.isEmpty) return ValidationMsgs.required;
    if (value != original) return ValidationMsgs.passwordMismatch;
    return null;
  }

  /// Parses user-entered money, accepting Bangla digits, commas and a leading
  /// currency symbol.
  static double? parseAmount(String? raw) {
    if (raw == null) return null;
    var cleaned = Formatters.toAsciiDigits(raw.trim());
    cleaned = cleaned.replaceAll(RegExp(r'[৳$€£¥,]'), '').replaceAll(' ', '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  static int? parseInt(String? raw) {
    if (raw == null) return null;
    final cleaned = Formatters.toAsciiDigits(raw.trim()).replaceAll(',', '');
    return int.tryParse(cleaned);
  }
}

/// Keeps money input to digits, a decimal point and Bangla digits.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter({this.decimals = 2});

  final int decimals;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = Formatters.toAsciiDigits(newValue.text);
    if (text.isEmpty) return newValue;
    final pattern = RegExp('^\\d{0,12}(\\.\\d{0,$decimals})?\$');
    if (!pattern.hasMatch(text)) return oldValue;
    return newValue;
  }
}

/// Uppercases codes such as class codes and employee IDs.
class UpperCaseTextFormatter extends TextInputFormatter {
  const UpperCaseTextFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
