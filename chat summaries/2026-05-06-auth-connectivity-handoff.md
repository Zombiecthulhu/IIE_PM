# Chat summary — Auth, table 748 login, connectivity, RBAC (handoff for future sessions)

**Purpose:** Give new chats enough context to continue the Inman ERP Flutter app without re-deriving Baserow URLs, auth modes, and file locations.

---

## Product / architecture constraints (don’t forget)

- **Cloudflare allowlisting** stays the **outer** network gate. App auth is **inside** that perimeter.
- **Two credential layers:**
  1. **Database token** (`Authorization: Token …`) — embedded default in code (see below) or overridden with `--dart-define=BASEROW_DATABASE_TOKEN=…`. Used for **REST after login** when using Auth Users (748) flow, and for pre-login calls when anonymous + default token.
  2. **Optional workspace JWT** — used only if you **omit** the database token from the build (rare now); `POST /api/user/token-auth/`.

---

## Auth flows (what actually runs)

### Primary: Auth Users table **748**

- **When:** `BaserowEnv.databaseToken` is non-empty (default is set in `lib/core/baserow_env.dart`; env define overrides).
- **Sign-in:** Email + password must match Baserow row on **748** (`Email`, `Active`, `Password` field).
- **Password verification:** Baserow **1.34+** uses a **single** endpoint (not per-field URL):
  - `POST /api/database/fields/password-authentication/`
  - Body: `{ "field_id": <id>, "row_id": <id>, "password": "<plain>" }`
  - Response: `{ "is_correct": true | false }`
- **Wrong paths (404):** `.../database/fields/{id}/authenticate-row/` and `authenticate_row/` — **not** the current API; kept only as **legacy fallback** after 404 on the official route.
- **Baserow setup:** On the Password field, enable **Allow API endpoint authentication**. Token must be allowed to read 748 and call that endpoint.
- **Session kind:** `AuthKind.authUsersTable`; Hive flag `AuthHiveKeys.authViaAuthUsers748` (`'1'`); JWT keys cleared on this path.

### Alternate: Workspace JWT

- **When:** DB token define is empty **and** no embedded default (currently default token is embedded — JWT path mainly for builds that strip it).
- **Files:** `lib/state/auth_session_notifier.dart` — `_loginWithJwt`.

### Anonymous + token

- If logged out but default DB token exists: `AuthKind.anonymous` may still send `Token …` for reachability ping (see connectivity).

### Tests

- **`authTestBypassOverrides`** in widget tests so `InmanApp` doesn’t sit on `LoginPage` without Hive.
- **`ProviderContainer(overrides: authTestBypassOverrides)`** for `_FakeUploader` / `baserowClientProvider` in `test/photo_upload_test.dart`.
- **`AuthKind.testBypass`** — full menu access for tests.

---

## Important files (map for future edits)

| Area | Location |
|------|----------|
| Env / API base / DB token default + override | `lib/core/baserow_env.dart` |
| Table 748 login + password API | `lib/data/auth_users_table_login.dart` |
| Login orchestration (748 vs JWT), Hive, employee match | `lib/state/auth_session_notifier.dart` |
| Session shape, `authorizationHeader`, Hive keys | `lib/state/auth_state.dart` |
| Cache invalidation on identity change | `lib/state/auth_invalidate_bridge.dart` |
| Menu RBAC (allowed modules by role) | `lib/state/module_permissions.dart` |
| Reachability ping (Token → projects `?size=1`; JWT → `user/account`) | `lib/data/baserow_connectivity.dart`, `lib/state/baserow_reachability_notifier.dart` |
| Dio + auth interceptor | `lib/data/baserow_client.dart` |
| Gate shell / drop forbidden module | `lib/shell/app_shell.dart` |
| Menu items + sign out (JWT + authUsersTable) | `lib/shell/global_nav_bar.dart` |
| Connectivity dot | `lib/shell/info_bar.dart` |
| App shell vs login | `lib/app.dart` |
| Login UI + copy (401 / token hints) | `lib/features/auth/login_page.dart` |
| Table / field name constants for 748 | `lib/core/constants.dart` (`authUsersTableId`, `authUsers*FieldName`) |
| Test auth bypass | `test/auth_test_bypass.dart` |
| Ops + schema notes | `BASEROW_SCHEMA.md` (ERP auth section), `APP_BIBLE.md` §7 |

**Import gotcha:** `login_page.dart` lives under `lib/features/auth/` — use `../../core/...` and `../../state/...`, not `../core/...`.

---

## RBAC (permissions) — how it works

- **Server truth:** Baserow token/JWT + table permissions decide what APIs succeed.
- **App UX:** After login, **Employees (745)** is loaded and matched by **email** to set `employeeRole` from Baserow **`Role`** (single select text).
- **`allowedModules` in `lib/state/module_permissions.dart`:**
  - **Office Admin / Project Manager:** all `AppModule`s.
  - **Foreman:** most modules, **not** Users.
  - **Journeyman / Apprentice / Construction Worker:** All Projects, timekeeping, time cards, calendar only.
  - **Empty role or “Linked user …”:** all modules (avoid lockout until HR email is fixed).
  - **Other role strings:** all modules (default).
- **Not done:** Data-driven rules from **Roles table 767** (`Permissions` long text) — still string match only.
- **Elsewhere:** `AppConstants.isDailyTimeSheetForemanRole` for timekeeping UI (foreman-type roles for daily sheets).

---

## Security / ops notes

- A **database token value** was restored as **compile-time default** in `baserow_env.dart` (sourced from a prior web build artifact during that session). **Treat as secret** — rotate in Baserow if the repo or binaries are shared; prefer `--dart-define` for CI/production if you split flavors later.
- **Web:** `String.fromEnvironment` is compile-time — changing defines requires **rebuild / restart** `flutter run`, not just hot reload for env.

---

## Where we left off

- **748 login** should work against current Baserow using **`password-authentication`**.
- **Permissions** model documented for the user (two layers; menu by Employee role).
- **No open bug** was filed in the last messages after the URL fix; next run should be verified on real sign-in and menu visibility per role.

---

## Sensible next steps (future work)

1. **JWT refresh** on 401 for long-lived JWT sessions (if JWT-only flavor is used again).
2. **Table 767** — parse or map `Permissions` to `AppModule` / feature flags instead of hard-coded role names.
3. **Gates inside features** — same RBAC (or finer) on destructive actions (second line of defense; Baserow still enforces).
4. **Secrets hygiene** — remove embedded default token to gitignored `dart_defines.json` + `--dart-define-from-file`, or flavor-specific entrypoints.
5. **`flutter_secure_storage`** (or web equivalent) for JWT / session if policy requires.
6. **E2E test** with mocked Baserow password-authentication response shape `{ is_correct }`.

---

## Quick glossary

- **748** — Auth Users (email, active, password field).
- **745** — Employees; **`Email`** must match signed-in user for RBAC role.
- **`AuthKind.authUsersTable`** — logged in via 748 + DB token session (no workspace JWT stored).
- **`AuthKind.jwt`** — workspace JWT session.

---

*Generated from project chat context — adjust dates and “where we left off” as the codebase evolves.*
