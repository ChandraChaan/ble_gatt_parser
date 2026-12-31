import 'package:ble_gatt_parser/ble_gatt_parser.dart';
import 'package:test/test.dart';

// Tuesday 2026-10-27 09:30:00 as a GATT Date Time.
const _timestamp = [0xEA, 0x07, 0x0A, 0x1B, 0x09, 0x1E, 0x00];

void main() {
  group('CurrentTime', () {
    test('reads the clock, weekday, fractions and adjust reason', () {
      final t = CurrentTime.parse([..._timestamp, 0x02, 0x80, 0x03]);
      expect(t.time, DateTime(2026, 10, 27, 9, 30, 0, 500));
      expect(t.dayOfWeek, DateTime.tuesday);
      expect(t.time!.weekday, t.dayOfWeek);
      expect(t.adjustReason.raw, 0x03);
      expect(t.adjustReason.manualTimeUpdate, isTrue);
      expect(t.adjustReason.externalReferenceTimeUpdate, isTrue);
      expect(t.adjustReason.timeZoneChange, isFalse);
      expect(t.adjustReason.dstChange, isFalse);
    });

    test('reads a clock that does not know the date or the weekday', () {
      final t = CurrentTime.parse(List.filled(10, 0));
      expect(t.time, isNull);
      expect(t.dayOfWeek, isNull);
      expect(t.adjustReason.raw, 0);
      expect(
        CurrentTime.parse([..._timestamp, 0x08, 0x00, 0x00]).dayOfWeek,
        isNull,
      );
    });

    test('has no time when the device sends a date that cannot be', () {
      List<int> clock(int year, int month, int day, int hours, int minutes,
              int seconds) =>
          [
            year & 0xFF,
            year >> 8,
            month,
            day,
            hours,
            minutes,
            seconds,
            0,
            0,
            0
          ];
      // Month 13, 31 February, hour 24, minute 60, second 60, and years
      // outside the range the format allows.
      for (final value in [
        clock(2026, 13, 1, 9, 30, 0),
        clock(2026, 2, 31, 9, 30, 0),
        clock(2026, 10, 27, 24, 0, 0),
        clock(2026, 10, 27, 9, 60, 0),
        clock(2026, 10, 27, 9, 30, 60),
        clock(1581, 10, 27, 9, 30, 0),
        clock(10000, 10, 27, 9, 30, 0),
        clock(2026, 0, 27, 9, 30, 0),
        clock(2026, 10, 0, 9, 30, 0),
      ]) {
        expect(CurrentTime.parse(value).time, isNull, reason: '$value');
        expect(
          GattDateTime.parse(value.sublist(0, 7)).time,
          isNull,
          reason: '$value',
        );
      }
      // The edges of the range, and a leap day, are fine.
      expect(
        CurrentTime.parse(clock(1582, 1, 1, 0, 0, 0)).time,
        DateTime(1582),
      );
      expect(
        CurrentTime.parse(clock(9999, 12, 31, 23, 59, 59)).time,
        DateTime(9999, 12, 31, 23, 59, 59),
      );
      expect(
        CurrentTime.parse(clock(2028, 2, 29, 12, 0, 0)).time,
        DateTime(2028, 2, 29, 12),
      );
      expect(CurrentTime.parse(clock(2027, 2, 29, 12, 0, 0)).time, isNull);
    });

    test('reads each adjust reason', () {
      const zone = TimeAdjustReason(0x04);
      expect(zone.timeZoneChange, isTrue);
      expect(zone.manualTimeUpdate, isFalse);
      const dst = TimeAdjustReason(0x08);
      expect(dst.dstChange, isTrue);
      expect(dst.timeZoneChange, isFalse);
      expect(TimeAdjustReason.none.raw, 0);
      expect(TimeAdjustReason.manual.manualTimeUpdate, isTrue);
      expect(
        const TimeAdjustReason(0x0F).toString(),
        'TimeAdjustReason(manualTimeUpdate, externalReferenceTimeUpdate, '
        'timeZoneChange, dstChange)',
      );
    });

    test('builds the value that sets a clock', () {
      final time = DateTime(2026, 10, 27, 9, 30, 0, 500);
      expect(CurrentTime.encode(time), [..._timestamp, 0x02, 0x80, 0x01]);
      expect(
        CurrentTime.encode(time, reason: TimeAdjustReason.none),
        [..._timestamp, 0x02, 0x80, 0x00],
      );
      expect(
        CurrentTime.encode(time, reason: const TimeAdjustReason(0x02)).last,
        0x02,
      );
    });

    test('round-trips through its own bytes', () {
      for (final time in [
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 31, 23, 59, 59),
        DateTime(2028, 2, 29, 12, 0, 30, 250),
        DateTime(1582, 10, 15, 6),
        DateTime(9999, 12, 31, 23, 59, 59),
      ]) {
        final parsed = CurrentTime.parse(CurrentTime.encode(time));
        expect(parsed.time, time, reason: '$time');
        expect(parsed.dayOfWeek, time.weekday, reason: '$time');
        expect(parsed.adjustReason.manualTimeUpdate, isTrue);
      }
    });

    test('keeps the fractions of a second within one byte', () {
      for (var milliseconds = 0; milliseconds < 1000; milliseconds++) {
        final bytes = CurrentTime.encode(
          DateTime(2026, 10, 27, 9, 30, 0, milliseconds),
        );
        expect(bytes, hasLength(10));
        expect(bytes[8], inInclusiveRange(0, 255));
        expect(
          CurrentTime.parse(bytes).time!.millisecond,
          closeTo(milliseconds, 4),
        );
      }
      // Every fraction a device can send survives a round trip.
      for (var fraction = 0; fraction < 256; fraction++) {
        final time = CurrentTime.parse([..._timestamp, 0x02, fraction, 0x00]);
        expect(CurrentTime.encode(time.time!)[8], fraction);
      }
    });

    test('refuses years the format cannot hold', () {
      expect(() => CurrentTime.encode(DateTime(1581)), throwsRangeError);
      expect(() => CurrentTime.encode(DateTime(10000)), throwsRangeError);
    });

    test('throws when too short', () {
      expect(
        () => CurrentTime.parse([..._timestamp, 0x02, 0x80]),
        throwsFormatException,
      );
    });

    test('is parsed by UUID and describes itself', () {
      final value = GattParser.parse('2a2b', [..._timestamp, 0x02, 0x00, 0x01]);
      expect(value, isA<CurrentTime>());
      expect(
        value.toString(),
        'CurrentTime(time: 2026-10-27 09:30:00.000, dayOfWeek: 2, '
        'adjustReason: TimeAdjustReason(manualTimeUpdate))',
      );
    });
  });

  group('GattDateTime', () {
    test('reads a date and time', () {
      expect(
        GattDateTime.parse(_timestamp).time,
        DateTime(2026, 10, 27, 9, 30),
      );
      expect(GattDateTime.parse(List.filled(7, 0)).time, isNull);
    });

    test('builds the value that sets a clock', () {
      expect(GattDateTime.encode(DateTime(2026, 10, 27, 9, 30)), _timestamp);
      // Fractions of a second do not fit and are left out.
      expect(
        GattDateTime.encode(DateTime(2026, 10, 27, 9, 30, 0, 999)),
        _timestamp,
      );
      expect(() => GattDateTime.encode(DateTime(1500)), throwsRangeError);
    });

    test('is parsed by UUID, describes itself and throws when too short', () {
      final value = GattParser.parse(GattCharacteristics.dateTime, _timestamp);
      expect(value, isA<GattDateTime>());
      expect(value.toString(), 'GattDateTime(time: 2026-10-27 09:30:00.000)');
      expect(
        () => GattDateTime.parse(_timestamp.sublist(0, 6)),
        throwsFormatException,
      );
    });
  });
}
