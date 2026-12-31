part of '../values.dart';

/// Which meal a carbohydrate amount belongs to.
enum CarbohydrateType {
  breakfast,
  lunch,
  dinner,
  snack,
  drink,
  supper,
  brunch,
  unknown;

  static CarbohydrateType _fromCode(int code) =>
      code >= 1 && code <= 7 ? values[code - 1] : unknown;
}

/// When a glucose reading was taken, compared with eating.
enum GlucoseMeal {
  /// Before a meal.
  preprandial,

  /// After a meal.
  postprandial,
  fasting,

  /// With snacks, drinks and so on.
  casual,
  bedtime,
  unknown;

  static GlucoseMeal _fromCode(int code) =>
      code >= 1 && code <= 5 ? values[code - 1] : unknown;
}

/// Who took a glucose reading.
enum GlucoseTester {
  self,
  healthCareProfessional,
  labTest,
  notAvailable,
  unknown;

  static GlucoseTester _fromCode(int code) => switch (code) {
        >= 1 && <= 3 => values[code - 1],
        15 => notAvailable,
        _ => unknown,
      };
}

/// How the person was when a glucose reading was taken.
enum GlucoseHealth {
  minorHealthIssues,
  majorHealthIssues,
  duringMenses,
  underStress,
  noHealthIssues,
  notAvailable,
  unknown;

  static GlucoseHealth _fromCode(int code) => switch (code) {
        >= 1 && <= 5 => values[code - 1],
        15 => notAvailable,
        _ => unknown,
      };
}

/// The kind of medication taken around a glucose reading.
enum MedicationType {
  rapidActingInsulin,
  shortActingInsulin,
  intermediateActingInsulin,
  longActingInsulin,
  preMixedInsulin,
  unknown;

  static MedicationType _fromCode(int code) =>
      code >= 1 && code <= 5 ? values[code - 1] : unknown;
}

enum MedicationUnit { kilograms, liters }

/// Glucose Measurement Context (0x2A34), sent by blood glucose meters: what
/// the person told the meter about a reading, such as the meal it followed.
///
/// A meter sends it right after the [GlucoseMeasurement] it belongs to, with
/// the same [sequenceNumber]. Every field except [sequenceNumber] is
/// optional. [GlucoseRecordCollector] matches the two for you.
final class GlucoseMeasurementContext extends GattValue {
  const GlucoseMeasurementContext({
    required this.sequenceNumber,
    this.extendedFlags,
    this.carbohydrateType,
    this.carbohydrate,
    this.meal,
    this.tester,
    this.health,
    this.exerciseDuration,
    this.exerciseIntensity,
    this.medicationType,
    this.medication,
    this.medicationUnit,
    this.hba1c,
  });

  factory GlucoseMeasurementContext.parse(List<int> value) {
    final reader = ByteReader(value, 'Glucose Measurement Context');
    final flags = reader.uint8('flags');
    final sequenceNumber = reader.uint16('sequence number');
    final extendedFlags =
        _has(flags, 0x80) ? reader.uint8('extended flags') : null;
    CarbohydrateType? carbohydrateType;
    double? carbohydrate;
    if (_has(flags, 0x01)) {
      carbohydrateType =
          CarbohydrateType._fromCode(reader.uint8('carbohydrate ID'));
      carbohydrate = reader.sfloat('carbohydrate');
    }
    final meal =
        _has(flags, 0x02) ? GlucoseMeal._fromCode(reader.uint8('meal')) : null;
    GlucoseTester? tester;
    GlucoseHealth? health;
    if (_has(flags, 0x04)) {
      final testerAndHealth = reader.uint8('tester-health');
      tester = GlucoseTester._fromCode(testerAndHealth & 0x0F);
      health = GlucoseHealth._fromCode(testerAndHealth >> 4);
    }
    Duration? exerciseDuration;
    int? exerciseIntensity;
    if (_has(flags, 0x08)) {
      exerciseDuration = Duration(seconds: reader.uint16('exercise duration'));
      exerciseIntensity = reader.uint8('exercise intensity');
    }
    MedicationType? medicationType;
    double? medication;
    if (_has(flags, 0x10)) {
      medicationType = MedicationType._fromCode(reader.uint8('medication ID'));
      medication = reader.sfloat('medication');
    }
    final hba1c = _has(flags, 0x40) ? reader.sfloat('HbA1c') : null;
    return GlucoseMeasurementContext(
      sequenceNumber: sequenceNumber,
      extendedFlags: extendedFlags,
      carbohydrateType: carbohydrateType,
      carbohydrate: carbohydrate,
      meal: meal,
      tester: tester,
      health: health,
      exerciseDuration: exerciseDuration,
      exerciseIntensity: exerciseIntensity,
      medicationType: medicationType,
      medication: medication,
      medicationUnit: medication == null
          ? null
          : _has(flags, 0x20)
              ? MedicationUnit.liters
              : MedicationUnit.kilograms,
      hba1c: hba1c,
    );
  }

  /// The sequence number of the [GlucoseMeasurement] this belongs to.
  final int sequenceNumber;

  /// The raw Extended Flags field, if the meter sent one. The spec keeps
  /// all of its bits for future use.
  final int? extendedFlags;
  final CarbohydrateType? carbohydrateType;

  /// The carbohydrate eaten, in kilograms. See [carbohydrateGrams].
  final double? carbohydrate;
  final GlucoseMeal? meal;
  final GlucoseTester? tester;
  final GlucoseHealth? health;

  /// How long the person exercised. See [exerciseDurationOverrun].
  final Duration? exerciseDuration;

  /// How hard the exercise was, in percent.
  final int? exerciseIntensity;
  final MedicationType? medicationType;

  /// The amount of medication, in [medicationUnit]. See [medicationMg] and
  /// [medicationMl].
  final double? medication;
  final MedicationUnit? medicationUnit;

  /// HbA1c in percent.
  final double? hba1c;

  /// The carbohydrate eaten, in grams.
  double? get carbohydrateGrams => switch (carbohydrate) {
        null => null,
        final kilograms => kilograms * 1000,
      };

  /// Whether the exercise lasted 65535 seconds or longer, the most the
  /// field can hold.
  bool get exerciseDurationOverrun => exerciseDuration?.inSeconds == 0xFFFF;

  /// The amount of medication in milligrams, if the meter sent a mass.
  double? get medicationMg => switch (medication) {
        final kilograms? when medicationUnit == MedicationUnit.kilograms =>
          kilograms * 1000000,
        _ => null,
      };

  /// The amount of medication in milliliters, if the meter sent a volume.
  double? get medicationMl => switch (medication) {
        final liters? when medicationUnit == MedicationUnit.liters =>
          liters * 1000,
        _ => null,
      };

  @override
  String toString() => _describe('GlucoseMeasurementContext', {
        'sequenceNumber': sequenceNumber,
        'carbohydrateType': carbohydrateType?.name,
        'carbohydrate': carbohydrate,
        'meal': meal?.name,
        'tester': tester?.name,
        'health': health?.name,
        'exerciseDuration': exerciseDuration,
        'exerciseIntensity': exerciseIntensity,
        'medicationType': medicationType?.name,
        'medication': medication,
        'medicationUnit': medicationUnit?.name,
        'hba1c': hba1c,
      });
}
