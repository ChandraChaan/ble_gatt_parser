part of '../values.dart';

enum GlucoseUnit { kgPerLiter, molPerLiter }

/// What kind of sample a glucose reading came from.
enum GlucoseType {
  capillaryWholeBlood,
  capillaryPlasma,
  venousWholeBlood,
  venousPlasma,
  arterialWholeBlood,
  arterialPlasma,
  undeterminedWholeBlood,
  undeterminedPlasma,
  interstitialFluid,
  controlSolution,
  unknown;

  static GlucoseType _fromCode(int code) =>
      code >= 1 && code <= 10 ? values[code - 1] : unknown;
}

/// Where on the body a glucose sample was taken.
enum SampleLocation {
  finger,
  alternateSiteTest,
  earlobe,
  controlSolution,
  notAvailable,
  unknown;

  static SampleLocation _fromCode(int code) => switch (code) {
        >= 1 && <= 4 => values[code - 1],
        15 => notAvailable,
        _ => unknown,
      };
}

/// Problems a glucose meter noticed while measuring: the Sensor Status
/// Annunciation field of a [GlucoseMeasurement].
///
/// A flag only has a meaning if the meter's [GlucoseFeature] says the meter
/// can detect that problem. Use [supportedBy] to drop the others.
final class GlucoseSensorStatus {
  const GlucoseSensorStatus(this.raw);

  /// The 16-bit Sensor Status Annunciation field as sent by the meter.
  final int raw;

  /// The meter's battery was low.
  bool get batteryLow => _has(raw, 0x0001);

  /// The sensor was malfunctioning or faulting.
  bool get sensorMalfunction => _has(raw, 0x0002);

  /// There was not enough blood or control solution on the strip.
  bool get sampleSizeInsufficient => _has(raw, 0x0004);

  /// The strip was not inserted correctly.
  bool get stripInsertionError => _has(raw, 0x0008);

  /// The strip was the wrong type for the meter.
  bool get stripTypeIncorrect => _has(raw, 0x0010);

  /// The result was higher than the meter can process.
  bool get resultTooHigh => _has(raw, 0x0020);

  /// The result was lower than the meter can process.
  bool get resultTooLow => _has(raw, 0x0040);

  /// It was too warm for a valid result.
  bool get temperatureTooHigh => _has(raw, 0x0080);

  /// It was too cold for a valid result.
  bool get temperatureTooLow => _has(raw, 0x0100);

  /// The reading was interrupted, or the strip was pulled out too soon.
  bool get readInterrupted => _has(raw, 0x0200);

  /// A general fault happened in the meter.
  bool get generalDeviceFault => _has(raw, 0x0400);

  /// The meter's clock had a fault, so the time of the reading is
  /// inaccurate.
  bool get timeFault => _has(raw, 0x0800);

  /// Whether the meter reported any problem.
  bool get hasProblem => raw & 0x0FFF != 0;

  /// This status without the flags for problems the meter can't detect,
  /// going by its [feature].
  GlucoseSensorStatus supportedBy(GlucoseFeature feature) =>
      GlucoseSensorStatus(raw & feature._statusMask);

  @override
  String toString() {
    final problems = [
      if (batteryLow) 'batteryLow',
      if (sensorMalfunction) 'sensorMalfunction',
      if (sampleSizeInsufficient) 'sampleSizeInsufficient',
      if (stripInsertionError) 'stripInsertionError',
      if (stripTypeIncorrect) 'stripTypeIncorrect',
      if (resultTooHigh) 'resultTooHigh',
      if (resultTooLow) 'resultTooLow',
      if (temperatureTooHigh) 'temperatureTooHigh',
      if (temperatureTooLow) 'temperatureTooLow',
      if (readInterrupted) 'readInterrupted',
      if (generalDeviceFault) 'generalDeviceFault',
      if (timeFault) 'timeFault',
    ];
    return 'GlucoseSensorStatus(${problems.join(', ')})';
  }
}

/// Glucose Feature (0x2A51), read from blood glucose meters: which problems
/// the meter can detect while measuring.
///
/// Read it each time you connect: the Glucose Profile asks for that, or
/// for turning on its indications. A [GlucoseSensorStatus] flag only has a
/// meaning if the matching feature is supported here.
final class GlucoseFeature extends GattValue {
  const GlucoseFeature(this.raw);

  factory GlucoseFeature.parse(List<int> value) => GlucoseFeature(
        ByteReader(value, 'Glucose Feature').uint16('glucose feature'),
      );

  /// The 16-bit Glucose Feature field as sent by the meter.
  final int raw;

  bool get lowBatteryDetection => _has(raw, 0x0001);
  bool get sensorMalfunctionDetection => _has(raw, 0x0002);
  bool get sampleSizeDetection => _has(raw, 0x0004);
  bool get stripInsertionErrorDetection => _has(raw, 0x0008);
  bool get stripTypeErrorDetection => _has(raw, 0x0010);

  /// Covers both [GlucoseSensorStatus.resultTooHigh] and
  /// [GlucoseSensorStatus.resultTooLow].
  bool get resultHighLowDetection => _has(raw, 0x0020);

  /// Covers both [GlucoseSensorStatus.temperatureTooHigh] and
  /// [GlucoseSensorStatus.temperatureTooLow].
  bool get temperatureHighLowDetection => _has(raw, 0x0040);
  bool get readInterruptDetection => _has(raw, 0x0080);
  bool get generalDeviceFaultDetection => _has(raw, 0x0100);
  bool get timeFaultDetection => _has(raw, 0x0200);

  /// Whether the meter can stay paired with more than one phone or
  /// computer.
  bool get multipleBonds => _has(raw, 0x0400);

  /// The Sensor Status Annunciation bits this meter gives a meaning to.
  int get _statusMask =>
      (raw & 0x001F) |
      (resultHighLowDetection ? 0x0060 : 0) |
      (temperatureHighLowDetection ? 0x0180 : 0) |
      (readInterruptDetection ? 0x0200 : 0) |
      (generalDeviceFaultDetection ? 0x0400 : 0) |
      (timeFaultDetection ? 0x0800 : 0);

  @override
  String toString() {
    final features = [
      if (lowBatteryDetection) 'lowBatteryDetection',
      if (sensorMalfunctionDetection) 'sensorMalfunctionDetection',
      if (sampleSizeDetection) 'sampleSizeDetection',
      if (stripInsertionErrorDetection) 'stripInsertionErrorDetection',
      if (stripTypeErrorDetection) 'stripTypeErrorDetection',
      if (resultHighLowDetection) 'resultHighLowDetection',
      if (temperatureHighLowDetection) 'temperatureHighLowDetection',
      if (readInterruptDetection) 'readInterruptDetection',
      if (generalDeviceFaultDetection) 'generalDeviceFaultDetection',
      if (timeFaultDetection) 'timeFaultDetection',
      if (multipleBonds) 'multipleBonds',
    ];
    return 'GlucoseFeature(${features.join(', ')})';
  }
}

/// Glucose Measurement (0x2A18), sent by blood glucose meters.
///
/// A meter keeps its readings and sends them when asked through the
/// [RecordAccessControlPoint]. [GlucoseRecordCollector] puts the readings
/// of one such transfer together.
final class GlucoseMeasurement extends GattValue {
  const GlucoseMeasurement({
    required this.sequenceNumber,
    required this.baseTime,
    this.timeOffset,
    this.concentration,
    this.unit = GlucoseUnit.kgPerLiter,
    this.type,
    this.sampleLocation,
    this.sensorStatus,
    this.hasContext = false,
  }) : _baseClock = null;

  GlucoseMeasurement._parsed({
    required this.sequenceNumber,
    required DateTime? baseClock,
    required this.timeOffset,
    required this.concentration,
    required this.unit,
    required this.type,
    required this.sampleLocation,
    required this.sensorStatus,
    required this.hasContext,
  })  : _baseClock = baseClock,
        baseTime = baseClock == null ? null : _asLocalTime(baseClock);

  factory GlucoseMeasurement.parse(List<int> value) {
    final reader = ByteReader(value, 'Glucose Measurement');
    final flags = reader.uint8('flags');
    final sequenceNumber = reader.uint16('sequence number');
    final baseClock = reader.clockTime('base time');
    final offset = _has(flags, 0x01)
        ? Duration(minutes: reader.sint16('time offset'))
        : null;
    double? concentration;
    GlucoseType? type;
    SampleLocation? location;
    if (_has(flags, 0x02)) {
      concentration = reader.sfloat('glucose concentration');
      final typeAndLocation = reader.uint8('type-sample location');
      type = GlucoseType._fromCode(typeAndLocation & 0x0F);
      location = SampleLocation._fromCode(typeAndLocation >> 4);
    }
    final sensorStatus =
        _has(flags, 0x08) ? reader.uint16('sensor status annunciation') : null;
    return GlucoseMeasurement._parsed(
      sequenceNumber: sequenceNumber,
      baseClock: baseClock,
      timeOffset: offset,
      concentration: concentration,
      unit:
          _has(flags, 0x04) ? GlucoseUnit.molPerLiter : GlucoseUnit.kgPerLiter,
      type: type,
      sampleLocation: location,
      sensorStatus: sensorStatus,
      hasContext: _has(flags, 0x10),
    );
  }

  /// Increases by one with each reading. Use it to match a Glucose
  /// Measurement Context (0x2A34) to its reading.
  final int sequenceNumber;

  /// What the meter's own running clock showed when the reading was taken,
  /// or null if the meter sent a date that can't be. This is not the time
  /// the person saw on the meter: that is [time].
  final DateTime? baseTime;

  /// How far the time the person saw was from [baseTime], in whole
  /// minutes, or null if the meter left it out.
  final Duration? timeOffset;

  // The base time of a parsed reading as a UTC DateTime with the fields
  // the meter sent, for sums. See _onDeviceClock.
  final DateTime? _baseClock;

  /// The concentration in [unit].
  final double? concentration;
  final GlucoseUnit unit;
  final GlucoseType? type;
  final SampleLocation? sampleLocation;

  /// The raw Sensor Status Annunciation bit field, if the meter sent one.
  final int? sensorStatus;

  /// Whether a Glucose Measurement Context notification follows.
  final bool hasContext;

  /// [sensorStatus] as named flags, if the meter sent one.
  GlucoseSensorStatus? get status => switch (sensorStatus) {
        null => null,
        final raw => GlucoseSensorStatus(raw),
      };

  /// Whether the meter marked this as a test with control solution. Such a
  /// test checks the meter and its strips, and is not a reading from a
  /// person.
  bool get isControlSolution =>
      type == GlucoseType.controlSolution ||
      sampleLocation == SampleLocation.controlSolution;

  /// When the reading was taken: [baseTime] plus [timeOffset].
  ///
  /// A meter may leave [timeOffset] out when it is the same as in the
  /// reading it sent just before. [GlucoseRecordCollector] carries the
  /// offset over, so prefer [GlucoseRecord.time] for stored readings.
  DateTime? get time => _timeWith(timeOffset);

  /// [baseTime] plus [offset], added on the meter's clock: 20:00 plus ten
  /// hours is 06:00 the next day, also on a night when this computer's
  /// clocks change.
  DateTime? _timeWith(Duration? offset) {
    final base = baseTime;
    if (base == null) return null;
    final added = offset ?? Duration.zero;
    if (base.isUtc) return base.add(added);
    return _asLocalTime((_baseClock ?? _onDeviceClock(base)).add(added));
  }

  /// Whether the meter gave a number as its result. False when it sent no
  /// concentration, and when it sent the mark for "no result", "too high"
  /// or "too low", which arrive as NaN and infinity.
  bool get hasResult => concentration?.isFinite ?? false;

  /// The concentration in mg/dL, the unit used in the US and India.
  double? get mgPerDl => switch (concentration) {
        null => null,
        final c when unit == GlucoseUnit.kgPerLiter => c * 100000,
        final c => c * 1000 * _mgPerDlPerMmol,
      };

  /// The concentration in mmol/L, the unit used in the UK, Canada and
  /// Australia.
  double? get mmolPerL => switch (concentration) {
        null => null,
        final c when unit == GlucoseUnit.molPerLiter => c * 1000,
        final c => c * 100000 / _mgPerDlPerMmol,
      };

  // Glucose has a molar mass of 180.156 g/mol.
  static const _mgPerDlPerMmol = 18.0156;

  @override
  String toString() => _describe('GlucoseMeasurement', {
        'sequenceNumber': sequenceNumber,
        'time': time,
        'concentration': concentration,
        'unit': concentration == null ? null : unit.name,
        'type': type?.name,
        'sampleLocation': sampleLocation?.name,
        'sensorStatus': sensorStatus,
        'hasContext': hasContext ? true : null,
      });
}
