import 'package:ble_gatt_parser/ble_gatt_parser.dart';

/// Parses a few notifications the way you would inside a BLE plugin's
/// `onValueReceived` or `subscribeToCharacteristic` callback.
void main() {
  final notifications = <(String, List<int>)>[
    // A chest strap: 80 bpm, skin contact, two RR-intervals.
    ('2a37', [0x16, 0x50, 0x00, 0x04, 0x80, 0x03]),
    // A blood pressure cuff: 120/80 mmHg, pulse 72.
    ('2a35', [0x04, 0x78, 0x00, 0x50, 0x00, 0x5D, 0x00, 0x48, 0x00]),
    // A thermometer: 36.4 °C.
    ('2a1c', [0x00, 0x6C, 0x01, 0x00, 0xFF]),
    // A pulse oximeter: SpO2 98%, pulse 64.
    ('2a5f', [0x00, 0x62, 0x00, 0x40, 0x00]),
    // A battery at 85%.
    ('2a19', [0x55]),
  ];

  for (final (uuid, bytes) in notifications) {
    final value = GattParser.tryParse(uuid, bytes);
    final description = switch (value) {
      HeartRateMeasurement(:final bpm, :final rrIntervalsMs) =>
        'Heart rate $bpm bpm, RR $rrIntervalsMs ms',
      BloodPressureMeasurement(:final systolic, :final diastolic) =>
        'Blood pressure ${systolic.round()}/${diastolic.round()}',
      TemperatureMeasurement(:final celsius) => 'Temperature $celsius °C',
      PlxContinuousMeasurement(:final spo2) => 'SpO2 ${spo2.round()}%',
      BatteryLevel(:final percent) => 'Battery $percent%',
      null => 'Could not parse $uuid',
      _ => value.toString(),
    };
    print(description);
  }

  // A glucose meter is different: it stores its readings and sends them
  // only when asked. This is the command to write to its Record Access
  // Control Point (0x2A52) to ask for every stored reading.
  print('Write to 0x2A52: ${RecordAccessControlPoint.reportStoredRecords()}');

  // What a meter then sends, on three characteristics. The collector puts
  // the pieces together and knows when the meter is done.
  final collector = GlucoseRecordCollector();
  final fromMeter = <(String, List<int>)>[
    // Reading 1: 94 mg/dL on 30 December 2026 at 07:15, with a context.
    (
      '2a18',
      [
        0x13,
        0x01,
        0x00,
        0xEA,
        0x07,
        0x0C,
        0x1E,
        0x07,
        0x0F,
        0x00,
        0x00,
        0x00,
        0x5E,
        0xB0,
        0x11
      ]
    ),
    // Its context: taken fasting.
    ('2a34', [0x02, 0x01, 0x00, 0x03]),
    // Reading 2: 156 mg/dL the same day at 21:30.
    (
      '2a18',
      [
        0x02,
        0x02,
        0x00,
        0xEA,
        0x07,
        0x0C,
        0x1E,
        0x15,
        0x1E,
        0x00,
        0x9C,
        0xB0,
        0x11
      ]
    ),
    // The meter's answer: all records sent.
    ('2a52', [0x06, 0x00, 0x01, 0x01]),
  ];
  for (final (uuid, bytes) in fromMeter) {
    collector.add(uuid, bytes);
  }
  print('Transfer ${collector.state.name}:');
  for (final record in collector.records) {
    final reading = record.measurement;
    // A meter can send "too high to show" or "no result" in place of a
    // number.
    final result =
        reading.hasResult ? '${reading.mgPerDl!.round()} mg/dL' : 'no result';
    print('  #${record.sequenceNumber} at ${record.time}: $result'
        '${record.context?.meal == null ? '' : ', ${record.context!.meal!.name}'}');
  }

  // Next time, ask only for the readings after the last one received.
  final last = collector.lastSequenceNumber;
  if (last != null) {
    final command =
        RecordAccessControlPoint.reportStoredRecords(RecordFilter.after(last));
    print('Next time, write to 0x2A52: $command');
  }

  // The value to write to Current Time (0x2A2B) to set a device's clock.
  print(
      'Write to 0x2A2B: ${CurrentTime.encode(DateTime(2026, 12, 31, 8, 30))}');
}
