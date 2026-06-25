import '../../../models/field_sign_in.dart';
import '../../../models/time_entry_line.dart';

/// Office verification: join sign-ins (788) with time lines (766) by employee + work date.
enum TimeVerifyStatus {
  ok,
  missingSignIn,
  missingHours,
  noActivity,
  otWithoutSignIn,
  hoursVariance,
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

  num get totalReg => lines.fold<num>(0, (a, l) => a + l.regularHours);
  num get totalOt => lines.fold<num>(0, (a, l) => a + l.overtimeHours);
  num get totalBilled => totalReg + totalOt;
  bool get hasAbsent => lines.any((l) => l.isAbsent);

  /// Approximate on-site hours from sign-in/out timestamps (local device).
  num? get signInDurationHours {
    final s = signIn;
    if (s == null) return null;
    final inRaw = s.signedInAt.trim();
    if (inRaw.isEmpty) return null;
    final start = DateTime.tryParse(inRaw);
    if (start == null) return null;
    final outRaw = s.signedOutAt.trim();
    final end = outRaw.isEmpty ? DateTime.now() : DateTime.tryParse(outRaw);
    if (end == null) return null;
    final mins = end.difference(start).inMinutes;
    if (mins < 0) return null;
    return mins / 60.0;
  }

  TimeVerifyStatus get status {
    final hasHours = totalBilled > 0;
    final hadWork = hasHours || hasAbsent || lines.isNotEmpty;
    final signed = signIn != null;
    if (!signed && !hadWork) return TimeVerifyStatus.noActivity;
    if (!signed && totalOt > 0) return TimeVerifyStatus.otWithoutSignIn;
    if (!signed && hadWork) return TimeVerifyStatus.missingSignIn;
    if (signed && !hasHours && !hasAbsent) {
      return TimeVerifyStatus.missingHours;
    }
    final dur = signInDurationHours;
    if (signed && dur != null && hasHours) {
      final variance = (totalBilled - dur).abs();
      if (variance > 2) return TimeVerifyStatus.hoursVariance;
    }
    return TimeVerifyStatus.ok;
  }
}

class PayrollEmployeeSummary {
  const PayrollEmployeeSummary({
    required this.employeeId,
    required this.employeeName,
    required this.totalReg,
    required this.totalOt,
    required this.absentDays,
    required this.exceptionCount,
    required this.missingSignInDays,
  });

  final int employeeId;
  final String employeeName;
  final num totalReg;
  final num totalOt;
  final int absentDays;
  final int exceptionCount;
  final int missingSignInDays;
}

class PayrollProjectSummary {
  const PayrollProjectSummary({
    required this.projectId,
    required this.projectNumber,
    required this.totalReg,
    required this.totalOt,
  });

  final int projectId;
  final String projectNumber;
  final num totalReg;
  final num totalOt;
}

class PayrollPrepSummary {
  const PayrollPrepSummary({
    required this.totalReg,
    required this.totalOt,
    required this.absentCount,
    required this.exceptionCount,
    required this.byEmployee,
    required this.byProject,
    required this.exceptions,
  });

  final num totalReg;
  final num totalOt;
  final int absentCount;
  final int exceptionCount;
  final List<PayrollEmployeeSummary> byEmployee;
  final List<PayrollProjectSummary> byProject;
  final List<TimeVerifyRow> exceptions;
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

PayrollPrepSummary buildPayrollPrepSummary(List<TimeVerifyRow> rows) {
  num totalReg = 0;
  num totalOt = 0;
  var absentCount = 0;
  final empMap = <int, PayrollEmployeeSummary>{};
  final projMap = <int, PayrollProjectSummary>{};
  final exceptions = <TimeVerifyRow>[];

  for (final r in rows) {
    totalReg += r.totalReg;
    totalOt += r.totalOt;
    if (r.hasAbsent) absentCount++;

    final prev = empMap[r.employeeId];
    empMap[r.employeeId] = PayrollEmployeeSummary(
      employeeId: r.employeeId,
      employeeName: r.employeeName,
      totalReg: (prev?.totalReg ?? 0) + r.totalReg,
      totalOt: (prev?.totalOt ?? 0) + r.totalOt,
      absentDays: (prev?.absentDays ?? 0) + (r.hasAbsent ? 1 : 0),
      exceptionCount: (prev?.exceptionCount ?? 0) +
          (r.status == TimeVerifyStatus.ok ? 0 : 1),
      missingSignInDays: (prev?.missingSignInDays ?? 0) +
          (r.signIn == null && r.totalBilled > 0 ? 1 : 0),
    );

    for (final l in r.lines) {
      final pp = projMap[l.projectId];
      projMap[l.projectId] = PayrollProjectSummary(
        projectId: l.projectId,
        projectNumber: l.projectNumber,
        totalReg: (pp?.totalReg ?? 0) + l.regularHours,
        totalOt: (pp?.totalOt ?? 0) + l.overtimeHours,
      );
    }

    if (r.status != TimeVerifyStatus.ok) exceptions.add(r);
  }

  final byEmployee = empMap.values.toList()
    ..sort((a, b) =>
        a.employeeName.toLowerCase().compareTo(b.employeeName.toLowerCase()));
  final byProject = projMap.values.toList()
    ..sort((a, b) => a.projectNumber.compareTo(b.projectNumber));

  return PayrollPrepSummary(
    totalReg: totalReg,
    totalOt: totalOt,
    absentCount: absentCount,
    exceptionCount: exceptions.length,
    byEmployee: byEmployee,
    byProject: byProject,
    exceptions: exceptions,
  );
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
    data.add([
      r.date,
      r.employeeName,
      r.signIn?.signedInAt ?? '',
      r.totalReg.toString(),
      r.totalOt.toString(),
      verifyStatusLabel(r.status),
      r.lines
          .map((l) =>
              '${l.projectNumber}: ${l.regularHours}R/${l.overtimeHours}OT')
          .join('; '),
    ]);
  }
  return data;
}

List<List<String>> payrollImportCsvData(List<TimeVerifyRow> rows) {
  const h = [
    'Employee ID',
    'Employee',
    'Date',
    'Project #',
    'Reg',
    'OT',
    'Absent',
  ];
  final data = <List<String>>[h];
  for (final r in rows) {
    if (r.lines.isEmpty) {
      data.add([
        '${r.employeeId}',
        r.employeeName,
        r.date,
        '',
        r.totalReg.toString(),
        r.totalOt.toString(),
        r.hasAbsent ? 'Y' : '',
      ]);
      continue;
    }
    for (final l in r.lines) {
      data.add([
        '${r.employeeId}',
        r.employeeName,
        r.date,
        l.projectNumber,
        l.regularHours.toString(),
        l.overtimeHours.toString(),
        l.isAbsent ? 'Y' : '',
      ]);
    }
  }
  return data;
}

String verifyStatusLabel(TimeVerifyStatus s) {
  return switch (s) {
    TimeVerifyStatus.ok => 'OK',
    TimeVerifyStatus.missingSignIn => 'Missing sign-in',
    TimeVerifyStatus.missingHours => 'Missing hours / lines',
    TimeVerifyStatus.noActivity => '',
    TimeVerifyStatus.otWithoutSignIn => 'OT without sign-in',
    TimeVerifyStatus.hoursVariance => 'Hours vs sign-in variance',
  };
}

/// Monday of the week containing [d].
DateTime mondayOfWeek(DateTime d) {
  final weekday = d.weekday;
  return DateTime(d.year, d.month, d.day).subtract(Duration(days: weekday - 1));
}

/// Current pay period Mon–Sun containing today.
(DateTime start, DateTime end) currentWeekPayPeriod([DateTime? now]) {
  final n = now ?? DateTime.now();
  final mon = mondayOfWeek(n);
  return (mon, mon.add(const Duration(days: 6)));
}

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
