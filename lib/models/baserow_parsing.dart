// Helpers for parsing Baserow REST responses (with `user_field_names=true`).
//
// Baserow returns several inconsistent shapes for the same logical type:
//   - link_row: `[{id, value, order}]`  or sometimes `["string"]` in exports
//   - single_select / multiple_select: `{id, value, color}`
//   - file: `[{name, url, mime_type, thumbnails: {…}, …}]`
//   - numbers: usually strings (`"1120"`)
//   - dates: ISO strings
//
// These helpers normalize all of those to friendly Dart values.

int asInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? 0;
}

num asNum(Object? v) {
  if (v == null) return 0;
  if (v is num) return v;
  return num.tryParse('$v') ?? 0;
}

String asString(Object? v) {
  if (v == null) return '';
  if (v is Map && v['value'] != null) return v['value'].toString();
  return v.toString();
}

bool asBool(Object? v) {
  if (v is bool) return v;
  final s = '$v'.toLowerCase();
  return s == 'true' || s == '1' || s == 'yes';
}

/// Returns the row id of the first linked record, or 0 if none.
int firstLinkId(Object? v) {
  if (v is List && v.isNotEmpty) {
    final first = v.first;
    if (first is Map && first['id'] is int) return first['id'] as int;
  }
  return 0;
}

/// Returns the display value of the first linked record, or '' if none.
String firstLinkValue(Object? v) {
  if (v is List && v.isNotEmpty) {
    final first = v.first;
    if (first is Map && first['value'] != null) {
      return first['value'].toString();
    }
    if (first is String) return first;
  }
  return '';
}

/// Returns all link ids as a list of ints.
List<int> linkIds(Object? v) {
  if (v is! List) return const [];
  return v
      .whereType<Map>()
      .where((e) => e['id'] is int)
      .map((e) => e['id'] as int)
      .toList();
}

/// Returns all link values as a list of strings.
List<String> linkValues(Object? v) {
  if (v == null) return const [];
  if (v is List) {
    return v
        .map((e) {
          if (e is String) return e;
          if (e is Map && e['value'] != null) return e['value'].toString();
          return e.toString();
        })
        .where((s) => s.isNotEmpty)
        .toList();
  }
  if (v is String && v.isNotEmpty) return [v];
  return const [];
}
