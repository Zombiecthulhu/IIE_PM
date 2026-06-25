import 'baserow_env.dart';

/// Application-wide constants and Baserow configuration.
///
/// API base URL defaults to [BaserowEnv.apiBaseUrl] (see `--dart-define`).
class AppConstants {
  AppConstants._();

  static const String appName = 'Inman Industrial Electric';
  static const String appNameShort = 'Inman';
  static const String companyName = 'Inman Industrial Electric';

  /// Display version (keep in sync with `pubspec.yaml` version).
  static const String appVersion = '1.3.0';

  static String get baserowBaseUrl => BaserowEnv.apiBaseUrl;

  // Baserow database 195, workspace 131. See BASEROW_SCHEMA.md.
  static const int projectsTableId = 749;
  static const int employeesTableId = 745;
  static const int companiesTableId = 746;
  static const int contactsTableId = 747;
  /// Auth Users (legacy) — email / password for in-app sign-in. See BASEROW_SCHEMA.md.
  static const int authUsersTableId = 748;

  /// Baserow user-field names on table [authUsersTableId].
  static const String authUsersNameFieldName = 'Name';
  static const String authUsersEmailFieldName = 'Email';
  static const String authUsersActiveFieldName = 'Active';
  static const String authUsersPasswordFieldName = 'Password';
  static const int dailyTimeEntriesTableId = 755;
  static const int dailyReportsTableId = 756;
  static const int quotesTableId = 764;
  static const int dailyTimeSheetsTableId = 765;
  static const int timeEntryLinesTableId = 766;
  static const int rolesTableId = 767;
  static const int equipmentTableId = 768;
  static const int documentsTableId = 780;
  static const int punchlistTableId = 781;
  static const int calendarEventsTableId = 782;
  static const int documentFoldersTableId = 783;
  static const int trucksTableId = 785;
  static const int fuelCardsTableId = 787;
  /// Field Sign-Ins — digital attendance (create table 788 in Baserow if missing).
  /// See BASEROW_SCHEMA.md for required fields.
  static const int fieldSignInsTableId = 788;

  /// Toolbox Talk Topics — reusable safety topics (create table 789 in Baserow).
  static const int toolboxTalkTopicsTableId = 789;

  /// Toolbox Talks — dated sessions with attendance (create table 790 in Baserow).
  static const int toolboxTalksTableId = 790;

  /// Time attestation questions for kiosk sign-in/out (create table 791).
  static const int timeAttestationQuestionsTableId = 791;

  /// Append-only audit log for timekeeping corrections (create table 792).
  static const int timeAuditLogTableId = 792;

  /// Change Orders — contract scope/cost/schedule changes (create table 793).
  static const int changeOrdersTableId = 793;

  /// Change Order Line Items — cost breakdown rows (create table 794).
  static const int changeOrderLineItemsTableId = 794;

  /// Append-only audit log for change-order edits (create table 795).
  static const int changeOrderAuditLogTableId = 795;

  /// Roles allowed to create / edit / approve change orders (financial-class).
  static const Set<String> changeOrderManagerRoles = {
    'Office Admin',
    'Project Manager',
  };

  static bool isChangeOrderManagerRole(String role) =>
      changeOrderManagerRoles.contains(role.trim());

  /// Baserow user-field names on table [toolboxTalksTableId].
  static const String toolboxTalkProjectFieldName = 'Project';
  static const String toolboxTalkDateFieldName = 'Date';

  /// Employees (745) — 4-digit kiosk PIN set by office admin.
  static const String employeeTimeClockPinField = 'Time Clock PIN';

  /// Boolean on 788 set by the foreman bulk-attendance grid when a worker is out.
  static const String field788Absent = 'Absent';

  /// Company default: a full workday is 10 hours (unpaid lunch already excluded).
  static const num defaultWorkdayHours = 10;

  /// Time is tracked in 15-minute increments throughout the time system.
  static const int timeIncrementMinutes = 15;

  static const String field788SignOutSignature = 'Sign out Signature';
  static const String field788SignInAttestations = 'Sign In Attestations';
  static const String field788SignOutAttestations = 'Sign Out Attestations';
  static const String field788Source = 'Source';
  static const String field788RecordedBy = 'Recorded By';

  /// Set **true** only if table 788 literally has `Date` = link_row and
  /// `Employee` = date (mis-typed columns). Normal layout: `Date` = work date,
  /// `Employee` = link -> 745.
  static const bool field788SwappedEmployeeAndDate = false;

  /// Exact Baserow field name for optional sign-out (date + time on DB 788).
  static const String field788SignedOut = 'Signed out at';

  /// Optional sign-in field label (table 788 uses a datetime `date` field).
  static const String field788SignedInAt = 'Signed in at';

  /// When true, clock-in opens a signature pad and POSTs base64 PNG to
  /// [field788Signature]. Add **long_text** `Signature` on table 788 first.
  /// When false, a simple confirmation dialog is used (no image stored).
  static const bool field788SendSignature = true;

  /// Baserow long_text field for signature image (base64 without data: prefix).
  static const String field788Signature = 'Signature';

  /// Optional long_text for office/foreman notes on a sign-in row.
  static const String field788Notes = 'Notes';

  /// Roles allowed as Foreman on Daily Time Sheets (765).
  static const Set<String> dailyTimeSheetForemanRoles = {
    'Office Admin',
    'Project Manager',
    'Foreman',
  };

  static bool isDailyTimeSheetForemanRole(String role) =>
      dailyTimeSheetForemanRoles.contains(role.trim());

  static String tableRowsEndpoint(int tableId) =>
      'database/rows/table/$tableId/';

  static String get projectsEndpoint => tableRowsEndpoint(projectsTableId);
}
