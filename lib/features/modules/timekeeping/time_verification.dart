import '../../../models/field_sign_in.dart';
import '../../../models/time_entry_line.dart';

/// Office verification: join sign-ins (788) with time lines (766) by employee + work date.
enum TimeVerifyStatus {
  ok,
  missingSignIn,
  missingHours,
  noActivity,
}

class TimeVerifyRow {
  const TimeVerifyRow({
    required this.employeeId,
    required this.employeeName,
    required this.date,
    required this.signIn,
    required this.lines,
  });

  final int employeeId;
  final String employeeName;
  /// yyyy-mm-dd
  final String date;
  final FieldSignIn? signIn;
  final List<TimeEntryLine> lines;

  TimeVerifyStatus get status {
    final reg = lines.fold<num>(0, (a, l) => a + l.regularHours);
    final ot = lines.fold<num>(0, (a, l) => a + l.overtimeHours);
    final hasHours = reg + ot > 0;
    final hasAbsent = lines.any((l) => l.isAbsent);
    final hadWork = hasHours || hasAbsent || lines.isNotEmpty;
    final signed = signIn != null;
    if (!signed && !hadWork) return TimeVerifyStatus.noActivity;
    if (!signed && hadWork) return TimeVerifyStatus.missingSignIn;
    if (signed && !hasHours && !hasAbsent) {
      return TimeVerifyStatus.missingHours;
    }
    return TimeVerifyStatus.ok;
  }

  num get totalReg => lines.fold<num>(0, (a, l) => a + l.regularHours);
  num get totalOt => lines.fold<num>(0, (a, l) => a + l.overtimeHours);
}

class _Bucket {
  _Bucket(this.employeeId, this.employeeName, this.date);
  final int employeeId;
  final String employeeName;
  final String date;
  FieldSignIn? signIn;
  final List<TimeEntryLine> lines = [];
}

String _key(int employeeId, String date) => '$employeeId|$date';

/// Drops [TimeVerifyStatus.noActivity] rows so the office sees only exceptions + ok.
List<TimeVerifyRow> buildTimeVerifyRows({
  required List<FieldSignIn> signIns,
  required List<TimeEntryLine> lines,
}) {
  final tmp = <String, _Bucket>{};

  for (final s in signIns) {
    final k = _key(s.employeeId, s.date);
    tmp.putIfAbsent(k, () => _Bucket(s.employeeId, s.employeeName, s.date));
    tmp[k]!.signIn ??= s;
  }
  for (final l in lines) {
    final k = _key(l.employeeId, l.date);
    tmp.putIfAbsent(k, () => _Bucket(l.employeeId, l.employeeName, l.date));
    tmp[k]!.lines.add(l);
  }

  final out = <TimeVerifyRow>[];
  for (final b in tmp.values) {
    final row = TimeVerifyRow(
      employeeId: b.employeeId,
      employeeName: b.employeeName,
      date: b.date,
      signIn: b.signIn,
      lines: List.unmodifiable(b.lines),
    );
    if (row.status != TimeVerifyStatus.noActivity) {
      out.add(row);
    }
  }
  out.sort((a, b) {
    final c = a.date.compareTo(b.date);
    if (c != 0) return c;
    return a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase());
  });
  return out;
}

List<List<String>> verifyRowsToCsvData(List<TimeVerifyRow> rows) {
  const h = [
    'Date',
    'Employee',
    'Sign-in (ISO)',
    'Regular Hrs',
    'OT Hrs',
    'Status',
    'Projects detail',
  ];
  final data = <List<String>>[h];
  for (final r in rows) {
    final status = switch (r.status) {
      TimeVerifyStatus.ok => 'OK',
      TimeVerifyStatus.missingSignIn => 'Missing sign-in',
      TimeVerifyStatus.missingHours => 'Missing hours / lines',
      TimeVerifyStatus.noActivity => '',
    };
    final proj = r.lines
        .map((l) =>
            '${l.projectNumber}: ${l.regularHours}R/${l.overtimeHours}OT')
        .join('; ');
    data.add([
      r.date,
      r.employeeName,
      r.signIn?.signedInAt ?? '',
      r.totalReg.toString(),
      r.totalOt.toString(),
      status,
      proj,
    ]);
  }
  return data;
}
