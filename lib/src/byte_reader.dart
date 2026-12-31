import 'dart:typed_data';

import 'ieee11073.dart';

/// Thrown when a characteristic value is shorter than its flags say it is.
class GattFormatException extends FormatException {
  const GattFormatException(super.message, [super.source, super.offset]);
}

/// Reads little-endian GATT fields from a characteristic value, in order.
class ByteReader {
  ByteReader(List<int> value, this.characteristic)
      : bytes = Uint8List.fromList(value);

  /// Name used in error messages, such as "Heart Rate Measurement".
  final String characteristic;
  final Uint8List bytes;
  late final ByteData _data = ByteData.sublistView(bytes);
  int _offset = 0;

  int get remaining => bytes.length - _offset;

  void _need(int count, String field) {
    if (remaining < count) {
      throw GattFormatException(
        '$characteristic: needs $count byte(s) for $field at offset '
        '$_offset, but only $remaining left',
        bytes,
        _offset,
      );
    }
  }

  int uint8(String field) {
    _need(1, field);
    return _data.getUint8(_offset++);
  }

  int uint16(String field) {
    _need(2, field);
    final value = _data.getUint16(_offset, Endian.little);
    _offset += 2;
    return value;
  }

  int sint16(String field) {
    _need(2, field);
    final value = _data.getInt16(_offset, Endian.little);
    _offset += 2;
    return value;
  }

  int uint24(String field) {
    _need(3, field);
    final value = _data.getUint16(_offset, Endian.little) |
        (_data.getUint8(_offset + 2) << 16);
    _offset += 3;
    return value;
  }

  int uint32(String field) {
    _need(4, field);
    final value = _data.getUint32(_offset, Endian.little);
    _offset += 4;
    return value;
  }

  /// Reads every byte that is left.
  List<int> rest() {
    final value = bytes.sublist(_offset);
    _offset = bytes.length;
    return value;
  }

  double sfloat(String field) => decodeSfloat(uint16(field));

  double float(String field) => decodeFloat(uint32(field));

  /// Reads a 7-byte GATT Date Time. Returns null when the device reports
  /// the year, month or day as unknown (zero), and when the fields are not
  /// a date and time the format allows, such as month 13 or a year before
  /// 1582.
  ///
  /// GATT times carry no time zone, so the result is in local time, as the
  /// device's clock showed it. The one exception is an hour that this
  /// computer's time zone skips when its clocks go forward: it comes back
  /// as the hour after it.
  DateTime? dateTime(String field) {
    final shown = clockTime(field);
    if (shown == null) return null;
    return DateTime(
      shown.year,
      shown.month,
      shown.day,
      shown.hour,
      shown.minute,
      shown.second,
    );
  }

  /// Reads a 7-byte GATT Date Time as a UTC [DateTime] that has the fields
  /// the device sent, or null where [dateTime] gives null.
  ///
  /// A device's clock has every hour of every day, and so has UTC. Local
  /// time on this computer has not, so sums on what a device's clock
  /// showed are done on this value.
  DateTime? clockTime(String field) {
    _need(7, field);
    final year = uint16(field);
    final month = uint8(field);
    final day = uint8(field);
    final hours = uint8(field);
    final minutes = uint8(field);
    final seconds = uint8(field);
    if (year < 1582 || year > 9999 || month == 0 || day == 0) return null;
    // DateTime would roll impossible fields over into the next month, day
    // or hour, and give a date the device never showed.
    final rolled = DateTime.utc(year, month, day, hours, minutes, seconds);
    if (rolled.month != month ||
        rolled.day != day ||
        rolled.hour != hours ||
        rolled.minute != minutes ||
        rolled.second != seconds) {
      return null;
    }
    return rolled;
  }
}
