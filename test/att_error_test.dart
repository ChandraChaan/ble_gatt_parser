import 'package:ble_gatt_parser/ble_gatt_parser.dart';
import 'package:test/test.dart';

void main() {
  group('AttError', () {
    test('knows which errors mean "pair first"', () {
      expect(AttError.needsPairing(0x05), isTrue);
      expect(AttError.needsPairing(0x0F), isTrue);
      expect(
          AttError.needsPairing(AttError.insufficientAuthorization), isFalse);
      expect(
          AttError.needsPairing(AttError.encryptionKeySizeTooShort), isFalse);
      expect(AttError.needsPairing(0x81), isFalse);
      expect(AttError.needsPairing(0), isFalse);
    });

    test('knows the range a service defines for itself', () {
      expect(AttError.isApplicationError(0x7F), isFalse);
      expect(AttError.isApplicationError(0x80), isTrue);
      expect(AttError.isApplicationError(0x9F), isTrue);
      expect(AttError.isApplicationError(0xA0), isFalse);
      expect(AttError.isApplicationError(0xFD), isFalse);
    });

    test('says what to do when a meter wants pairing', () {
      expect(
        AttError.describe(AttError.insufficientAuthentication),
        'Insufficient Authentication (0x05): the device wants a paired '
        'link. Pair (bond) with it, then try again.',
      );
      expect(
        AttError.describe(AttError.insufficientEncryption),
        allOf(startsWith('Insufficient Encryption (0x0F)'), contains('Pair')),
      );
    });

    test('explains the Glucose Service errors', () {
      expect(
        AttError.describe(0x80, service: '1808'),
        allOf(
          startsWith('Procedure Already in Progress (0x80)'),
          contains('Abort Operation'),
        ),
      );
      expect(
        AttError.describe(
          AttError.glucoseCccdImproperlyConfigured,
          service: '00001808-0000-1000-8000-00805f9b34fb',
        ),
        allOf(contains('(0x81)'), contains('turn on notifications')),
      );
    });

    test('explains the Current Time Service error', () {
      expect(
        AttError.describe(AttError.dataFieldIgnored, service: 0x1805),
        startsWith('Data Field Ignored (0x80)'),
      );
    });

    test('does not guess at the errors of other services', () {
      const expected = 'Application error 0x80: the service this '
          'characteristic belongs to defines its meaning.';
      expect(AttError.describe(0x80), expected);
      expect(AttError.describe(0x80, service: '180d'), expected);
      expect(AttError.describe(0x80, service: 'not a uuid'), expected);
      expect(
        AttError.describe(0x82, service: '1808'),
        startsWith('Application error 0x82'),
      );
    });

    test('explains the codes shared by newer services', () {
      expect(
        AttError.describe(AttError.cccdImproperlyConfigured),
        allOf(contains('(0xFD)'), contains('turn on notifications')),
      );
      expect(
        AttError.describe(AttError.procedureAlreadyInProgress),
        startsWith('Procedure Already in Progress (0xFE)'),
      );
      expect(
        AttError.describe(AttError.writeRequestRejected),
        'Write Request Rejected (0xFC).',
      );
      expect(AttError.describe(AttError.outOfRange), 'Out of Range (0xFF).');
    });

    test('names the other standard codes', () {
      expect(AttError.describe(0x03), 'Write Not Permitted (0x03).');
      expect(
        AttError.describe(0x0D),
        'Invalid Attribute Value Length (0x0D).',
      );
      expect(
        AttError.describe(AttError.insufficientAuthorization),
        startsWith('Insufficient Authorization (0x08)'),
      );
      expect(
        AttError.describe(AttError.encryptionKeySizeTooShort),
        startsWith('Encryption Key Size Too Short (0x0C)'),
      );
    });

    test('says so when a code is unknown', () {
      expect(AttError.describe(0x00), 'Unknown ATT error 0x00.');
      expect(AttError.describe(0x77), 'Unknown ATT error 0x77.');
      expect(AttError.describe(0xA5), 'Unknown ATT error 0xA5.');
    });
  });
}
