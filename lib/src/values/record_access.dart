part of '../values.dart';

/// What a [RecordAccessControlPoint] message asks for or reports.
enum RacpOpCode {
  reportStoredRecords,
  deleteStoredRecords,
  abortOperation,
  reportNumberOfStoredRecords,
  numberOfStoredRecordsResponse,
  responseCode,
  combinedReport,
  combinedReportResponse,
  unknown;

  static RacpOpCode _fromCode(int code) =>
      code >= 1 && code <= 8 ? values[code - 1] : unknown;
}

/// How a [RecordAccessControlPoint] command picks its records.
enum RacpOperator {
  /// No operator: used by Abort Operation and by every response.
  none,
  allRecords,
  lessThanOrEqualTo,
  greaterThanOrEqualTo,
  withinRange,

  /// The oldest record.
  firstRecord,

  /// The newest record.
  lastRecord,
  unknown;

  static RacpOperator _fromCode(int code) =>
      code >= 0 && code <= 6 ? values[code] : unknown;
}

/// How a device answered a [RecordAccessControlPoint] command.
enum RacpResponseCode {
  success,
  opCodeNotSupported,
  invalidOperator,
  operatorNotSupported,
  invalidOperand,

  /// No stored record matches the command. This is a normal answer, not a
  /// fault.
  noRecordsFound,
  abortUnsuccessful,

  /// The device had to stop before it was done. Records it already sent
  /// are good, but they are not all of them.
  procedureNotCompleted,
  operandNotSupported,
  serverBusy,
  unknown;

  static RacpResponseCode _fromCode(int code) =>
      code >= 1 && code <= 10 ? values[code - 1] : unknown;
}

/// Which stored records a [RecordAccessControlPoint] command is about.
///
/// A glucose meter has to support [RecordFilter.all] and
/// [RecordFilter.fromSequenceNumber], which [RecordFilter.after] uses. The
/// others are optional: a meter that lacks one answers with
/// [RacpResponseCode.operatorNotSupported].
final class RecordFilter {
  const RecordFilter._(this._operator, [this._first, this._second]);

  /// Every stored record.
  const RecordFilter.all() : this._(0x01);

  /// Only the oldest stored record.
  const RecordFilter.first() : this._(0x05);

  /// Only the newest stored record.
  const RecordFilter.last() : this._(0x06);

  /// Records whose sequence number is [sequenceNumber] or higher.
  ///
  /// To fetch only what is new, [RecordFilter.after] is simpler.
  factory RecordFilter.fromSequenceNumber(int sequenceNumber) =>
      RecordFilter._(0x03, _check(sequenceNumber, 'sequenceNumber'));

  /// Records newer than the one with [sequenceNumber]: pass the sequence
  /// number of the last record you already have.
  ///
  /// A meter's numbers stop at 65535, so after that number this asks for
  /// the last record again.
  factory RecordFilter.after(int sequenceNumber) =>
      RecordFilter.fromSequenceNumber(
        math.min(_check(sequenceNumber, 'sequenceNumber') + 1, 0xFFFF),
      );

  /// Records whose sequence number is [sequenceNumber] or lower.
  factory RecordFilter.upToSequenceNumber(int sequenceNumber) =>
      RecordFilter._(0x02, _check(sequenceNumber, 'sequenceNumber'));

  /// Records whose sequence number is from [first] to [last], both
  /// included. Pass the same number twice to ask for one record again.
  factory RecordFilter.sequenceNumberRange(int first, int last) {
    _check(first, 'first');
    _check(last, 'last');
    if (first > last) {
      throw ArgumentError.value(first, 'first', 'Must not be above last');
    }
    return RecordFilter._(0x04, first, last);
  }

  final int _operator;
  final int? _first;
  final int? _second;

  static int _check(int sequenceNumber, String name) =>
      RangeError.checkValueInInterval(sequenceNumber, 0, 0xFFFF, name);

  /// The operator, then for a sequence number filter the filter type
  /// (0x01) and the sequence numbers.
  List<int> get _bytes => [
        _operator,
        if (_first != null) ...[0x01, _first & 0xFF, _first >> 8],
        if (_second != null) ...[_second & 0xFF, _second >> 8],
      ];
}

/// A Record Access Control Point (0x2A52) message.
///
/// Glucose meters hand over their stored readings through this
/// characteristic. The app writes a command to it: build one with
/// [reportStoredRecords], [reportNumberOfStoredRecords] or
/// [abortOperation]. The meter then notifies the readings as
/// [GlucoseMeasurement] and [GlucoseMeasurementContext] values, and
/// indicates its answer here: parse that with
/// [RecordAccessControlPoint.parse].
///
/// Turn on notifications for the two measurement characteristics and
/// indications for this one before writing a command, or the meter refuses
/// the write. [GlucoseRecordCollector] puts a whole transfer together.
///
/// There is no builder for Delete Stored Records: this package only reads.
final class RecordAccessControlPoint extends GattValue {
  const RecordAccessControlPoint({
    required this.opCode,
    this.operator = RacpOperator.none,
    this.operand = const [],
  });

  factory RecordAccessControlPoint.parse(List<int> value) {
    final reader = ByteReader(value, 'Record Access Control Point');
    final opCode = RacpOpCode._fromCode(reader.uint8('op code'));
    final operator = RacpOperator._fromCode(reader.uint8('operator'));
    final operand = List<int>.unmodifiable(reader.rest());
    final needed = switch (opCode) {
      RacpOpCode.numberOfStoredRecordsResponse => 2,
      RacpOpCode.responseCode => 2,
      _ => 0,
    };
    if (operand.length < needed) {
      throw GattFormatException(
        'Record Access Control Point: needs $needed byte(s) for the '
        '${opCode.name} operand, but only ${operand.length} left',
        value,
        2,
      );
    }
    return RecordAccessControlPoint(
      opCode: opCode,
      operator: operator,
      operand: operand,
    );
  }

  /// The command that asks a device to send the stored records [filter]
  /// picks, oldest first.
  ///
  /// The device ends the transfer with a [RacpOpCode.responseCode] message:
  /// [RacpResponseCode.success] after the last record, or
  /// [RacpResponseCode.noRecordsFound] if nothing matched.
  static List<int> reportStoredRecords([
    RecordFilter filter = const RecordFilter.all(),
  ]) =>
      [0x01, ...filter._bytes];

  /// The command that asks a device how many stored records [filter]
  /// picks. The device answers with a
  /// [RacpOpCode.numberOfStoredRecordsResponse] message.
  ///
  /// Use the count for a progress bar, not to decide whether there is
  /// something new: the person may measure again or delete a reading at any
  /// time.
  static List<int> reportNumberOfStoredRecords([
    RecordFilter filter = const RecordFilter.all(),
  ]) =>
      [0x04, ...filter._bytes];

  /// The command that stops a transfer that is under way. The device
  /// answers with a [RacpOpCode.responseCode] message whose
  /// [requestOpCode] is [RacpOpCode.abortOperation]. A few records that
  /// were already on their way can still arrive after it.
  static List<int> abortOperation() => const [0x03, 0x00];

  final RacpOpCode opCode;
  final RacpOperator operator;

  /// The bytes after the operator. Their meaning depends on [opCode].
  final List<int> operand;

  /// Whether this message ends the command it answers.
  bool get isResponse =>
      opCode == RacpOpCode.responseCode ||
      opCode == RacpOpCode.numberOfStoredRecordsResponse ||
      opCode == RacpOpCode.combinedReportResponse;

  /// The number of records, in a
  /// [RacpOpCode.numberOfStoredRecordsResponse] or
  /// [RacpOpCode.combinedReportResponse] message.
  ///
  /// The Glucose Service sends it in two bytes. Other services may use up
  /// to four.
  int? get numberOfRecords {
    if (opCode != RacpOpCode.numberOfStoredRecordsResponse &&
        opCode != RacpOpCode.combinedReportResponse) {
      return null;
    }
    if (operand.length < 2) return null;
    var count = 0;
    for (var i = math.min(operand.length, 4) - 1; i >= 0; i--) {
      count = count * 256 + operand[i];
    }
    return count;
  }

  /// The command a [RacpOpCode.responseCode] message answers.
  RacpOpCode? get requestOpCode =>
      opCode == RacpOpCode.responseCode && operand.length >= 2
          ? RacpOpCode._fromCode(operand[0])
          : null;

  /// How the command went, in a [RacpOpCode.responseCode] message.
  RacpResponseCode? get responseCode =>
      opCode == RacpOpCode.responseCode && operand.length >= 2
          ? RacpResponseCode._fromCode(operand[1])
          : null;

  @override
  String toString() => _describe('RecordAccessControlPoint', {
        'opCode': opCode.name,
        'operator': operator == RacpOperator.none ? null : operator.name,
        'numberOfRecords': numberOfRecords,
        'requestOpCode': requestOpCode?.name,
        'responseCode': responseCode?.name,
        'operand':
            operand.isEmpty || numberOfRecords != null || responseCode != null
                ? null
                : operand,
      });
}
