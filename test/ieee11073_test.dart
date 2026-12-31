import 'package:ble_gatt_parser/ble_gatt_parser.dart';
import 'package:test/test.dart';

void main() {
  group('decodeSfloat', () {
    test('decodes whole numbers', () {
      expect(decodeSfloat(0x0078), 120);
    });

    test('decodes a negative exponent exactly', () {
      expect(decodeSfloat(0xF4B5), 120.5);
    });

    test('decodes a positive exponent', () {
      expect(decodeSfloat(0x1001), 10);
    });

    test('decodes a negative mantissa', () {
      expect(decodeSfloat(0x0FFF), -1);
    });

    test('decodes reserved values', () {
      expect(decodeSfloat(0x07FF), isNaN);
      expect(decodeSfloat(0x0800), isNaN);
      expect(decodeSfloat(0x0801), isNaN);
      expect(decodeSfloat(0x07FE), double.infinity);
      expect(decodeSfloat(0x0802), double.negativeInfinity);
    });
  });

  group('decodeFloat', () {
    test('decodes a body temperature', () {
      expect(decodeFloat(0xFF00016C), 36.4);
    });

    test('decodes a negative mantissa', () {
      expect(decodeFloat(0x00FFFFFF), -1);
    });

    test('decodes reserved values', () {
      expect(decodeFloat(0x007FFFFF), isNaN);
      expect(decodeFloat(0x00800000), isNaN);
      expect(decodeFloat(0x007FFFFE), double.infinity);
      expect(decodeFloat(0x00800002), double.negativeInfinity);
    });

    test('decodes very large and very small powers of ten', () {
      // 10 to the power of 19 and above does not fit a 64-bit integer.
      expect(decodeFloat(0x12000005), 5e18);
      expect(decodeFloat(0x13000005), 5e19);
      expect(decodeFloat(0x14000005), 5e20);
      expect(decodeFloat(0x14FFFFFB), -5e20);
      expect(decodeFloat(0xEC000005), closeTo(5e-20, 1e-33));
      // The largest and the smallest exponent the format has.
      expect(decodeFloat(0x7F000001), closeTo(1e127, 1e113));
      expect(decodeFloat(0x80000001), closeTo(1e-128, 1e-141));
      // Zero stays zero, whatever its exponent.
      expect(decodeFloat(0xC0000000), 0);
      expect(decodeFloat(0x40000000), 0);
    });
  });
}
