part of '../values.dart';

/// Why a device's clock last changed: the Adjust Reason field of a
/// [CurrentTime].
final class TimeAdjustReason {
  const TimeAdjustReason(this.raw);

  /// No reason given, or the device doesn't know it.
  static const none = TimeAdjustReason(0);

  /// The time was set by hand.
  static const manual = TimeAdjustReason(0x01);

  /// The 8-bit Adjust Reason field as sent.
  final int raw;

  bool get manualTimeUpdate => _has(raw, 0x01);
  bool get externalReferenceTimeUpdate => _has(raw, 0x02);
  bool get timeZoneChange => _has(raw, 0x04);
  bool get dstChange => _has(raw, 0x08);

  @override
  String toString() {
    final reasons = [
      if (manualTimeUpdate) 'manualTimeUpdate',
      if (externalReferenceTimeUpdate) 'externalReferenceTimeUpdate',
      if (timeZoneChange) 'timeZoneChange',
      if (dstChange) 'dstChange',
    ];
    return 'TimeAdjustReason(${reasons.join(', ')})';
  }
}

/// Current Time (0x2A2B), the clock of a device that has the Current Time
/// Service.
///
/// Many health devices stamp their readings with this clock, so a wrong
/// clock gives wrong times. Read the characteristic to check the clock, and
/// if the device allows it, write [CurrentTime.encode] to set it.
final class CurrentTime extends GattValue {
  const CurrentTime({
    required this.time,
    this.dayOfWeek,
    this.adjustReason = TimeAdjustReason.none,
  });

  factory CurrentTime.parse(List<int> value) {
    final reader = ByteReader(value, 'Current Time');
    final time = reader.dateTime('date time');
    final dayOfWeek = reader.uint8('day of week');
    final fractions = reader.uint8('fractions256');
    final adjustReason = reader.uint8('adjust reason');
    return CurrentTime(
      time: time?.add(Duration(milliseconds: (fractions * 1000 / 256).round())),
      dayOfWeek: dayOfWeek >= 1 && dayOfWeek <= 7 ? dayOfWeek : null,
      adjustReason: TimeAdjustReason(adjustReason),
    );
  }

  /// The value to write to Current Time to set a device's clock to [time].
  ///
  /// The fields of [time] are sent as they are, so pass a local time for a
  /// device that shows local time. [reason] is the Adjust Reason to send.
  ///
  /// Not every device lets you write its clock. One that uses only part of
  /// the value, for example not the fractions of a second, answers with
  /// error 0x80 (Data field ignored, `AttError.dataFieldIgnored`) and may
  /// still have set its clock: read the characteristic back to check.
  static List<int> encode(
    DateTime time, {
    TimeAdjustReason reason = TimeAdjustReason.manual,
  }) =>
      [
        ..._encodeDateTime(time),
        time.weekday,
        math.min(255, (time.millisecond * 256 / 1000).round()),
        reason.raw & 0xFF,
      ];

  /// The date and time on the device's clock, or null if the device
  /// doesn't know the date or sent one that can't be.
  final DateTime? time;

  /// 1 for Monday to 7 for Sunday, like [DateTime.weekday], or null if the
  /// device doesn't know it.
  final int? dayOfWeek;
  final TimeAdjustReason adjustReason;

  @override
  String toString() => _describe('CurrentTime', {
        'time': time,
        'dayOfWeek': dayOfWeek,
        'adjustReason': adjustReason.raw == 0 ? null : adjustReason,
      });
}

/// Date Time (0x2A08): a date and time without a weekday. Some devices use
/// it for their clock in place of [CurrentTime].
final class GattDateTime extends GattValue {
  const GattDateTime(this.time);

  factory GattDateTime.parse(List<int> value) =>
      GattDateTime(ByteReader(value, 'Date Time').dateTime('date time'));

  /// The value to write to Date Time to set a device's clock to [time].
  ///
  /// The fields of [time] are sent as they are, so pass a local time for a
  /// device that shows local time.
  static List<int> encode(DateTime time) => _encodeDateTime(time);

  /// The date and time, or null if the device doesn't know the date or
  /// sent one that can't be.
  final DateTime? time;

  @override
  String toString() => _describe('GattDateTime', {'time': time});
}

// A device's clock knows no time zone. It shows a date and a time, and an
// hour later it shows one hour more, on every day of the year. A local
// DateTime follows the daylight-saving rules of the computer the code runs
// on, so a sum done on it can be an hour off. Sums on what a device's
// clock showed are therefore done on a UTC DateTime with the clock's
// fields, and a local DateTime is made of the result.

/// What [time] shows, as a UTC [DateTime] with the same fields.
DateTime _onDeviceClock(DateTime time) => time.isUtc
    ? time
    : DateTime.utc(
        time.year,
        time.month,
        time.day,
        time.hour,
        time.minute,
        time.second,
        time.millisecond,
        time.microsecond,
      );

/// A local [DateTime] with the fields of [clockTime]. For an hour that
/// this computer's time zone skips, that is the hour after it.
DateTime _asLocalTime(DateTime clockTime) => DateTime(
      clockTime.year,
      clockTime.month,
      clockTime.day,
      clockTime.hour,
      clockTime.minute,
      clockTime.second,
      clockTime.millisecond,
      clockTime.microsecond,
    );

/// A 7-byte GATT Date Time: year, month, day, hours, minutes, seconds.
List<int> _encodeDateTime(DateTime time) {
  RangeError.checkValueInInterval(time.year, 1582, 9999, 'time.year');
  return [
    time.year & 0xFF,
    time.year >> 8,
    time.month,
    time.day,
    time.hour,
    time.minute,
    time.second,
  ];
}
