# ble_gatt_parser

[![pub package](https://img.shields.io/pub/v/ble_gatt_parser.svg)](https://pub.dev/packages/ble_gatt_parser)
[![CI](https://github.com/ChandraChaan/ble_gatt_parser/actions/workflows/ci.yml/badge.svg)](https://github.com/ChandraChaan/ble_gatt_parser/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

<p align="center">
  <a href="https://chandrachaan.github.io/ble_gatt_parser/"><img src="https://raw.githubusercontent.com/ChandraChaan/ble_gatt_parser/main/doc/demo.gif" alt="ble_gatt_parser playground: simulated devices streaming notifications, with the raw bytes and parsed values side by side" width="720"></a>
  <br>
  <b><a href="https://chandrachaan.github.io/ble_gatt_parser/">Try the live playground</a></b>: no Bluetooth hardware needed
</p>

Turn the raw bytes from Bluetooth heart-rate straps, blood pressure cuffs, thermometers, scales, glucose meters, pulse oximeters and cycling or running sensors into typed Dart objects.

Your BLE plugin hands you a `List<int>`. This package tells you what it means. It also builds the few commands health devices need: asking a glucose meter for its stored readings, and setting a device's clock.

```dart
final value = GattParser.parse('2a37', [0x16, 0x50, 0x00, 0x04, 0x80, 0x03]);
// HeartRateMeasurement(bpm: 80, sensorContact: detected, rrIntervalsMs: [1000.0, 875.0])
```

- **Works with any BLE plugin**: flutter_blue_plus, flutter_reactive_ble, universal_ble, or your own platform channels
- **Pure Dart**: no native code, so it runs on Android, iOS, web, desktop and the server
- **No dependencies**
- **Follows the Bluetooth SIG specs**: every optional field, flag, unit and IEEE 11073 SFLOAT/FLOAT special value
- **Type-safe**: results are a sealed class, so a `switch` can handle every case

## Supported characteristics

| Characteristic | UUID | Devices | Result |
|---|---|---|---|
| Heart Rate Measurement | `2A37` | Chest straps, watches | `HeartRateMeasurement` (bpm, RR-intervals for HRV, energy, skin contact) |
| Body Sensor Location | `2A38` | Heart-rate sensors | `BodySensorLocation` |
| Blood Pressure Measurement | `2A35` | BP monitors | `BloodPressureMeasurement` (systolic, diastolic, MAP, pulse, status flags) |
| Intermediate Cuff Pressure | `2A36` | BP monitors | `BloodPressureMeasurement` |
| Blood Pressure Feature | `2A49` | BP monitors | `BloodPressureFeature` (which problems the monitor can detect) |
| Temperature Measurement | `2A1C` | Thermometers | `TemperatureMeasurement` (°C/°F, body site) |
| Intermediate Temperature | `2A1E` | Thermometers | `TemperatureMeasurement` |
| Weight Measurement | `2A9D` | Smart scales | `WeightMeasurement` (kg/lb, BMI, height, user) |
| Glucose Measurement | `2A18` | Glucose meters | `GlucoseMeasurement` (mg/dL and mmol/L, sample type and site, sensor status) |
| Glucose Measurement Context | `2A34` | Glucose meters | `GlucoseMeasurementContext` (meal, carbohydrate, exercise, medication, HbA1c) |
| Glucose Feature | `2A51` | Glucose meters | `GlucoseFeature` (which problems the meter can detect) |
| Record Access Control Point | `2A52` | Glucose meters | `RecordAccessControlPoint` (commands to fetch stored readings, and the meter's answers) |
| PLX Continuous Measurement | `2A5F` | Pulse oximeters | `PlxContinuousMeasurement` (SpO2, pulse, perfusion index) |
| PLX Spot-check Measurement | `2A5E` | Pulse oximeters | `PlxSpotCheckMeasurement` |
| Cycling Speed and Cadence | `2A5B` | Wheel and crank sensors | `CscMeasurement` (with speed and cadence helpers) |
| Cycling Power Measurement | `2A63` | Power meters, smart trainers | `CyclingPowerMeasurement` (all 13 optional fields) |
| RSC Measurement | `2A53` | Running foot pods | `RscMeasurement` (speed, pace, cadence, stride, distance) |
| Current Time | `2A2B` | Devices with a clock | `CurrentTime` (read it, or set it with `CurrentTime.encode`) |
| Date Time | `2A08` | Devices with a clock | `GattDateTime` |
| Battery Level | `2A19` | Almost everything | `BatteryLevel` |
| Device Name and Device Information strings | `2A00`, `2A24`–`2A29` | Almost everything | `GattString` |

## Install

```bash
dart pub add ble_gatt_parser
```

## Usage

### With flutter_blue_plus

```dart
import 'package:ble_gatt_parser/ble_gatt_parser.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

Future<void> listen(BluetoothCharacteristic characteristic) async {
  characteristic.onValueReceived.listen((bytes) {
    final value = GattParser.tryParse(characteristic.uuid, bytes);
    if (value is HeartRateMeasurement) {
      print('${value.bpm} bpm');
    }
  });
  await characteristic.setNotifyValue(true);
}
```

### With flutter_reactive_ble

```dart
ble.subscribeToCharacteristic(characteristic).listen((bytes) {
  switch (GattParser.tryParse(characteristic.characteristicId, bytes)) {
    case BloodPressureMeasurement(:final systolic, :final diastolic):
      print('$systolic/$diastolic');
    case _:
      break;
  }
});
```

`GattParser` accepts the UUID as an int (`0x2A37`), a short string (`'2a37'`), a full 128-bit string, or your plugin's UUID object.

### Parse one characteristic directly

If you already know what you're reading, call its `parse` constructor:

```dart
final bp = BloodPressureMeasurement.parse(bytes);
if (bp.status?.irregularPulse ?? false) {
  showWarning('Irregular heartbeat detected');
}
```

### Cadence and speed from cycling sensors

Cycling sensors send running totals that wrap around. Compare two notifications to get live numbers, and the wrap-around is handled for you:

```dart
CscMeasurement? previous;

void onCsc(List<int> bytes) {
  final current = CscMeasurement.parse(bytes);
  if (previous != null) {
    final rpm = current.cadenceSince(previous!);
    final speed = current.speedSince(previous!, wheelCircumferenceM: 2.105);
    print('Cadence: $rpm rpm, speed: ${(speed ?? 0) * 3.6} km/h');
  }
  previous = current;
}
```

### Reading a glucose meter's history

A glucose meter doesn't stream. It stores its readings and sends them only when you ask, through the Record Access Control Point (`2A52`). The Glucose Profile sets the order of the steps:

1. **Pair (bond) with the meter.** Every value of the Glucose Service is protected, so an unpaired meter refuses with error `0x05` or `0x0F`.
2. **Turn on** notifications for Glucose Measurement (`2A18`) and, if the meter has it, Glucose Measurement Context (`2A34`), and indications for the Record Access Control Point (`2A52`). A command sent before that is refused with error `0x81`.
3. **Write a command** to the Record Access Control Point, with response.
4. **Collect** what the meter sends until it indicates its answer on the Record Access Control Point.

`RecordAccessControlPoint` builds the commands and `GlucoseRecordCollector` does the collecting. With flutter_blue_plus:

```dart
final collector = GlucoseRecordCollector();

// The three characteristics of the Glucose Service, found after pairing.
for (final c in [measurement, context, controlPoint]) {
  c.onValueReceived.listen((bytes) {
    if (collector.isDone) return;
    collector.add(c.uuid, bytes);
    if (collector.isDone) showRecords(collector);
  });
  await c.setNotifyValue(true);
}

// Ask for everything the first time, and after that only for what is new.
await controlPoint.write(
  RecordAccessControlPoint.reportStoredRecords(
    lastSequenceNumber == null
        ? const RecordFilter.all()
        : RecordFilter.after(lastSequenceNumber),
  ),
);
```

```dart
void showRecords(GlucoseRecordCollector collector) {
  switch (collector.state) {
    case GlucoseTransferState.complete:
      for (final record in collector.records) {
        final reading = record.measurement;
        if (reading.isControlSolution) continue; // a test of the meter, not blood
        // A meter can send "too high to show" or "no result" in place of a number.
        final result = reading.hasResult ? '${reading.mgPerDl!.round()} mg/dL' : 'no result';
        print('#${record.sequenceNumber} at ${record.time}: $result, '
            '${record.context?.meal?.name ?? 'no meal given'}');
      }
      // Keep this, and next time ask only for the records after it. If a
      // value arrived damaged, keep the old number and fetch these again.
      final last = collector.lastSequenceNumber;
      if (last != null && collector.malformedCount == 0) saveLastSequenceNumber(last);
    case GlucoseTransferState.noRecords:
      print('Nothing new on the meter.');
    case GlucoseTransferState.failed:
      print('The meter could not finish: ${collector.responseCode}');
    case GlucoseTransferState.counted ||
          GlucoseTransferState.aborted ||
          GlucoseTransferState.inProgress:
      break;
  }
}
```

What the collector takes care of, and what is left to your app:

- **The time of a reading is `record.time`.** A meter has to send its time offset only with the first reading of a transfer and when the offset changes. A reading parsed by itself can therefore be off by the whole offset. The collector carries the offset over.
- **Order by sequence number, not by time.** The meter's clock may have been wrong or changed. The sequence number goes up by one with each reading. A meter may start again from zero only after a serious fault, such as a memory failure.
- **A reading is not always a number.** A meter can send "too high", "too low" or "no result" in place of the value. `reading.hasResult` is false then, and `mgPerDl` is infinity or NaN, which `round()` can't take.
- **Each context belongs to one reading.** The collector matches them by sequence number. `record.hasExpectedContext` is false if a context the meter promised did not arrive.
- **Every meter can report all records, and all records from a sequence number on**, which is what `RecordFilter.after` asks for. The other filters (`RecordFilter.first()`, `last()`, `upToSequenceNumber`, `sequenceNumberRange`) are optional for a meter. One that lacks a filter answers `RacpResponseCode.operatorNotSupported`.
- **One command at a time, and one collector for each command.** A second command during a transfer is refused with error `0x80`. To stop a transfer, write `RecordAccessControlPoint.abortOperation()`.
- **Timeout.** The collector has no timer. If the meter sends nothing for 30 seconds (`GlucoseRecordCollector.timeout`), the command has failed, and the profile wants a new connection before the next one. Start the timer when you write the command and restart it on every value.
- **Count first, for a progress bar.** A count is a command of its own. Write `RecordAccessControlPoint.reportNumberOfStoredRecords()` and give it a collector of its own: when its state is `counted`, read `numberOfStoredRecords`. Then start the transfer with a new collector.
- **Sensor status.** `reading.status` names the problems the meter reported, such as `batteryLow` or `resultTooHigh`. The profile says to ignore the bits for problems a meter can't detect, so read Glucose Feature (`2A51`) each time you connect and use `reading.status?.supportedBy(feature)`.
- **A pairing can be lost**, for example when the meter is reset or the phone forgets it. The profile then wants the person to pair again, and your app to find the services again and turn the notifications and indications on again, before the next command.

This package only reads. It has no command to delete records from a meter.

### Setting a device's clock

Blood pressure monitors, scales and glucose meters stamp readings with their own clock, so a wrong clock gives wrong times. Devices with the Current Time Service (`1805`) let you read the clock, and some let you set it:

```dart
final clock = CurrentTime.parse(await currentTime.read());
final now = DateTime.now();
if (clock.time == null || now.difference(clock.time!).abs() > const Duration(minutes: 2)) {
  await currentTime.write(CurrentTime.encode(now));
}
```

- Writing the clock is optional for a device. One that doesn't allow it refuses the write.
- A device that uses only part of the value, for example not the seconds, answers with error `0x80` (Data field ignored) and may still have set its clock. Read the clock back to check.
- On a glucose meter, the Glucose Service has the new clock change only the time offset of the readings taken from then on. Readings already stored keep their times.

### When a device refuses

A device answers a read or write it won't do with an error code, and BLE plugins pass that number on in their exceptions. `AttError` explains it:

```dart
// `code` is the error code your BLE plugin's exception carries.
if (AttError.needsPairing(code)) {
  // 0x05 or 0x0F: ask the person to pair the device, then try again.
}
print(AttError.describe(code, service: '1808'));
// 0x81 from the Glucose Service: "... turn on notifications for Glucose
// Measurement and Glucose Measurement Context, and indications for the
// Record Access Control Point, before writing a command."
```

Codes `0x80` to `0x9F` mean something different in each service, which is why `describe` takes the UUID of the service the characteristic belongs to.

### Errors

- `GattParser.parse` throws an `ArgumentError` for characteristics it doesn't support, and a `GattFormatException` if the bytes are shorter than their flags say they are.
- `GattParser.tryParse` returns `null` instead of throwing.
- `GattParser.supports(uuid)` tells you in advance.

### Good to know

- Time stamps from devices carry no time zone, so they're returned as local `DateTime`s, as the device's clock showed them. A date that can't be, such as month 13, comes back as `null`. One hour a year can't be shown that way: the hour your computer's time zone skips when its clocks go forward comes back as the hour after it.
- Readings a device marks as unavailable (IEEE 11073 NaN or NRes) come back as `double.nan`.
- Enum codes newer than the spec this package follows come back as `unknown`, not as an error.
- The package reports what a device sent. It does not judge a reading, give advice or raise alerts.
- To try all of this without a device, [ble_device_simulator](https://pub.dev/packages/ble_device_simulator) has simulated devices that send the same bytes.

## Contributing

Issues and pull requests are welcome, especially byte captures from real devices that parse incorrectly.

## About the author

Built by [Chandra ObulaReddy](https://chandrachaan.com), a Flutter architect who has shipped Bluetooth LE and wearable integrations for safety, healthcare and fitness products.
