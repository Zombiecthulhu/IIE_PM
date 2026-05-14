/// Build-time overrides for Baserow (`--dart-define=KEY=value`).
class BaserowEnv {
  BaserowEnv._();

  static const String _defaultApiBase =
      'https://iie.inman-electric.com/api/';

  /// Baserow REST API root, including trailing `/` (required for Dio path join).
  static String get apiBaseUrl {
    const raw = String.fromEnvironment(
      'BASEROW_BASE_URL',
      defaultValue: _defaultApiBase,
    );
    final t = raw.trim();
    if (t.isEmpty) return _defaultApiBase;
    return t.endsWith('/') ? t : '$t/';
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

