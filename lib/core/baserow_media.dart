import 'constants.dart';

/// Baserow file / thumbnail [url] values are often host-relative (`/media/...`).
/// On Flutter web, loading them as-is hits the dev server origin and returns
/// non-image bytes (404 HTML), which surfaces as "cannot be decoded".
///
/// **CORS:** Requests made with `fetch` + `Authorization` (e.g. [CachedNetworkImage])
/// require `Access-Control-Allow-Origin` to include your app origin (e.g.
/// `http://localhost:8765`). If Baserow/nginx only allows `https://iie.inman-electric.com`,
/// those requests fail. The app uses an HTML `<img>` embed on web for same-host
/// media to avoid that limitation during local dev. For a server-only fix, add
/// localhost (or your dev origin) to CORS for `/media/` or use a reverse proxy
/// that serves the Flutter app under the same site as Baserow.
///
/// Absolute URLs are returned unchanged.
String resolveBaserowFileUrl(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return t;
  if (t.startsWith('http://') || t.startsWith('https://')) return t;
  final origin = Uri.parse(AppConstants.baserowBaseUrl).origin;
  if (t.startsWith('/')) return '$origin$t';
  return '$origin/$t';
}

/// `Authorization` for private user files on the same host as [AppConstants.baserowBaseUrl].
/// Pass the same header used for the REST API (JWT or database `Token`).
Map<String, String>? baserowFileAuthHeaders({
  required String resolvedUrl,
  required String? authorizationHeader,
}) {
  final u = Uri.tryParse(resolvedUrl);
  if (u == null || !u.hasScheme || u.host.isEmpty) return null;
  final apiHost = Uri.parse(AppConstants.baserowBaseUrl).host.toLowerCase();
  if (u.host.toLowerCase() != apiHost) return null;
  if (authorizationHeader == null || authorizationHeader.isEmpty) return null;
  return {'Authorization': authorizationHeader};
}

bool isHeicOrHeifMime(String mimeType) {
  final m = mimeType.toLowerCase();
  return m == 'image/heic' || m == 'image/heif';
}
