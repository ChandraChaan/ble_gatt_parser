import 'package:ble_gatt_parser/ble_gatt_parser.dart';
import 'package:test/test.dart';

// 2026-10-27 as a GATT Date Time, at 07:00, 12:30 and 19:00.
const _morning = [0xEA, 0x07, 0x0A, 0x1B, 0x07, 0x00, 0x00];
const _noon = [0xEA, 0x07, 0x0A, 0x1B, 0x0C, 0x1E, 0x00];
const _evening = [0xEA, 0x07, 0x0A, 0x1B, 0x13, 0x00, 0x00];

void main() {
  group('GlucoseMeasurementContext', () {
    test('reads every field', () {
      final c = GlucoseMeasurementContext.parse([
        0xFF, // Every flag, with medication in liters.
        0x07, 0x00, // Sequence number 7.
        0x00, // Extended flags.
        0x02, 0x2D, 0xD0, // Lunch, 0.045 kg of carbohydrate.
        0x02, // After a meal.
        0x51, // Tester: self. Health: no health issues.
        0x08, 0x07, 0x3C, // 1800 seconds of exercise at 60%.
        0x01, 0x03, 0xC0, // Rapid acting insulin, 0.0003 L.
        0x41, 0xF0, // HbA1c 6.5%.
      ]);
      expect(c.sequenceNumber, 7);
      expect(c.extendedFlags, 0);
      expect(c.carbohydrateType, CarbohydrateType.lunch);
      expect(c.carbohydrate, closeTo(0.045, 1e-12));
      expect(c.carbohydrateGrams, closeTo(45, 1e-9));
      expect(c.meal, GlucoseMeal.postprandial);
      expect(c.tester, GlucoseTester.self);
      expect(c.health, GlucoseHealth.noHealthIssues);
      expect(c.exerciseDuration, const Duration(minutes: 30));
      expect(c.exerciseDurationOverrun, isFalse);
      expect(c.exerciseIntensity, 60);
      expect(c.medicationType, MedicationType.rapidActingInsulin);
      expect(c.medicationUnit, MedicationUnit.liters);
      expect(c.medicationMl, closeTo(0.3, 1e-9));
      expect(c.medicationMg, isNull);
      expect(c.hba1c, 6.5);
    });

    test('reads a context with only a meal', () {
      final c = GlucoseMeasurementContext.parse([0x02, 0x02, 0x01, 0x03]);
      expect(c.sequenceNumber, 258);
      expect(c.meal, GlucoseMeal.fasting);
      expect(c.extendedFlags, isNull);
      expect(c.carbohydrateType, isNull);
      expect(c.carbohydrateGrams, isNull);
      expect(c.tester, isNull);
      expect(c.health, isNull);
      expect(c.exerciseDuration, isNull);
      expect(c.exerciseDurationOverrun, isFalse);
      expect(c.medicationType, isNull);
      expect(c.medicationUnit, isNull);
      expect(c.medicationMg, isNull);
      expect(c.medicationMl, isNull);
      expect(c.hba1c, isNull);
    });

    test('reads medication as a mass', () {
      final c = GlucoseMeasurementContext.parse(
        [0x10, 0x01, 0x00, 0x04, 0x0A, 0xA0],
      );
      expect(c.medicationType, MedicationType.longActingInsulin);
      expect(c.medicationUnit, MedicationUnit.kilograms);
      expect(c.medicationMg, closeTo(10, 1e-9));
      expect(c.medicationMl, isNull);
    });

    test('ignores the medication unit flag without a medication', () {
      final c = GlucoseMeasurementContext.parse([0x22, 0x01, 0x00, 0x05]);
      expect(c.meal, GlucoseMeal.bedtime);
      expect(c.medicationUnit, isNull);
    });

    test('reports an exercise that ran past the field', () {
      final c = GlucoseMeasurementContext.parse(
        [0x08, 0x01, 0x00, 0xFF, 0xFF, 0x64],
      );
      expect(c.exerciseDuration, const Duration(seconds: 65535));
      expect(c.exerciseDurationOverrun, isTrue);
      expect(c.exerciseIntensity, 100);
    });

    test('maps reserved codes to unknown and keeps reading', () {
      final c = GlucoseMeasurementContext.parse([
        0x17, 0x01, 0x00, //
        0x00, 0x2D, 0xD0, // Reserved carbohydrate ID.
        0x09, // Reserved meal.
        0x07, // Reserved tester and health.
        0x08, 0x0A, 0xA0, // Reserved medication ID.
      ]);
      expect(c.carbohydrateType, CarbohydrateType.unknown);
      expect(c.carbohydrateGrams, closeTo(45, 1e-9));
      expect(c.meal, GlucoseMeal.unknown);
      expect(c.tester, GlucoseTester.unknown);
      expect(c.health, GlucoseHealth.unknown);
      expect(c.medicationType, MedicationType.unknown);
      expect(c.medicationMg, closeTo(10, 1e-9));
    });

    test('reads "not available" for tester and health', () {
      final c = GlucoseMeasurementContext.parse([0x04, 0x01, 0x00, 0xFF]);
      expect(c.tester, GlucoseTester.notAvailable);
      expect(c.health, GlucoseHealth.notAvailable);
    });

    test('reads every enum code', () {
      GlucoseMeasurementContext parse(List<int> rest) =>
          GlucoseMeasurementContext.parse([0x17, 0x01, 0x00, ...rest]);
      for (var code = 1; code <= 7; code++) {
        final c = parse([code, 0x2D, 0xD0, 0x01, 0x11, 0x01, 0x0A, 0xA0]);
        expect(c.carbohydrateType, CarbohydrateType.values[code - 1]);
      }
      for (var code = 1; code <= 5; code++) {
        final c = parse(
          [0x01, 0x2D, 0xD0, code, (code << 4) | 0x01, code, 0x0A, 0xA0],
        );
        expect(c.meal, GlucoseMeal.values[code - 1]);
        expect(c.health, GlucoseHealth.values[code - 1]);
        expect(c.medicationType, MedicationType.values[code - 1]);
      }
      for (var code = 1; code <= 3; code++) {
        final c = parse(
          [0x01, 0x2D, 0xD0, 0x01, 0x10 | code, 0x01, 0x0A, 0xA0],
        );
        expect(c.tester, GlucoseTester.values[code - 1]);
      }
      expect(CarbohydrateType.values[6], CarbohydrateType.brunch);
      expect(GlucoseMeal.values[4], GlucoseMeal.bedtime);
      expect(GlucoseHealth.values[4], GlucoseHealth.noHealthIssues);
      expect(MedicationType.values[4], MedicationType.preMixedInsulin);
      expect(GlucoseTester.values[2], GlucoseTester.labTest);
    });

    test('accepts extra bytes a newer meter may add', () {
      final c = GlucoseMeasurementContext.parse(
        [0x02, 0x01, 0x00, 0x01, 0xAA, 0xBB],
      );
      expect(c.meal, GlucoseMeal.preprandial);
    });

    test('throws when shorter than its flags say', () {
      expect(
        () => GlucoseMeasurementContext.parse([0x02, 0x01, 0x00]),
        throwsFormatException,
      );
      expect(
        () => GlucoseMeasurementContext.parse([0x01, 0x01, 0x00, 0x02, 0x2D]),
        throwsFormatException,
      );
      expect(() => GlucoseMeasurementContext.parse([]), throwsFormatException);
    });

    test('is parsed by UUID and describes itself', () {
      final value = GattParser.parse('2a34', [0x02, 0x02, 0x00, 0x02]);
      expect(value, isA<GlucoseMeasurementContext>());
      expect(
        value.toString(),
        'GlucoseMeasurementContext(sequenceNumber: 2, meal: postprandial)',
      );
    });
  });

  group('GlucoseFeature', () {
    test('reads the supported features', () {
      final f = GlucoseFeature.parse([0x21, 0x04]);
      expect(f.raw, 0x0421);
      expect(f.lowBatteryDetection, isTrue);
      expect(f.resultHighLowDetection, isTrue);
      expect(f.multipleBonds, isTrue);
      expect(f.sensorMalfunctionDetection, isFalse);
      expect(f.sampleSizeDetection, isFalse);
      expect(f.stripInsertionErrorDetection, isFalse);
      expect(f.stripTypeErrorDetection, isFalse);
      expect(f.temperatureHighLowDetection, isFalse);
      expect(f.readInterruptDetection, isFalse);
      expect(f.generalDeviceFaultDetection, isFalse);
      expect(f.timeFaultDetection, isFalse);
      expect(
        f.toString(),
        'GlucoseFeature(lowBatteryDetection, resultHighLowDetection, '
        'multipleBonds)',
      );
    });

    test('reads each feature bit', () {
      final getters = <bool Function(GlucoseFeature)>[
        (f) => f.lowBatteryDetection,
        (f) => f.sensorMalfunctionDetection,
        (f) => f.sampleSizeDetection,
        (f) => f.stripInsertionErrorDetection,
        (f) => f.stripTypeErrorDetection,
        (f) => f.resultHighLowDetection,
        (f) => f.temperatureHighLowDetection,
        (f) => f.readInterruptDetection,
        (f) => f.generalDeviceFaultDetection,
        (f) => f.timeFaultDetection,
        (f) => f.multipleBonds,
      ];
      for (var bit = 0; bit < getters.length; bit++) {
        for (var other = 0; other < getters.length; other++) {
          expect(
            getters[other](GlucoseFeature(1 << bit)),
            other == bit,
            reason: 'bit $bit, getter $other',
          );
        }
      }
    });

    test('is parsed by UUID and throws when too short', () {
      expect(GattParser.parse('2a51', [0x00, 0x00]), isA<GlucoseFeature>());
      expect(() => GlucoseFeature.parse([0x21]), throwsFormatException);
    });
  });

  group('GlucoseSensorStatus', () {
    test('reads each status bit', () {
      final getters = <bool Function(GlucoseSensorStatus)>[
        (s) => s.batteryLow,
        (s) => s.sensorMalfunction,
        (s) => s.sampleSizeInsufficient,
        (s) => s.stripInsertionError,
        (s) => s.stripTypeIncorrect,
        (s) => s.resultTooHigh,
        (s) => s.resultTooLow,
        (s) => s.temperatureTooHigh,
        (s) => s.temperatureTooLow,
        (s) => s.readInterrupted,
        (s) => s.generalDeviceFault,
        (s) => s.timeFault,
      ];
      for (var bit = 0; bit < getters.length; bit++) {
        final status = GlucoseSensorStatus(1 << bit);
        expect(status.hasProblem, isTrue);
        for (var other = 0; other < getters.length; other++) {
          expect(
            getters[other](status),
            other == bit,
            reason: 'bit $bit, getter $other',
          );
        }
      }
      expect(const GlucoseSensorStatus(0).hasProblem, isFalse);
      // Bits 12 to 15 are reserved and name no problem.
      expect(const GlucoseSensorStatus(0xF000).hasProblem, isFalse);
    });

    test('comes with a measurement that has one', () {
      final g = GlucoseMeasurement.parse(
        [0x0A, 0x03, 0x00, ..._morning, 0x5F, 0xB0, 0x11, 0x21, 0x00],
      );
      expect(g.sensorStatus, 0x21);
      expect(g.status!.batteryLow, isTrue);
      expect(g.status!.resultTooHigh, isTrue);
      expect(g.status!.resultTooLow, isFalse);
      expect(
        g.status.toString(),
        'GlucoseSensorStatus(batteryLow, resultTooHigh)',
      );
      expect(
        GlucoseMeasurement.parse([0x00, 0x04, 0x00, ..._morning]).status,
        isNull,
      );
    });

    test('drops the flags a meter cannot detect', () {
      const everything = GlucoseSensorStatus(0x0FFF);
      expect(everything.supportedBy(const GlucoseFeature(0)).raw, 0);
      expect(everything.supportedBy(const GlucoseFeature(0x03FF)).raw, 0x0FFF);
      // Low battery, and results too high or too low.
      expect(everything.supportedBy(const GlucoseFeature(0x0021)).raw, 0x0061);
      // Temperature too high or too low, and time fault.
      expect(everything.supportedBy(const GlucoseFeature(0x0240)).raw, 0x0980);
      // Read interrupted, and general device fault.
      expect(everything.supportedBy(const GlucoseFeature(0x0180)).raw, 0x0600);
      // Multiple bonds is not about the sensor status.
      expect(everything.supportedBy(const GlucoseFeature(0x0400)).raw, 0);
    });
  });

  group('GlucoseMeasurement', () {
    test('knows a control solution test from a reading', () {
      final control = GlucoseMeasurement.parse(
        [0x02, 0x05, 0x00, ..._morning, 0x5F, 0xB0, 0x4A],
      );
      expect(control.type, GlucoseType.controlSolution);
      expect(control.sampleLocation, SampleLocation.controlSolution);
      expect(control.isControlSolution, isTrue);
      final reading = GlucoseMeasurement.parse(
        [0x02, 0x05, 0x00, ..._morning, 0x5F, 0xB0, 0x11],
      );
      expect(reading.isControlSolution, isFalse);
      expect(
        GlucoseMeasurement.parse([0x00, 0x05, 0x00, ..._morning])
            .isControlSolution,
        isFalse,
      );
    });

    test('accepts extra bytes a newer meter may add', () {
      final g = GlucoseMeasurement.parse(
        [0x02, 0x05, 0x00, ..._morning, 0x5F, 0xB0, 0x11, 0xAA, 0xBB],
      );
      expect(g.mgPerDl, closeTo(95, 1e-9));
    });

    test('knows a result from a reading without one', () {
      GlucoseMeasurement withConcentration(int low, int high) =>
          GlucoseMeasurement.parse(
            [0x02, 0x05, 0x00, ..._morning, low, high, 0x11],
          );
      expect(withConcentration(0x5F, 0xB0).hasResult, isTrue);
      // NaN, "not at this resolution", and too high or too low to show.
      final noResult = withConcentration(0xFF, 0x07);
      expect(noResult.hasResult, isFalse);
      expect(noResult.mgPerDl, isNaN);
      expect(withConcentration(0x00, 0x08).hasResult, isFalse);
      expect(withConcentration(0xFE, 0x07).hasResult, isFalse);
      expect(withConcentration(0xFE, 0x07).mgPerDl, double.infinity);
      expect(withConcentration(0x02, 0x08).hasResult, isFalse);
      expect(
        GlucoseMeasurement.parse([0x00, 0x05, 0x00, ..._morning]).hasResult,
        isFalse,
      );
    });

    test('has no time when the meter sends a date that cannot be', () {
      // 31 February, and hour 24.
      for (final base in [
        [0xEA, 0x07, 0x02, 0x1F, 0x07, 0x00, 0x00],
        [0xEA, 0x07, 0x0A, 0x1B, 0x18, 0x00, 0x00],
      ]) {
        final g = GlucoseMeasurement.parse(
          [0x03, 0x05, 0x00, ...base, 0x3C, 0x00, 0x5F, 0xB0, 0x11],
        );
        expect(g.baseTime, isNull);
        expect(g.time, isNull);
        expect(g.mgPerDl, closeTo(95, 1e-9));
        final collector = GlucoseRecordCollector()..addMeasurement(g);
        expect(collector.records.single.time, isNull);
      }
    });
  });

  group('RecordAccessControlPoint commands', () {
    test('match the example in the Glucose Profile specification', () {
      // Appendix A: count all records, report all records, then report
      // the records from sequence number 0x00F8 on.
      expect(
        RecordAccessControlPoint.reportNumberOfStoredRecords(),
        [0x04, 0x01],
      );
      expect(RecordAccessControlPoint.reportStoredRecords(), [0x01, 0x01]);
      expect(
        RecordAccessControlPoint.reportStoredRecords(
          RecordFilter.fromSequenceNumber(0x00F8),
        ),
        [0x01, 0x03, 0x01, 0xF8, 0x00],
      );
    });

    test('build every filter', () {
      List<int> report(RecordFilter filter) =>
          RecordAccessControlPoint.reportStoredRecords(filter);
      expect(report(const RecordFilter.all()), [0x01, 0x01]);
      expect(report(const RecordFilter.first()), [0x01, 0x05]);
      expect(report(const RecordFilter.last()), [0x01, 0x06]);
      expect(
        report(RecordFilter.upToSequenceNumber(5)),
        [0x01, 0x02, 0x01, 0x05, 0x00],
      );
      expect(
        report(RecordFilter.fromSequenceNumber(0xFFFF)),
        [0x01, 0x03, 0x01, 0xFF, 0xFF],
      );
      expect(
        report(RecordFilter.sequenceNumberRange(3, 0x1234)),
        [0x01, 0x04, 0x01, 0x03, 0x00, 0x34, 0x12],
      );
      expect(
        report(RecordFilter.sequenceNumberRange(9, 9)),
        [0x01, 0x04, 0x01, 0x09, 0x00, 0x09, 0x00],
      );
      expect(
        RecordAccessControlPoint.reportNumberOfStoredRecords(
          RecordFilter.fromSequenceNumber(10),
        ),
        [0x04, 0x03, 0x01, 0x0A, 0x00],
      );
      expect(RecordAccessControlPoint.abortOperation(), [0x03, 0x00]);
    });

    test('ask for the records after the last one received', () {
      expect(
        RecordAccessControlPoint.reportStoredRecords(RecordFilter.after(0xF7)),
        [0x01, 0x03, 0x01, 0xF8, 0x00],
      );
      expect(
        RecordAccessControlPoint.reportNumberOfStoredRecords(
          RecordFilter.after(0x01FF),
        ),
        [0x04, 0x03, 0x01, 0x00, 0x02],
      );
      // The numbers stop at 65535, so there this asks for the last record.
      expect(
        RecordAccessControlPoint.reportStoredRecords(
          RecordFilter.after(0xFFFF),
        ),
        [0x01, 0x03, 0x01, 0xFF, 0xFF],
      );
      expect(() => RecordFilter.after(-1), throwsRangeError);
      expect(() => RecordFilter.after(0x10000), throwsRangeError);
    });

    test('reject sequence numbers that do not fit', () {
      expect(() => RecordFilter.fromSequenceNumber(-1), throwsRangeError);
      expect(() => RecordFilter.fromSequenceNumber(0x10000), throwsRangeError);
      expect(() => RecordFilter.upToSequenceNumber(0x10000), throwsRangeError);
      expect(
        () => RecordFilter.sequenceNumberRange(0, 0x10000),
        throwsRangeError,
      );
      expect(
        () => RecordFilter.sequenceNumberRange(5, 4),
        throwsArgumentError,
      );
    });

    test('parse back to what they ask for', () {
      final command = RecordAccessControlPoint.parse(
        RecordAccessControlPoint.reportStoredRecords(
          RecordFilter.fromSequenceNumber(0x00F8),
        ),
      );
      expect(command.opCode, RacpOpCode.reportStoredRecords);
      expect(command.operator, RacpOperator.greaterThanOrEqualTo);
      expect(command.operand, [0x01, 0xF8, 0x00]);
      expect(command.isResponse, isFalse);
      expect(command.numberOfRecords, isNull);
      expect(command.requestOpCode, isNull);
      expect(command.responseCode, isNull);
      expect(
        command.toString(),
        'RecordAccessControlPoint(opCode: reportStoredRecords, '
        'operator: greaterThanOrEqualTo, operand: [1, 248, 0])',
      );
      final abort = RecordAccessControlPoint.parse(
        RecordAccessControlPoint.abortOperation(),
      );
      expect(abort.opCode, RacpOpCode.abortOperation);
      expect(abort.operator, RacpOperator.none);
      expect(abort.operand, isEmpty);
    });
  });

  group('RecordAccessControlPoint responses', () {
    test('match the example in the Glucose Profile specification', () {
      // Appendix A: the meter holds 0x00F7 records, then reports success
      // for the Report Stored Records command.
      final count = RecordAccessControlPoint.parse([0x05, 0x00, 0xF7, 0x00]);
      expect(count.opCode, RacpOpCode.numberOfStoredRecordsResponse);
      expect(count.operator, RacpOperator.none);
      expect(count.numberOfRecords, 247);
      expect(count.isResponse, isTrue);
      expect(count.responseCode, isNull);

      final done = RecordAccessControlPoint.parse([0x06, 0x00, 0x01, 0x01]);
      expect(done.opCode, RacpOpCode.responseCode);
      expect(done.requestOpCode, RacpOpCode.reportStoredRecords);
      expect(done.responseCode, RacpResponseCode.success);
      expect(done.isResponse, isTrue);
      expect(done.numberOfRecords, isNull);
    });

    test('read every response code', () {
      const codes = [
        RacpResponseCode.success,
        RacpResponseCode.opCodeNotSupported,
        RacpResponseCode.invalidOperator,
        RacpResponseCode.operatorNotSupported,
        RacpResponseCode.invalidOperand,
        RacpResponseCode.noRecordsFound,
        RacpResponseCode.abortUnsuccessful,
        RacpResponseCode.procedureNotCompleted,
        RacpResponseCode.operandNotSupported,
        RacpResponseCode.serverBusy,
      ];
      for (var i = 0; i < codes.length; i++) {
        final response =
            RecordAccessControlPoint.parse([0x06, 0x00, 0x01, i + 1]);
        expect(response.responseCode, codes[i]);
      }
    });

    test('read every op code and operator', () {
      const opCodes = [
        RacpOpCode.reportStoredRecords,
        RacpOpCode.deleteStoredRecords,
        RacpOpCode.abortOperation,
        RacpOpCode.reportNumberOfStoredRecords,
        RacpOpCode.numberOfStoredRecordsResponse,
        RacpOpCode.responseCode,
        RacpOpCode.combinedReport,
        RacpOpCode.combinedReportResponse,
      ];
      for (var i = 0; i < opCodes.length; i++) {
        expect(
          RecordAccessControlPoint.parse([i + 1, 0x00, 0x00, 0x00]).opCode,
          opCodes[i],
        );
      }
      const operators = [
        RacpOperator.none,
        RacpOperator.allRecords,
        RacpOperator.lessThanOrEqualTo,
        RacpOperator.greaterThanOrEqualTo,
        RacpOperator.withinRange,
        RacpOperator.firstRecord,
        RacpOperator.lastRecord,
      ];
      for (var i = 0; i < operators.length; i++) {
        expect(
          RecordAccessControlPoint.parse([0x01, i]).operator,
          operators[i],
        );
      }
    });

    test('read the answer to a combined report', () {
      // Other services answer op code 0x07 with 0x08 and a record count,
      // here in four bytes.
      final r = RecordAccessControlPoint.parse(
        [0x08, 0x00, 0x10, 0x27, 0x00, 0x00],
      );
      expect(r.opCode, RacpOpCode.combinedReportResponse);
      expect(r.isResponse, isTrue);
      expect(r.numberOfRecords, 10000);
      expect(r.responseCode, isNull);
      expect(
        RecordAccessControlPoint.parse([0x08, 0x00, 0xFF, 0xFF, 0xFF, 0xFF])
            .numberOfRecords,
        0xFFFFFFFF,
      );
      expect(
        RecordAccessControlPoint.parse([0x07, 0x01]).isResponse,
        isFalse,
      );
    });

    test('map reserved codes to unknown', () {
      final odd = RecordAccessControlPoint.parse([0x09, 0x07]);
      expect(odd.opCode, RacpOpCode.unknown);
      expect(odd.operator, RacpOperator.unknown);
      expect(RecordAccessControlPoint.parse([0x00, 0x00]).opCode,
          RacpOpCode.unknown);
      final response = RecordAccessControlPoint.parse([0x06, 0x00, 0x20, 0x7F]);
      expect(response.requestOpCode, RacpOpCode.unknown);
      expect(response.responseCode, RacpResponseCode.unknown);
      expect(
        RecordAccessControlPoint.parse([0x06, 0x00, 0x01, 0x00]).responseCode,
        RacpResponseCode.unknown,
      );
    });

    test('throw when too short', () {
      expect(() => RecordAccessControlPoint.parse([]), throwsFormatException);
      expect(
        () => RecordAccessControlPoint.parse([0x06]),
        throwsFormatException,
      );
      expect(
        () => RecordAccessControlPoint.parse([0x06, 0x00, 0x01]),
        throwsFormatException,
      );
      expect(
        () => RecordAccessControlPoint.parse([0x05, 0x00, 0xF7]),
        throwsFormatException,
      );
      expect(GattParser.tryParse('2a52', [0x06, 0x00, 0x01]), isNull);
    });

    test('are parsed by UUID and describe themselves', () {
      expect(
        GattParser.parse('2a52', [0x06, 0x00, 0x01, 0x06]).toString(),
        'RecordAccessControlPoint(opCode: responseCode, '
        'requestOpCode: reportStoredRecords, responseCode: noRecordsFound)',
      );
      expect(
        GattParser.parse(
          GattCharacteristics.recordAccessControlPoint,
          [0x05, 0x00, 0x02, 0x01],
        ).toString(),
        'RecordAccessControlPoint(opCode: numberOfStoredRecordsResponse, '
        'numberOfRecords: 258)',
      );
    });
  });

  group('GlucoseRecordCollector', () {
    // Sequence number 1: 95 mg/dL at 07:00, clock offset +60 minutes, with
    // a context that says "before a meal".
    const first = [0x13, 0x01, 0x00, ..._morning, 0x3C, 0x00, 0x5F, 0xB0, 0x11];
    const firstContext = [0x02, 0x01, 0x00, 0x01];
    // Sequence number 2: 140 mg/dL at 12:30, no offset field.
    const second = [0x02, 0x02, 0x00, ..._noon, 0x8C, 0xB0, 0x11];
    // Sequence number 3: 110 mg/dL at 19:00, clock offset -30 minutes.
    const third = [0x03, 0x03, 0x00, ..._evening, 0xE2, 0xFF, 0x6E, 0xB0, 0x11];
    // Sequence number 4: 110 mg/dL at 19:00, no offset field.
    const fourth = [0x02, 0x04, 0x00, ..._evening, 0x6E, 0xB0, 0x11];
    const success = [0x06, 0x00, 0x01, 0x01];

    test('collects a whole transfer', () {
      final collector = GlucoseRecordCollector();
      expect(collector.state, GlucoseTransferState.inProgress);
      expect(collector.isDone, isFalse);
      expect(collector.records, isEmpty);
      expect(collector.lastSequenceNumber, isNull);

      expect(collector.add('2a18', first), isA<GlucoseMeasurement>());
      expect(collector.add('2a34', firstContext),
          isA<GlucoseMeasurementContext>());
      collector
        ..add('2a18', second)
        ..add('2a18', third)
        ..add('2a18', fourth);
      expect(collector.isDone, isFalse);
      expect(collector.add('2a52', success), isA<RecordAccessControlPoint>());

      expect(collector.state, GlucoseTransferState.complete);
      expect(collector.isDone, isTrue);
      expect(collector.responseCode, RacpResponseCode.success);
      expect(collector.records.map((r) => r.sequenceNumber), [1, 2, 3, 4]);
      expect(collector.lastSequenceNumber, 4);
      expect(collector.strayContexts, isEmpty);
      expect(collector.malformedCount, 0);
      expect(collector.records.every((r) => r.hasExpectedContext), isTrue);

      final record = collector.records.first;
      expect(record.measurement.mgPerDl, closeTo(95, 1e-9));
      expect(record.context!.meal, GlucoseMeal.preprandial);
      expect(collector.records[1].context, isNull);
    });

    test('carries the time offset over to readings that leave it out', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', first)
        ..add('2a18', second)
        ..add('2a18', third)
        ..add('2a18', fourth);
      final records = collector.records;
      expect(records[0].timeOffset, const Duration(minutes: 60));
      expect(records[0].time, DateTime(2026, 10, 27, 8));
      // No offset of its own: the +60 minutes still apply.
      expect(records[1].measurement.timeOffset, isNull);
      expect(records[1].measurement.time, DateTime(2026, 10, 27, 12, 30));
      expect(records[1].timeOffset, const Duration(minutes: 60));
      expect(records[1].time, DateTime(2026, 10, 27, 13, 30));
      // The offset changed, so the meter sent it again.
      expect(records[2].timeOffset, const Duration(minutes: -30));
      expect(records[2].time, DateTime(2026, 10, 27, 18, 30));
      expect(records[3].timeOffset, const Duration(minutes: -30));
      expect(records[3].time, DateTime(2026, 10, 27, 18, 30));
    });

    test('treats a reading without any offset as offset zero', () {
      final collector = GlucoseRecordCollector()..add('2a18', second);
      expect(collector.records.single.timeOffset, isNull);
      expect(collector.records.single.time, DateTime(2026, 10, 27, 12, 30));
    });

    test('reports a meter with no matching records', () {
      final collector = GlucoseRecordCollector()
        ..add('2a52', [0x06, 0x00, 0x01, 0x06]);
      expect(collector.state, GlucoseTransferState.noRecords);
      expect(collector.isDone, isTrue);
      expect(collector.responseCode, RacpResponseCode.noRecordsFound);
      expect(collector.records, isEmpty);
    });

    test('keeps the records of a transfer the meter could not finish', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', first)
        ..add('2a18', second)
        ..add('2a52', [0x06, 0x00, 0x01, 0x08]);
      expect(collector.state, GlucoseTransferState.failed);
      expect(collector.isDone, isTrue);
      expect(collector.responseCode, RacpResponseCode.procedureNotCompleted);
      expect(collector.records, hasLength(2));
      expect(collector.lastSequenceNumber, 2);
    });

    test('fails when the meter refuses the command', () {
      final collector = GlucoseRecordCollector()
        ..add('2a52', [0x06, 0x00, 0x01, 0x04]);
      expect(collector.state, GlucoseTransferState.failed);
      expect(collector.responseCode, RacpResponseCode.operatorNotSupported);
    });

    test('ends on a successful abort and accepts records still on the way', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', first)
        // A failed abort leaves the transfer running.
        ..add('2a52', [0x06, 0x00, 0x03, 0x07]);
      expect(collector.state, GlucoseTransferState.inProgress);
      collector.add('2a52', [0x06, 0x00, 0x03, 0x01]);
      expect(collector.state, GlucoseTransferState.aborted);
      expect(collector.isDone, isTrue);
      collector.add('2a18', second);
      expect(collector.records, hasLength(2));
    });

    test('ends a count command with the number of records', () {
      final collector = GlucoseRecordCollector();
      expect(collector.numberOfStoredRecords, isNull);
      collector.add('2a52', [0x05, 0x00, 0xF7, 0x00]);
      expect(collector.numberOfStoredRecords, 247);
      expect(collector.state, GlucoseTransferState.counted);
      expect(collector.isDone, isTrue);
      // A count that worked has no response code: the count is the answer.
      expect(collector.responseCode, isNull);
      expect(collector.records, isEmpty);
    });

    test('fails when the meter refuses a count', () {
      final collector = GlucoseRecordCollector()
        ..add('2a52', [0x06, 0x00, 0x04, 0x04]);
      expect(collector.state, GlucoseTransferState.failed);
      expect(collector.isDone, isTrue);
      expect(collector.responseCode, RacpResponseCode.operatorNotSupported);
      expect(collector.numberOfStoredRecords, isNull);
    });

    test('keeps its final answer when another one arrives later', () {
      // An abort that came too late: every record had arrived already.
      final lateAbort = GlucoseRecordCollector()
        ..add('2a18', second)
        ..add('2a52', success)
        ..add('2a52', [0x06, 0x00, 0x03, 0x01]);
      expect(lateAbort.state, GlucoseTransferState.complete);
      expect(lateAbort.responseCode, RacpResponseCode.success);

      final reused = GlucoseRecordCollector()
        ..add('2a52', [0x05, 0x00, 0x02, 0x00])
        ..add('2a52', [0x06, 0x00, 0x01, 0x06]);
      expect(reused.state, GlucoseTransferState.counted);
      expect(reused.responseCode, isNull);
      expect(reused.numberOfStoredRecords, 2);
    });

    test('keeps a transfer running when an abort fails', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', second)
        ..add('2a52', [0x06, 0x00, 0x03, 0x07]);
      expect(collector.state, GlucoseTransferState.inProgress);
      expect(collector.responseCode, isNull);
      collector
        ..add('2a18', fourth)
        ..add('2a52', success);
      expect(collector.state, GlucoseTransferState.complete);
      expect(collector.records, hasLength(2));
    });

    test('adds the offset on the meter\'s clock, not on this computer\'s', () {
      // Ten hours after 20:00 is 06:00 on a clock without time zones, also
      // across the nights when clocks change in America and Europe.
      for (final (month, day) in [(3, 7), (10, 31), (3, 28), (10, 24)]) {
        final evening = [0xEA, 0x07, month, day, 0x14, 0x00, 0x00];
        // Offset +600 minutes, 95 mg/dL.
        final reading = [
          0x03,
          0x01,
          0x00,
          ...evening,
          0x58,
          0x02,
          0x5F,
          0xB0,
          0x11
        ];
        final expected = DateTime(2026, month, day + 1, 6);
        expect(GlucoseMeasurement.parse(reading).time, expected);
        final collector = GlucoseRecordCollector()..add('2a18', reading);
        expect(collector.records.single.time, expected);
        // Offset -600 minutes from 06:00 the next morning.
        final morning = [
          0xEA,
          0x07,
          expected.month,
          expected.day,
          0x06,
          0x00,
          0x00
        ];
        final earlier = [
          0x03,
          0x02,
          0x00,
          ...morning,
          0xA8,
          0xFD,
          0x5F,
          0xB0,
          0x11
        ];
        expect(
          GlucoseMeasurement.parse(earlier).time,
          DateTime(2026, month, day, 20),
        );
      }
    });

    test(
        'adds the offset to the hour the meter sent, also one that this '
        'computer\'s time zone skips', () {
      // 02:30 on the nights clocks go forward in America and in Europe.
      // Local time there has no such hour. A meter's clock has.
      for (final day in [8, 29]) {
        final skipped = [0xEA, 0x07, 0x03, day, 0x02, 0x1E, 0x00];
        // Sequence number 1, offset +60 minutes, 95 mg/dL.
        final plusHour = [
          0x03,
          0x01,
          0x00,
          ...skipped,
          0x3C,
          0x00,
          0x5F,
          0xB0,
          0x11
        ];
        // Sequence number 2, offset +600 minutes.
        final plusTen = [
          0x03,
          0x02,
          0x00,
          ...skipped,
          0x58,
          0x02,
          0x5F,
          0xB0,
          0x11
        ];
        // Sequence number 3, no offset field: it carries over.
        final carried = [0x02, 0x03, 0x00, ...skipped, 0x5F, 0xB0, 0x11];
        final afterAnHour = DateTime(2026, 3, day, 3, 30);
        final afterTenHours = DateTime(2026, 3, day, 12, 30);
        expect(GlucoseMeasurement.parse(plusHour).time, afterAnHour);
        expect(GlucoseMeasurement.parse(plusTen).time, afterTenHours);
        final collector = GlucoseRecordCollector()
          ..add('2a18', plusHour)
          ..add('2a18', plusTen)
          ..add('2a18', carried);
        expect(
          collector.records.map((record) => record.time),
          [afterAnHour, afterTenHours, afterTenHours],
        );
      }
    });

    test('adds the offset of a reading made by hand the same way', () {
      for (final day in [8, 29]) {
        final local = GlucoseMeasurement(
          sequenceNumber: 1,
          baseTime: DateTime(2026, 3, day, 1, 30),
          timeOffset: const Duration(hours: 2),
        );
        expect(local.time, DateTime(2026, 3, day, 3, 30));
        final utc = GlucoseMeasurement(
          sequenceNumber: 1,
          baseTime: DateTime.utc(2026, 3, day, 2, 30),
          timeOffset: const Duration(hours: 1),
        );
        expect(utc.time, DateTime.utc(2026, 3, day, 3, 30));
        expect(
          GlucoseRecord(measurement: utc, timeOffset: Duration.zero).time,
          DateTime.utc(2026, 3, day, 2, 30),
        );
      }
    });

    test('names the wait the Glucose Profile sets', () {
      expect(GlucoseRecordCollector.timeout, const Duration(seconds: 30));
    });

    test('flags a reading whose context did not arrive', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', first)
        ..add('2a18', second)
        ..add('2a52', success);
      expect(collector.records[0].hasExpectedContext, isFalse);
      expect(collector.records[1].hasExpectedContext, isTrue);
    });

    test('flags a context the reading did not announce', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', second)
        ..add('2a34', [0x02, 0x02, 0x00, 0x02]);
      final record = collector.records.single;
      expect(record.context!.meal, GlucoseMeal.postprandial);
      expect(record.hasExpectedContext, isFalse);
    });

    test('sets aside a context that matches no reading', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', first)
        ..add('2a34', [0x02, 0x09, 0x00, 0x01]);
      expect(collector.records.single.context, isNull);
      expect(collector.strayContexts.single.sequenceNumber, 9);
    });

    test('counts values that are too short and ignores other values', () {
      final collector = GlucoseRecordCollector();
      expect(collector.add('2a18', [0x03, 0x01]), isNull);
      expect(collector.add('2a34', [0x02, 0x01, 0x00]), isNull);
      expect(collector.add('2a52', [0x06, 0x00, 0x01]), isNull);
      expect(collector.malformedCount, 3);
      expect(collector.add('2a19', [0x55]), isNull);
      expect(collector.add('not a uuid', [0x55]), isNull);
      expect(collector.malformedCount, 3);
      expect(collector.records, isEmpty);
      expect(collector.state, GlucoseTransferState.inProgress);
    });

    test('accepts every UUID form and parsed values', () {
      final collector = GlucoseRecordCollector()
        ..add(GattCharacteristics.glucoseMeasurement, first)
        ..add('00002a34-0000-1000-8000-00805f9b34fb', firstContext)
        ..addMeasurement(GlucoseMeasurement.parse(second))
        ..addContext(GlucoseMeasurementContext.parse([0x02, 0x02, 0x00, 0x03]))
        ..addResponse(RecordAccessControlPoint.parse(success));
      expect(collector.records, hasLength(2));
      expect(collector.records[0].context!.meal, GlucoseMeal.preprandial);
      expect(collector.records[1].context!.meal, GlucoseMeal.fasting);
      expect(collector.state, GlucoseTransferState.complete);
    });

    test('hands out lists that cannot be changed', () {
      final collector = GlucoseRecordCollector()..add('2a18', first);
      expect(() => collector.records.clear(), throwsUnsupportedError);
      expect(() => collector.strayContexts.clear(), throwsUnsupportedError);
    });

    test('records describe themselves', () {
      final collector = GlucoseRecordCollector()
        ..add('2a18', second)
        ..add('2a34', [0x02, 0x02, 0x00, 0x02]);
      expect(
        collector.records.single.toString(),
        startsWith('GlucoseRecord(sequenceNumber: 2, time: 2026-10-27 12:30'),
      );
      expect(collector.records.single.toString(), contains('postprandial'));
    });
  });
}
