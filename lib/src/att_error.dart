import 'characteristics.dart';

/// The error codes a Bluetooth LE device answers with when it refuses a
/// read or a write (Attribute Protocol error codes), and what to do about
/// the ones that come up with health devices.
///
/// BLE plugins pass this number on in their exceptions, sometimes under a
/// name of their own, so go by the number.
///
/// ```dart
/// // `code` is the error code from your BLE plugin's exception.
/// if (AttError.needsPairing(code)) {
///   // Ask the person to pair the meter, then try again.
/// }
/// print(AttError.describe(code, service: '1808'));
/// ```
abstract final class AttError {
  /// The device wants a paired link before it lets this value be read or
  /// written.
  static const insufficientAuthentication = 0x05;

  /// The device has not allowed this value to be read or written.
  static const insufficientAuthorization = 0x08;

  /// The link is encrypted with a key that is too short for the device.
  static const encryptionKeySizeTooShort = 0x0C;

  /// The link is paired but not encrypted.
  static const insufficientEncryption = 0x0F;

  /// Glucose Service (0x1808): an earlier Record Access Control Point
  /// command is still running.
  static const glucoseProcedureAlreadyInProgress = 0x80;

  /// Glucose Service (0x1808): notifications or indications were not
  /// turned on before a Record Access Control Point command.
  static const glucoseCccdImproperlyConfigured = 0x81;

  /// Current Time Service (0x1805): the device did not use every field of
  /// the value that was written.
  static const dataFieldIgnored = 0x80;

  /// The device refused the write for a reason of its own.
  static const writeRequestRejected = 0xFC;

  /// Notifications or indications were not turned on first. Newer services
  /// use this code in place of one of their own.
  static const cccdImproperlyConfigured = 0xFD;

  /// An earlier command is still running. Newer services use this code in
  /// place of one of their own.
  static const procedureAlreadyInProgress = 0xFE;

  /// A value that was written is outside the range the device accepts.
  static const outOfRange = 0xFF;

  static const _glucoseService = 0x1808;
  static const _currentTimeService = 0x1805;

  static const _names = {
    0x01: 'Invalid Handle',
    0x02: 'Read Not Permitted',
    0x03: 'Write Not Permitted',
    0x04: 'Invalid PDU',
    0x05: 'Insufficient Authentication',
    0x06: 'Request Not Supported',
    0x07: 'Invalid Offset',
    0x08: 'Insufficient Authorization',
    0x09: 'Prepare Queue Full',
    0x0A: 'Attribute Not Found',
    0x0B: 'Attribute Not Long',
    0x0C: 'Encryption Key Size Too Short',
    0x0D: 'Invalid Attribute Value Length',
    0x0E: 'Unlikely Error',
    0x0F: 'Insufficient Encryption',
    0x10: 'Unsupported Group Type',
    0x11: 'Insufficient Resources',
    0x12: 'Database Out Of Sync',
    0x13: 'Value Not Allowed',
    0xFC: 'Write Request Rejected',
    0xFD: 'Client Characteristic Configuration Descriptor Improperly '
        'Configured',
    0xFE: 'Procedure Already in Progress',
    0xFF: 'Out of Range',
  };

  /// Whether [code] means the device wants a paired, encrypted link. Pair
  /// (bond) with the device, then try again.
  static bool needsPairing(int code) =>
      code == insufficientAuthentication || code == insufficientEncryption;

  /// Whether [code] is one a service defines for itself (0x80 to 0x9F). Its
  /// meaning depends on the service the characteristic belongs to.
  static bool isApplicationError(int code) => code >= 0x80 && code <= 0x9F;

  /// Says in plain words what [code] means and, where there is something
  /// to do, what to do.
  ///
  /// Pass the UUID of the [service] the characteristic belongs to, so that
  /// the codes a service defines for itself can be explained. This knows
  /// those of the Glucose Service (0x1808) and the Current Time Service
  /// (0x1805).
  static String describe(int code, {Object? service}) {
    final hex = '0x${code.toRadixString(16).toUpperCase().padLeft(2, '0')}';
    final serviceUuid =
        service == null ? null : GattCharacteristics.shortUuid(service);
    if (isApplicationError(code)) {
      return switch ((serviceUuid, code)) {
        (_glucoseService, 0x80) =>
          'Procedure Already in Progress ($hex): the meter is still '
              'answering an earlier Record Access Control Point command. '
              'Wait for its answer, or send Abort Operation.',
        (_glucoseService, 0x81) =>
          'Client Characteristic Configuration Descriptor Improperly '
              'Configured ($hex): turn on notifications for Glucose '
              'Measurement and Glucose Measurement Context, and indications '
              'for the Record Access Control Point, before writing a '
              'command.',
        (_currentTimeService, 0x80) =>
          'Data Field Ignored ($hex): the device did not use every field '
              'of the value. Read the value back to see what it kept.',
        _ => 'Application error $hex: the service this characteristic '
            'belongs to defines its meaning.',
      };
    }
    final name = _names[code];
    if (name == null) return 'Unknown ATT error $hex.';
    return switch (code) {
      insufficientAuthentication =>
        '$name ($hex): the device wants a paired link. Pair (bond) with '
            'it, then try again.',
      insufficientEncryption =>
        '$name ($hex): the link is not encrypted. Pair (bond) with the '
            'device, or start encryption if it is paired already, then try '
            'again.',
      insufficientAuthorization =>
        '$name ($hex): the device has not allowed this value to be read '
            'or written.',
      encryptionKeySizeTooShort =>
        '$name ($hex): the link is encrypted with a key that is too short '
            'for the device.',
      cccdImproperlyConfigured =>
        '$name ($hex): turn on notifications or indications for the '
            'characteristics the command needs before writing it.',
      procedureAlreadyInProgress =>
        '$name ($hex): the device is still answering an earlier command. '
            'Wait for its answer.',
      _ => '$name ($hex).',
    };
  }
}
