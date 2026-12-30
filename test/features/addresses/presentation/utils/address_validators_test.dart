import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/addresses/presentation/utils/address_validators.dart';

void main() {
  group('AddressValidators.required', () {
    test('uses the field name in the message', () {
      expect(AddressValidators.required(null, 'city'), 'Enter your city');
      expect(AddressValidators.required('', 'name'), 'Enter your name');
      expect(AddressValidators.required('   ', 'address'), 'Enter your address');
    });

    test('accepts a filled value', () {
      expect(AddressValidators.required('Kozhikode', 'city'), isNull);
    });
  });

  group('AddressValidators.phone', () {
    test('accepts 10 digits', () {
      expect(AddressValidators.phone('9876543210'), isNull);
    });

    test('ignores spaces and dashes between digits', () {
      expect(AddressValidators.phone('98765 43210'), isNull);
      expect(AddressValidators.phone('98765-43210'), isNull);
    });

    test('rejects a number with the +91 country code (12 digits)', () {
      expect(
        AddressValidators.phone('+91 98765 43210'),
        'Enter a 10-digit phone number',
      );
    });

    test('rejects too short, empty and null', () {
      expect(AddressValidators.phone('12345'), 'Enter a 10-digit phone number');
      expect(AddressValidators.phone(''), 'Enter a 10-digit phone number');
      expect(AddressValidators.phone(null), 'Enter a 10-digit phone number');
    });
  });

  group('AddressValidators.pin', () {
    test('accepts 6 digits, with or without spaces around', () {
      expect(AddressValidators.pin('673001'), isNull);
      expect(AddressValidators.pin(' 673001 '), isNull);
    });

    const badPins = ['67300', '6730011', '67a001', '673 001', ''];

    for (final pin in badPins) {
      test('rejects "$pin"', () {
        expect(AddressValidators.pin(pin), 'Enter a 6-digit PIN');
      });
    }

    test('rejects null', () {
      expect(AddressValidators.pin(null), 'Enter a 6-digit PIN');
    });
  });
}
