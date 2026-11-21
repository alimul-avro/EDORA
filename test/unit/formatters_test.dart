import 'package:edora/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('numerals', () {
    test('converts ASCII digits to Bangla and back', () {
      expect(Formatters.toBanglaDigits('2026'), '২০২৬');
      expect(Formatters.toAsciiDigits('২০২৬'), '2026');
      expect(Formatters.toAsciiDigits(Formatters.toBanglaDigits('0123456789')), '0123456789');
    });
  });

  group('grouping', () {
    test('groups in the Indian lakh/crore system', () {
      expect(Formatters.groupIndian('120500'), '1,20,500');
      expect(Formatters.groupIndian('10000000'), '1,00,00,000');
      expect(Formatters.groupIndian('999'), '999');
    });

    test('switches to western grouping when lakh/crore is disabled', () {
      const western = Formatters(lakhCroreGrouping: false);
      expect(western.number(120500), '120,500');
      const indian = Formatters();
      expect(indian.number(120500), '1,20,500');
    });

    test('keeps decimals and applies Bangla numerals on request', () {
      const fmt = Formatters(useBanglaNumerals: true);
      expect(fmt.number(1234.5, decimals: 2), '১,২৩৪.৫০');
      expect(fmt.number(-42), '-৪২');
    });
  });

  group('money', () {
    test('uses the configured symbol and paisa precision', () {
      const fmt = Formatters();
      expect(fmt.money(1250.5), '৳ 1,250.50');
      expect(fmt.money(1250.5, withSymbol: false), '1,250.50');
      expect(fmt.money(1250.5, decimals: 0), '৳ 1,251');
    });

    test('honours a non-BDT currency', () {
      const usd = Formatters(currencyCode: 'USD', currencySymbol: r'$', lakhCroreGrouping: false);
      expect(usd.money(1234.5), r'$ 1,234.50');
    });
  });

  test('percent formats a ratio as a percentage', () {
    const fmt = Formatters();
    expect(fmt.percent(0.925), '92.5%');
    expect(fmt.percent(1), '100.0%');
  });

  group('dates', () {
    test('renders the configured pattern in both languages', () {
      final date = DateTime(2026, 3, 9);
      expect(const Formatters().date(date), '09 Mar 2026');
      expect(const Formatters(languageCode: 'bn').date(date), '09 মার্চ 2026');
      expect(const Formatters(languageCode: 'bn', useBanglaNumerals: true).date(date), '০৯ মার্চ ২০২৬');
      expect(const Formatters(datePattern: 'yyyy-MM-dd').date(date), '2026-03-09');
    });

    test('parses ISO and day-first input, including Bangla digits', () {
      expect(Formatters.tryParseDate('2026-01-05'), DateTime(2026, 1, 5));
      expect(Formatters.tryParseDate('05/01/2026'), DateTime(2026, 1, 5));
      expect(Formatters.tryParseDate('০৫/০১/২০২৬'), DateTime(2026, 1, 5));
      expect(Formatters.tryParseDate('not a date'), isNull);
    });

    test('formats weekday labels starting from Saturday', () {
      expect(const Formatters().weekdayShort(0), 'Sat');
      expect(const Formatters().weekdayShort(6), 'Fri');
      expect(const Formatters(languageCode: 'bn').weekdayShort(0), 'শনি');
    });
  });

  test('bytes helper is human readable', () {
    const fmt = Formatters();
    expect(fmt.bytes(512), '512 B');
    expect(fmt.bytes(2048), '2.0 KB');
    expect(fmt.bytes(5 * 1024 * 1024), '5.00 MB');
  });
}
