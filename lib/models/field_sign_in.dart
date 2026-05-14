import 'baserow_parsing.dart';

import '../core/baserow_datetime.dart';
import '../core/constants.dart';

/// API field names for table 788 (handles swapped Employee/Date in Baserow).
String _kEmployeeLink() => AppConstants.field788SwappedEmployeeAndDate
    ? 'Date'
    : 'Employee';

String _kWorkDate() => AppConstants.field788SwappedEmployeeAndDate
    ? 'Employee'
    : 'Date';

/// Row in Field Sign-Ins (788).
class FieldSignIn {
  const FieldSignIn({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.date,
    required this.signedInAt,
    required this.signedOutAt,
    required this.recordedById,
    required this.notes,
    required this.dailyTimeSheetId,
    this.signature = '',
  });

  final int id;
  final int employeeId;
  final String employeeName;
  /// yyyy-mm-dd
  final String date;
  /// ISO 8601 timestamp from app.
  final String signedInAt;
  final String signedOutAt;
  final int recordedById;
  final String notes;
  final int dailyTimeSheetId;
  /// Base64 PNG from Baserow long_text `Signature` (no `data:` prefix).
  final String signature;

  factory FieldSignIn.fromJson(Map<String, dynamic> json) {
    final ek = _kEmployeeLink();
    final dk = _kWorkDate();
    return FieldSignIn(
      id: asInt(json['id']),
      employeeId: firstLinkId(json[ek]),
      employeeName: firstLinkValue(json[ek]),
      date: _normalizeWorkDate(asString(json[dk])),
      signedInAt: asString(json[AppConstants.field788SignedInAt]),
      signedOutAt: asString(json[AppConstants.field788SignedOut]),
      signature: asString(json[AppConstants.field788Signature]),
      recordedById: firstLinkId(json['Recorded By']),
      notes: asString(json[AppConstants.field788Notes]),
      dailyTimeSheetId: firstLinkId(json['Daily Time Sheet']),
    );
  }
}

/// Baserow date fields sometimes include a time portion from the API.
String _normalizeWorkDate(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '';
  final i = t.indexOf('T');
  if (i > 0) return t.substring(0, i);
  final sp = t.indexOf(' ');
  if (sp > 0) return t.substring(0, sp);
  return t;
}

/// Baserow 788 `Date` is `date_include_time`: local calendar day at 00:00, as UTC.
String _baserowDateCell(String yyyyMmDd) {
  final y = yyyyMmDd.trim();
  if (y.length == 10 && y[4] == '-' && y[7] == '-') {
    return baserowLocalDayStartUtcIso(y);
  }
  return y;
}

class FieldSignInInput {
  const FieldSignInInput({
    required this.employeeId,
    required this.date,
    required this.signedInAtIso,
    this.signedOutAtIso,
    this.recordedById,
    this.notes = '',
    this.dailyTimeSheetId,
    this.signatureBase64,
  });

  final int employeeId;
  final String date;
  final String signedInAtIso;
  final String? signedOutAtIso;
  final int? recordedById;
  final String notes;
  final int? dailyTimeSheetId;
  /// Raw base64 PNG bytes (no `data:` prefix) when [AppConstants.field788SendSignature].
  final String? signatureBase64;

  Map<String, dynamic> toBaserowBody() {
    final ek = _kEmployeeLink();
    final dk = _kWorkDate();
    final body = <String, dynamic>{
      ek: [employeeId],
      dk: _baserowDateCell(date),
      AppConstants.field788SignedInAt: signedInAtIso,
      if (recordedById != null && recordedById! > 0) 'Recorded By': [recordedById],
      if (notes.isNotEmpty) AppConstants.field788Notes: notes,
      if (dailyTimeSheetId != null && dailyTimeSheetId! > 0)
        'Daily Time Sheet': [dailyTimeSheetId],
    };
    final out = signedOutAtIso?.trim();
    if (out != null && out.isNotEmpty) {
      body[AppConstants.field788SignedOut] = out;
    }
    final sig = signatureBase64?.trim();
    if (AppConstants.field788SendSignature &&
        sig != null &&
        sig.isNotEmpty) {
      body[AppConstants.field788Signature] = sig;
    }
    return body;
  }
}
