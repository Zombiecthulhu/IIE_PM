// Helpers for Baserow `date` / `datetime` fields (table 788 etc.).

/// Sign-in, sign-out, and other punch-clock instants for Baserow `date` fields.
///
/// Send **UTC with `Z`**. If we send local wall time with an offset (e.g.
/// `08:40-04:00`), some Baserow builds treat the time digits as **UTC** and
/// drop the offset — so 8:40 Eastern becomes `08:40Z` → **4:40 EDT** on read.
String baserowClockEventUtcIso(DateTime d) => d.toUtc().toIso8601String();

/// [yyyyMmDd] as a **local calendar day** at 00:00, encoded in UTC ISO for the
/// primary work-date cell (`date_include_time`).
String baserowLocalDayStartUtcIso(String yyyyMmDd) {
  final y = yyyyMmDd.trim();
  if (y.length != 10 || y[4] != '-' || y[7] != '-') return y;
  final parts = y.split('-');
  final year = int.parse(parts[0]);
  final month = int.parse(parts[1]);
  final day = int.parse(parts[2]);
  return DateTime(year, month, day).toUtc().toIso8601String();
}

/// Parse a datetime from Baserow’s API. Storage is UTC; the API may omit `Z` or
/// `+00:00`. Naive ISO strings are parsed as **UTC** so lists and Baserow stay
/// aligned; [DateTime.tryParse] would treat naive strings as **local** and skew
/// times by the device offset.
DateTime? parseBaserowStoredDateTime(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;

  if (s.contains(' ') && !s.contains('T')) {
    s = s.replaceFirst(' ', 'T');
  }

  bool hasExplicitZone() {
    if (s.endsWith('Z')) return true;
    if (RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(s)) return true;
    if (RegExp(r'[+-]\d{4}$').hasMatch(s)) return true;
    return false;
  }

  final hasTime = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}').hasMatch(s);
  if (hasTime && !hasExplicitZone()) {
    s = '${s}Z';
  }
  return DateTime.tryParse(s);
}

/// Parse timestamps for **sign-in sheet** UI/PDF when Baserow echoes the grid’s
/// Eastern (or workspace) wall time **without** `Z`/offset. [parseBaserowStoredDateTime]
/// appends `Z` to naive strings (correct for true UTC storage); that shifts display
/// by the timezone offset (e.g. −4h) when API values are already local wall.
DateTime? parseBaserowSheetDisplayTime(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  if (s.contains(' ') && !s.contains('T')) {
    s = s.replaceFirst(' ', 'T');
  }
  if (s.endsWith('Z')) {
    return DateTime.tryParse(s);
  }
  if (RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(s) ||
      RegExp(r'[+-]\d{4}$').hasMatch(s)) {
    return DateTime.tryParse(s);
  }
  return DateTime.tryParse(s);
}
