import 'package:country_picker/country_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:whatsapp_direct_pro/utils/app_utils.dart';

void main() {
  group('detectCountryFromInput', () {
    test('detects full and partial international numbers with +', () {
      expect(detectCountryFromInput('+91 98765 43210')?.countryCode, 'IN');
      expect(detectCountryFromInput('+91')?.countryCode, 'IN');
      expect(detectCountryFromInput('+971')?.countryCode, 'AE');
      expect(detectCountryFromInput('+44 7700 900077')?.countryCode, 'GB');
      expect(detectCountryFromInput('+44')?.countryCode, 'GB');
    });

    test('detects international numbers with 00 prefix', () {
      expect(detectCountryFromInput('0044 7700 900077')?.countryCode, 'GB');
      expect(detectCountryFromInput('0091 9876543210')?.countryCode, 'IN');
    });

    test('distinguishes US and Canada for +1 numbers', () {
      expect(detectCountryFromInput('+1 415 555 2671')?.countryCode, 'US');
      expect(detectCountryFromInput('+1 416 555 0199')?.countryCode, 'CA');
    });

    test('preserves current country on ambiguous shared prefix', () {
      final canada = Country.parse('CA');
      expect(
        detectCountryFromInput('+1', current: canada)?.countryCode,
        'CA',
      );
    });

    test('returns null for local numbers or empty input', () {
      expect(detectCountryFromInput('9876543210'), isNull);
      expect(detectCountryFromInput('+'), isNull);
      expect(detectCountryFromInput(''), isNull);
    });
  });

  group('parse', () {
    test('parses local and international numbers correctly', () {
      expect(parse('9876543210', 'IN'), '919876543210');
      expect(parse('+1 415 555 2671', 'IN'), '14155552671');
      expect(parse('0044 7911 123456', 'IN'), '447911123456');
    });
  });
}
