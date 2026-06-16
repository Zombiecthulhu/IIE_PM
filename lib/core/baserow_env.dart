/// Build-time overrides for Baserow (`--dart-define=KEY=value`).
class BaserowEnv {
  BaserowEnv._();

  static const String _defaultApiBase =
      'https://iie.inman-electric.com/api/';

  /// Baserow REST API root, including trailing `/` (required for Dio path join).
  ///
  /// If [BASEROW_BASE_URL] is set to the site origin only (e.g. `https://host/`),
  /// requests would go to `/database/...` instead of `/api/database/...`, often
  /// hitting a **redirect**; browsers then fail CORS preflight with
  /// "Redirect is not allowed for a preflight request". We normalize the common
  /// self-hosted case to **`{origin}/api/`**.
  static String get apiBaseUrl {
    const raw = String.fromEnvironment(
      'BASEROW_BASE_URL',
      defaultValue: '',
    );
    var t = raw.trim();
    if (t.isEmpty) return _defaultApiBase;
    if (!t.endsWith('/')) t = '$t/';
    final u = Uri.tryParse(t);
    if (u == null || !u.hasScheme) return _defaultApiBase;
    if (u.scheme != 'http' && u.scheme != 'https') return _defaultApiBase;

    final segs = u.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.isEmpty) {
      return '${u.origin}/api/';
    }
    if (segs.length == 1 && segs.first == 'api') {
      return '${u.origin}/api/';
    }
    if (segs.first == 'api') {
      return t;
    }
    return t;
  }

  /// Workspace **database** token (REST `Authorization: Token …`).
  ///
  /// `--dart-define=BASEROW_DATABASE_TOKEN=…` wins when non-empty (e.g. CI or rotation).
  /// Otherwise falls back to the team default so `flutter run -d chrome` works without extra flags.
  /// **Security:** treat like a password; rotate if this repo or artifact is exposed.
  static String get databaseToken {
    const fromEnv = String.fromEnvironment(
      'BASEROW_DATABASE_TOKEN',
      defaultValue: '',
    );
    final e = fromEnv.trim();
    if (e.isNotEmpty) return e;
    return _defaultDatabaseToken;
  }

  /// Same value previously shipped in client builds for this Baserow database.
  static const String _defaultDatabaseToken =
      'E35qFK2emxsXu6A3xmSO8t5TfXxtOSlI';
}

