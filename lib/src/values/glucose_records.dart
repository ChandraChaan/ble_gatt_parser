part of '../values.dart';

/// One stored reading from a glucose meter: a [GlucoseMeasurement] and, if
/// the meter sent one, its [GlucoseMeasurementContext].
final class GlucoseRecord {
  const GlucoseRecord({
    required this.measurement,
    this.context,
    this.timeOffset,
  });

  final GlucoseMeasurement measurement;
  final GlucoseMeasurementContext? context;

  /// The time offset that applies to this reading.
  ///
  /// A meter has to send the offset with the first reading of a transfer
  /// and again when it changes. In between it may leave it out, so this is
  /// the reading's own offset or, without one, the offset of the reading
  /// sent before it.
  final Duration? timeOffset;

  int get sequenceNumber => measurement.sequenceNumber;

  /// When the reading was taken, as the meter showed it to the person: the
  /// base time plus [timeOffset].
  DateTime? get time => measurement._timeWith(timeOffset);

  /// Whether the reading has a context exactly when the meter said it
  /// would. If not, once the transfer is done, ask for the record again
  /// with [RecordFilter.sequenceNumberRange].
  bool get hasExpectedContext => measurement.hasContext == (context != null);

  @override
  String toString() => _describe('GlucoseRecord', {
        'sequenceNumber': sequenceNumber,
        'time': time,
        'measurement': measurement,
        'context': context,
      });
}

/// Where a Record Access Control Point command to a glucose meter stands.
enum GlucoseTransferState {
  /// The meter has not sent its final answer yet.
  inProgress,

  /// The meter sent every record that was asked for.
  complete,

  /// The meter has no record that matches. This is a normal answer.
  noRecords,

  /// The meter answered a count: see
  /// [GlucoseRecordCollector.numberOfStoredRecords].
  counted,

  /// The transfer was stopped with
  /// [RecordAccessControlPoint.abortOperation].
  aborted,

  /// The meter refused the command or could not finish. Records already
  /// received are good, but they are not all of them.
  failed,
}

/// Follows one Record Access Control Point command to a glucose meter, and
/// puts together the stored readings the meter sends in answer to
/// [RecordAccessControlPoint.reportStoredRecords].
///
/// Pass it everything the meter notifies or indicates on Glucose
/// Measurement (0x2A18), Glucose Measurement Context (0x2A34) and the
/// Record Access Control Point (0x2A52). It matches each context to its
/// reading, carries the time offset over to readings that leave it out,
/// and tells you when the meter is done:
///
/// ```dart
/// final collector = GlucoseRecordCollector();
/// // In the listener of each of the three characteristics:
/// collector.add(characteristic.uuid, bytes);
/// if (collector.isDone) {
///   save(collector.records);
/// }
/// ```
///
/// Use a new collector for each command, a count included: once the meter
/// has given its final answer, the [state] no longer changes. It has no
/// timer: a command has timed out when the meter sends nothing for
/// [timeout], and after that no new command should be sent until you have
/// connected again.
final class GlucoseRecordCollector {
  /// How long the Glucose Profile lets a meter stay silent during a
  /// command before the command counts as failed. Restart the wait each
  /// time a value arrives.
  static const timeout = Duration(seconds: 30);

  final _records = <GlucoseRecord>[];
  final _strayContexts = <GlucoseMeasurementContext>[];
  Duration? _timeOffset;

  /// The records received so far, in the order the meter sent them, which
  /// is oldest first.
  List<GlucoseRecord> get records => List.unmodifiable(_records);

  /// Contexts whose sequence number matched no reading.
  List<GlucoseMeasurementContext> get strayContexts =>
      List.unmodifiable(_strayContexts);

  GlucoseTransferState get state => _state;
  var _state = GlucoseTransferState.inProgress;

  /// Whether the meter has sent its final answer.
  bool get isDone => _state != GlucoseTransferState.inProgress;

  /// The meter's final answer, once [isDone]. Null after a count that
  /// worked, which the meter answers with the count alone.
  RacpResponseCode? get responseCode => _responseCode;
  RacpResponseCode? _responseCode;

  /// The count the meter gave in answer to
  /// [RecordAccessControlPoint.reportNumberOfStoredRecords].
  int? get numberOfStoredRecords => _numberOfStoredRecords;
  int? _numberOfStoredRecords;

  /// The sequence number of the last record received, or null if none
  /// was. Save it once the transfer is [GlucoseTransferState.complete] and
  /// [malformedCount] is zero, and next time ask for the records after it
  /// with [RecordFilter.after].
  int? get lastSequenceNumber =>
      _records.isEmpty ? null : _records.last.sequenceNumber;

  /// How many values could not be parsed because they were too short.
  int get malformedCount => _malformedCount;
  var _malformedCount = 0;

  /// Adds a [value] the meter notified or indicated on [characteristic],
  /// and returns what it parsed to.
  ///
  /// Returns null and changes nothing for a value from any other
  /// characteristic. A value that is too short is counted in
  /// [malformedCount] and also gives null.
  GattValue? add(Object characteristic, List<int> value) {
    try {
      switch (GattCharacteristics.shortUuid(characteristic)) {
        case GattCharacteristics.glucoseMeasurement:
          final measurement = GlucoseMeasurement.parse(value);
          addMeasurement(measurement);
          return measurement;
        case GattCharacteristics.glucoseMeasurementContext:
          final context = GlucoseMeasurementContext.parse(value);
          addContext(context);
          return context;
        case GattCharacteristics.recordAccessControlPoint:
          final response = RecordAccessControlPoint.parse(value);
          addResponse(response);
          return response;
        default:
          return null;
      }
    } on FormatException {
      _malformedCount++;
      return null;
    }
  }

  /// Adds a reading that is already parsed.
  void addMeasurement(GlucoseMeasurement measurement) {
    _timeOffset = measurement.timeOffset ?? _timeOffset;
    _records.add(
      GlucoseRecord(measurement: measurement, timeOffset: _timeOffset),
    );
  }

  /// Adds a context that is already parsed, to the reading with the same
  /// sequence number.
  void addContext(GlucoseMeasurementContext context) {
    final index = _records.lastIndexWhere(
      (record) => record.sequenceNumber == context.sequenceNumber,
    );
    if (index < 0) {
      _strayContexts.add(context);
      return;
    }
    final record = _records[index];
    _records[index] = GlucoseRecord(
      measurement: record.measurement,
      context: context,
      timeOffset: record.timeOffset,
    );
  }

  /// Adds a Record Access Control Point message that is already parsed.
  ///
  /// A command ends with the first final answer. Anything after that
  /// belongs to another command and changes nothing here, such as the
  /// answer to an abort that came too late to stop a transfer.
  void addResponse(RecordAccessControlPoint response) {
    if (isDone) return;
    if (response.opCode == RacpOpCode.numberOfStoredRecordsResponse) {
      _numberOfStoredRecords = response.numberOfRecords;
      _state = GlucoseTransferState.counted;
      return;
    }
    final code = response.responseCode;
    if (code == null) return;
    if (response.requestOpCode == RacpOpCode.abortOperation) {
      // A failed abort leaves the transfer running.
      if (code != RacpResponseCode.success) return;
      _responseCode = code;
      _state = GlucoseTransferState.aborted;
      return;
    }
    _responseCode = code;
    _state = switch (code) {
      RacpResponseCode.success => GlucoseTransferState.complete,
      RacpResponseCode.noRecordsFound => GlucoseTransferState.noRecords,
      _ => GlucoseTransferState.failed,
    };
  }
}
