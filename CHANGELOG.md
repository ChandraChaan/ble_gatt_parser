## 0.2.0

- Reads the stored readings of a glucose meter. `RecordAccessControlPoint` (`2A52`) builds the commands to report or count records and to abort, and parses the meter's answers. `RecordFilter` picks the records, and `RecordFilter.after` asks only for what is new. `GlucoseRecordCollector` puts readings, contexts and time offsets together and tells you when the meter is done.
- Parses Glucose Measurement Context (`2A34`: meal, carbohydrate, exercise, medication, HbA1c, tester and health) and Glucose Feature (`2A51`).
- Parses Blood Pressure Feature (`2A49`): which problems a blood pressure monitor can detect while measuring, and whether it supports more than one bond, the E2E-CRC, the User Data Service and User Facing Time.
- `GlucoseMeasurement.status` names the sensor status bits, `isControlSolution` marks tests done with control solution, and `hasResult` is false when a meter sends "too high", "too low" or "no result" in place of a number.
- Reads and sets a device's clock with `CurrentTime` (`2A2B`) and `GattDateTime` (`2A08`).
- `AttError` names the error codes a device refuses a read or write with, tells which ones mean "pair first", and explains the codes of the Glucose and Current Time services.
- **Fixed**: a time stamp with fields that cannot be, such as month 13 or hour 24, now reads as `null` in every characteristic. Before, it rolled over into a date the device never showed.
- **Fixed**: a 32-bit FLOAT with an exponent of 19 or more, or of -19 or less, decoded to a wrong number on the Dart VM. No health device sends such a value in normal use.
- **Fixed**: `GlucoseMeasurement.time` adds the time offset on the device's own clock. Before, it could be an hour off when the computer's time zone changed its clocks between the two times, or skipped the hour of the base time.
- **May need a change in your code**: `GattValue` has six new subtypes (`GlucoseMeasurementContext`, `GlucoseFeature`, `RecordAccessControlPoint`, `CurrentTime`, `GattDateTime`, `BloodPressureFeature`). A `switch` over `GattValue` that lists every subtype and has no default case has to handle them.

## 0.1.1

- Adds a live web playground and a demo GIF to the README.

## 0.1.0

- First release.
- Parses Heart Rate, Body Sensor Location, Blood Pressure, Intermediate Cuff Pressure, Temperature, Intermediate Temperature, Weight, Glucose, PLX Continuous and Spot-check, Cycling Speed and Cadence, Cycling Power, RSC, Battery Level, Device Name and Device Information strings.
- Decodes IEEE 11073 SFLOAT and FLOAT, including special values.
- Adds cadence and speed helpers that handle counter wrap-around.
