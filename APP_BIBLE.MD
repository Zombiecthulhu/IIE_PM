# Electrical ERP: The Project Bible (Layout-First Edition)

## 1. Core Vision & UI Flow

This app is a professional utility for electrical contractors. It must prioritize high-density data and clear navigation.

- **Flow:** Dashboard → Select Project (top nav) → Project Page (left sidebar).
- **Platforms:** Web and mobile (responsive).

## 2. Global Layout Standards (The Shell)

Persistent **double header** that never disappears.

### A. Global Navigation Bar (top)

- **Left:** Company logo (IIE) + **Select Project** (modal search/list from Baserow) + **Menu** (non-project modules).
- **Center:** User chip / display name (account menu when signed in).
- **Right:** **Live date/time** (`lib/shell/live_clock.dart`); compact single-line on narrow widths.
- **Implementation:** `lib/shell/global_nav_bar.dart` — three-zone `Row` (left cluster, `Expanded` + centered user, fixed-width clock column). Nav chrome uses `AppTheme.navBarBackground` / `navBarBorder` from the active palette.

### B. Info Bar (sub-header)

- **Left:** Home (+ project drawer on narrow layouts) + page title (Dashboard, module name, or job · tab).
- **Center:** Company name — **Inman Industrial Electric** (`AppConstants.companyName`), centered via `Stack` + horizontal padding.
- **Right:** Baserow connectivity dot + **Settings** gear (opens Settings module if RBAC allows).
- **Implementation:** `lib/shell/info_bar.dart` — theme-aware colors (`Theme.of(context).colorScheme`).

**Phone breakpoints** (`lib/core/layout_breakpoints.dart`): `isPhone` (&lt;600), `useCompactShell` (&lt;900), `useFolderPanel` (&lt;720). Company name hidden on phone info bar; compact global nav (icon-only Menu).

## 3. Project Page Layout

When a project is selected → **Project Workspace**.

- **Left sidebar:** Summary, Details, Documents, Time, Files & Photos, Contacts, Schedule, Reports, Financial, Schedule of Values.
- **Main:** Active tab content (`lib/features/project/`).

## 4. Tech Stack & State Management

- **Framework:** Flutter (stable).
- **Database:** Baserow (self-hosted) via REST.
- **State:** Riverpod.
- **Networking:** Dio (`lib/data/baserow_client.dart`).
- **Persistence:** Hive (`settings` box for UI prefs, weather cities, auth flags).

## 5. Visual Standards

- **Default theme:** Professional industrial — navy primary, orange accent, light gray ERP background.
- **User-selectable:** Light / Dark / System + palettes **Industrial**, **Slate**, **Ocean** (Settings → Appearance). Persisted in Hive key `ui.theme.v1` via `appThemeSettingsProvider` (`lib/state/app_theme_settings_provider.dart`, `lib/core/theme/theme_preferences.dart`). `MaterialApp` in `lib/app.dart` sets `theme`, `darkTheme`, `themeMode`.
- **Density:** Compact default; optional comfortable layout (`appLayoutDensityProvider`).

## 6. Development Best Practices

- **Modularity:** Each sidebar/module in `lib/features/`.
- **RBAC:** Menu/sidebar visibility from **Employees (745)** by email; Baserow still governs writes.
- **Errors:** Graceful handling when Baserow / Cloudflare is unreachable.
- **File length:** Prefer &lt; 300 lines per file.

## 7. Authentication and API Reachability

When `BASEROW_DATABASE_TOKEN` is set at **build time** (`--dart-define` or Vercel env → `tool/vercel_build.sh`), sign-in uses **Auth Users (table 748)** email/password; Baserow verifies via `POST /api/database/fields/password-authentication/` (Password field must allow API endpoint authentication). API calls use `Authorization: Token …`. Without that define, sign-in uses **workspace JWT** (`Authorization: JWT …`).

- **API base:** `BaserowEnv.apiBaseUrl` in `lib/core/baserow_env.dart`. Default `https://iie.inman-electric.com/api/`. **`BASEROW_BASE_URL` must include `/api/`** (or be origin-only — code normalizes empty path to `{origin}/api/`). Wrong base (`https://host/` without `/api/`) causes redirects and browser CORS preflight failures.
- **Reachability:** Info-bar dot (`baserowReachabilityProvider`).
- **Security note:** A default database token may still be compiled into `baserow_env.dart`; prefer Vercel/env defines for production and rotate if the repo was public.

## 8. Agent Handoff — Recent Work (May 2026)

Short summary for the next agent; details in git history and `chat summaries/` if present.

### UI / settings (done)

- Shell alignment per user request: user **center** top bar, clock **far right**; company name **center** info bar, settings **far right**.
- **Themes:** Settings → Appearance — Light, Dark, System; color palettes Industrial / Slate / Ocean; comfortable layout unchanged.
- Key files: `global_nav_bar.dart`, `info_bar.dart`, `live_clock.dart`, `settings_page.dart`, `app_theme.dart`, `theme_preferences.dart`, `app_theme_settings_provider.dart`.

### GitHub + Vercel (done)

- Repo initialized on **`main`**; remote is user’s GitHub (not placeholder `YOUR_USER`).
- **`vercel.json`:** `bash tool/vercel_build.sh` → output `build/web`; SPA rewrite to `index.html`.
- **`tool/vercel_build.sh`:** shallow Flutter stable on Linux builder, `flutter build web --release`, optional `BASEROW_DATABASE_TOKEN` / `BASEROW_BASE_URL` from Vercel env as `--dart-define`.
- **`.gitignore`:** `.env`, `.env.*`, `.cache/`.

### Vercel / browser issues (ops — not all fixed in code)

| Symptom | Likely cause | Action |
|--------|----------------|--------|
| `manifest.json` **401** on `*-projects.vercel.app` | Vercel **Deployment Protection** on preview deployments | Project → Settings → Deployment Protection; relax for previews or use production URL |
| CORS “Redirect is not allowed for a preflight request” | `BASEROW_BASE_URL` missing `/api/` | Set `https://iie.inman-electric.com/api/` in Vercel; redeploy. Code normalizes origin-only URLs. |
| `password-authentication` **401** | Wrong/missing **database token** or field not enabled | Set `BASEROW_DATABASE_TOKEN` in Vercel; redeploy; verify Baserow token + Password field API auth |

### Tests

- `test/widget_test.dart` updated (dropped obsolete “My To-Do” assertion; extra `pump` for async timers). Full `flutter test` was green after shell/theme changes.

### Suggested next steps (if user continues deploy)

1. Confirm Vercel env vars and **redeploy** after any define change.
2. Optionally remove embedded default token from `baserow_env.dart` and require env-only in CI/production.
3. If browser calls still fail from `*.vercel.app`, confirm Baserow/CORS allows that origin (server-side), not only Cloudflare allowlist for server-to-server.

## 9. v1.1.0 — Mobile, folders, uploads (June 2026)

- **Version:** `1.1.0+2` in `pubspec.yaml` / `AppConstants.appVersion`.
- **Folders (783):** CRUD in `document_folders_repository.dart`; expand/collapse tree + context menus in `folder_tree_nav.dart`; shared `project_folder_panel.dart`; edit/reparent/delete sheets in `document_folder_sheet.dart`.
- **Uploads:** `document_upload_dialog.dart`, `folder_drop_zone.dart` (`desktop_drop` on web); Documents + Files & Photos tabs.
- **Mobile:** Full-app `LayoutBuilder` pass — shell, project tabs, module pages.
- **Production URL:** `https://login.inman-electric.com` (Cloudflare Access + Vercel).

## 10. v1.3.0 — Time system overhaul, kiosk, change orders, reports (June 2026)

- **Version:** `1.3.0+3` in `pubspec.yaml` / `AppConstants.appVersion`. (The interim "v1.2" field-tools/weather/RBAC/mobile work shipped under build `+2` without a number bump; `1.3.0` re-aligns the displayed version with shipped state.)

### Timekeeping redesign
- **Kiosk mode** (`lib/features/modules/timekeeping/kiosk/`): fullscreen field clock — foreman PIN gate to enter/exit, select name → PIN → attestations → sign. Signature captured at **clock-out** (worker verifies in/out times first); live clock; alphabetical (last-name) picker; duplicate clock-in guard; loading state on the thanks screen.
- **Tabs** reordered to **Kiosk · Attendance · Timesheet · Time Reports** (`lib/state/timekeeping_permissions.dart`); "Time Cards" hidden from the global menu.
- **Attendance** (`manage_attendance_tab.dart`): foreman bulk grid for in/out/absent with clear-row + clear-sheet, 15-minute rounding.
- **Timesheet** (`timesheet_grid_page.dart`, `daily_time_sheet_tab.dart`): "Submitted by" forced to the signed-in user; searchable/active-default project picker (`SelectProjectDialog.pick`); draft vs submitted distinction + draft delete; duplicate-entry guards. **Drafts are no longer auto-saved** — sheets/lines are built in memory and only persisted on **Save draft / Submit**. New-sheet alerts: people still clocked in, or a sheet already submitted for the day.
- **Hours rules:** company default 10-hr day, time in 15-min increments, 30-min unpaid lunch deducted only when worked span > 6 h; incomplete (no sign-out) defaults to 0. Absent workers auto-seed onto the sheet marked absent.
- **Sorting:** entire time system sorts by **last name** (`compareEmployeesByLastName` in `field_sign_in_support.dart`).

### Reports
- **Time Reports tab** (`time_reports_tab.dart`) with **Daily** and **Weekly** sub-tabs.
  - Daily: view/print sign-in sheet and each foreman's daily time sheet (`time_reports_pdf.dart`).
  - Weekly: **per-person blocks** (name, classification = employee Role, week range) with `Job # | Notes | Mon–Sun | Total` grid, daily subtotals, week navigation. **Overtime** highlighted orange, **absences** shown as red `ABS`.
- **Sign-in sheet** (`field_sign_in_sheet_view.dart`): "ABSENT" rows shaded; signature falls back to "Entered by foreman/office"; robust base64/image decode; clock-out signature also written to the legacy `Signature` field for resilience.
- **PDF fonts:** shared Unicode theme `lib/core/pdf_theme.dart` (`pdfUnicodeTheme()`, Noto Sans) removes Helvetica "tofu" boxes for dashes/accents.

### Change Orders module
- Cross-project **Change Order Log** + per-project **Change Orders** tab (`lib/features/change_orders/`). Detailed line items (tables 793/794/795), per-project sequential numbering (`CO-001`), status workflow (Draft → Submitted → Approved/Rejected/Void) with append-only audit log, PDF export. RBAC: create/edit/approve gated to Office Admin / Project Manager; Foreman read-only.

### Baserow
- New/extended tables documented in `BASEROW_SCHEMA.md`: 788 gains `Sign out Signature` + `Absent`; attestation questions, time audit log, change-order tables.
