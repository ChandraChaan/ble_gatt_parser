part of '../values.dart';

enum PressureUnit { mmHg, kPa }

enum PulseRateRange {
  withinRange,
  exceedsUpperLimit,
  belowLowerLimit,
  reserved
}

/// Problems a blood pressure monitor noticed while measuring.
///
/// A flag that is not set means "no problem" only if the monitor can detect
/// that problem. Its [BloodPressureFeature] tells which ones it can.
final class BloodPressureStatus {
  const BloodPressureStatus(this.raw);

  /// The 16-bit Measurement Status field as sent by the device.
  final int raw;

  bool get bodyMovementDetected => _has(raw, 0x01);
  bool get cuffTooLoose => _has(raw, 0x02);
  bool get irregularPulse => _has(raw, 0x04);
  PulseRateRange get pulseRateRange => PulseRateRange.values[(raw >> 3) & 0x03];
  bool get improperPosition => _has(raw, 0x20);

  @override
  String toString() {
    final problems = [
      if (bodyMovementDetected) 'bodyMovementDetected',
      if (cuffTooLoose) 'cuffTooLoose',
      if (irregularPulse) 'irregularPulse',
      if (pulseRateRange != PulseRateRange.withinRange) pulseRateRange.name,
      if (improperPosition) 'improperPosition',
    ];
    return 'BloodPressureStatus(${problems.join(', ')})';
  }
}

/// Blood Pressure Feature (0x2A49), read from blood pressure monitors: which
/// problems the monitor can detect while measuring, and what else it
/// supports.
///
/// The value does not change during a connection, so reading it once after
/// connecting is enough.
final class BloodPressureFeature extends GattValue {
  const BloodPressureFeature(this.raw);

  factory BloodPressureFeature.parse(List<int> value) => BloodPressureFeature(
        ByteReader(value, 'Blood Pressure Feature')
            .uint16('blood pressure feature'),
      );

  /// The 16-bit Blood Pressure Feature field as sent by the monitor.
  final int raw;

  /// Goes with [BloodPressureStatus.bodyMovementDetected].
  bool get bodyMovementDetection => _has(raw, 0x0001);

  /// Goes with [BloodPressureStatus.cuffTooLoose].
  bool get cuffFitDetection => _has(raw, 0x0002);

  /// Goes with [BloodPressureStatus.irregularPulse].
  bool get irregularPulseDetection => _has(raw, 0x0004);

  /// Goes with [BloodPressureStatus.pulseRateRange].
  bool get pulseRateRangeDetection => _has(raw, 0x0008);

  /// Goes with [BloodPressureStatus.improperPosition].
  bool get measurementPositionDetection => _has(raw, 0x0010);

  /// Whether the monitor can stay paired with more than one phone or
  /// computer.
  bool get multipleBonds => _has(raw, 0x0020);

  /// Whether the monitor protects its Blood Pressure Records with an
  /// E2E-CRC, a checksum.
  bool get e2eCrc => _has(raw, 0x0040);

  /// Whether the monitor has the User Data Service.
  bool get userDataService => _has(raw, 0x0080);

  /// Whether the monitor reports Device Time and User Facing Time through
  /// the Device Time Service.
  bool get userFacingTime => _has(raw, 0x0100);

  @override
  String toString() {
    final features = [
      if (bodyMovementDetection) 'bodyMovementDetection',
      if (cuffFitDetection) 'cuffFitDetection',
      if (irregularPulseDetection) 'irregularPulseDetection',
      if (pulseRateRangeDetection) 'pulseRateRangeDetection',
      if (measurementPositionDetection) 'measurementPositionDetection',
      if (multipleBonds) 'multipleBonds',
      if (e2eCrc) 'e2eCrc',
      if (userDataService) 'userDataService',
      if (userFacingTime) 'userFacingTime',
    ];
    return 'BloodPressureFeature(${features.join(', ')})';
  }
}

/// Blood Pressure Measurement (0x2A35) or Intermediate Cuff Pressure
/// (0x2A36), sent by blood pressure monitors.
///
/// For Intermediate Cuff Pressure, [systolic] holds the current cuff
/// pressure and [diastolic] and [meanArterialPressure] are NaN.
final class BloodPressureMeasurement extends GattValue {
  const BloodPressureMeasurement({
    required this.systolic,
    required this.diastolic,
    required this.meanArterialPressure,
    required this.unit,
    this.timestamp,
    this.pulseRate,
    this.userId,
    this.status,
  });

  factory BloodPressureMeasurement.parse(List<int> value) {
    final reader = ByteReader(value, 'Blood Pressure Measurement');
    final flags = reader.uint8('flags');
    final systolic = reader.sfloat('systolic');
    final diastolic = reader.sfloat('diastolic');
    final meanArterial = reader.sfloat('mean arterial pressure');
    final timestamp = _has(flags, 0x02) ? reader.dateTime('time stamp') : null;
    final pulseRate = _has(flags, 0x04) ? reader.sfloat('pulse rate') : null;
    final userId = _has(flags, 0x08) ? reader.uint8('user ID') : null;
    final status = _has(flags, 0x10)
        ? BloodPressureStatus(reader.uint16('measurement status'))
        : null;
    return BloodPressureMeasurement(
      systolic: systolic,
      diastolic: diastolic,
      meanArterialPressure: meanArterial,
      unit: _has(flags, 0x01) ? PressureUnit.kPa : PressureUnit.mmHg,
      timestamp: timestamp,
      pulseRate: pulseRate,
      userId: userId,
      status: status,
    );
  }

  final double systolic;
  final double diastolic;
  final double meanArterialPressure;
  final PressureUnit unit;
  final DateTime? timestamp;

  /// Pulse in beats per minute.
  final double? pulseRate;

  /// Which user on a shared monitor took the reading. 255 means unknown.
  final int? userId;
  final BloodPressureStatus? status;

  @override
  String toString() => _describe('BloodPressureMeasurement', {
        'systolic': systolic,
        'diastolic': diastolic,
        'meanArterialPressure': meanArterialPressure,
        'unit': unit.name,
        'timestamp': timestamp,
        'pulseRate': pulseRate,
        'userId': userId,
        'status': status,
      });
}
