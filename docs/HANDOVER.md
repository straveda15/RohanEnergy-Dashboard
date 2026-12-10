# Handover: how to continue this project in a new session

Read this first, then `phases.md` (plan + status), `TEST-ACCOUNTS.md` (every dev login and which to use), `api-contract.md` (every endpoint the app uses), `regression-checklist.md` (what to re-run), `security-findings.md`.
State on 10 Dec 2026: phases 0-10 done (9 approved 9 Dec; 10 awaiting the user's approval), goal = **all web features**, next = Phase 11 (Data Entry and the Admin tab). Push notifications moved to Phase 12 (user's decision, 4 Dec 2026).

## 1. Working rules (from the user's brief and later decisions)
- Phase by phase; each phase ends with exit-test results + actionables, and waits for the user's approval. "Implement next phase" = the next number, never skip.
- **The server is the source of truth.** Never reimplement pricing, FOC, minimums, carton maths or permissions in Dart. When the app needs a figure or a permission, add an additive server endpoint / field (examples below: `quote`, `can`, `pages`).
- Backend changes are **additive** (new actions / fields / files; nothing renamed or removed). The web must behave exactly as before; re-test it for every role after each backend change (contract check cookie mode).
- Never test against production. No secrets in git. Ask before destructive actions or behaviour-changing PHP edits.
- The user is strong in Flutter / REST, not PHP: explain PHP changes in plain terms.
- Real-phone testing: all of it in Phase 12; phases 5-11 exit on the iOS simulator + Android emulator.
- Keep `docs/phases.md` updated at the end of every phase (status, checklist, % done). Update `regression-checklist.md` and `api-contract.md` too.
- Commit after each completed step from the project root (message ending with the Co-Authored-By line the system gives). Since 7 Dec 2026 `app/`, `main/` and `docs/` are **one repo** (`origin` = github.com/straveda15/RohanEnergy-Dashboard, branch `main`). The remote is **public by the user's choice**: do not suggest making it private; before a push, check that no client data (officer e-mails in `main/site/orders.php`, `main/site/mis-data/seed.json`) or vulnerability write-ups go out. Push only when the user asks.

## 2. Where things are
| Path | What | Git |
|---|---|---|
| `main/` | the PHP portal (kit UPDATE 24) + `dev/mac/*` scripts + `tools/contract_check` + `db/migrations` | root repo |
| `main/site/app-auth.php`, `app.php` | the app's token sign-in (new files) | |
| `app/` | Flutter app (package `portal`, bundle `com.rohanenergy.portal`, flavors dev/staging/prod) | root repo |
| `docs/` | these documents | root repo (`TEST-ACCOUNTS.md` is gitignored) |

## 3. Running things
```bash
main/dev/mac/start.sh            # MySQL 8.0 (3307) + PHP 8.2 (8100); --lan for a real phone; stop.sh; reset.sh (wipes dev data, removes test orders/fixtures)
cd main && SA_PASS=... dart run tools/contract_check/bin/contract_check.dart --fixtures --write --e2e   # ~14k checks, all roles, cookie + token, probes, e2e
python3 main/tools/sheet_compare/run.py; python3 main/tools/sheet_compare/ro_compare.py   # macOS: uploads read and RO Report made as the web does (after changes to app-sheet / app-report / orders.js / SheetJS)
python3 main/tools/doc_compare/run.py --real   # macOS: server Sales Order / Tax Invoice = the web's (after ANY change to salesorder.js / jsPDF / qrcode.js / app-docs*.php)
cd main/tools/admin_compare && python3 users_compare.py   # macOS: Phase 9 (after changes to app-users.php / orders.js user or outlet code); makes and removes 110 temporary outlet profiles
cd main && dart run tools/contract_check/bin/contract_check.dart --fixtures --admin fx_rsuper:Fixture#2026 --e2e-only phase9   # --admin replaces superadmin (its password was changed by hand on 8 Dec); --e2e-only runs only the named e2e parts (phase8 e2e changes live settings)
cd main/tools/admin_compare && SA_PASS=... python3 dash_compare.py && python3 mis_compare.py   # macOS: Phase 10 (after changes to app-dash.php / app-mis.php / index.html dashboard code / dash-reports.js / mis.js)
cd main/tools/admin_compare && python3 correct_compare.py --cases 12 [--stock] && python3 misc_compare.py && python3 sheets_compare.py   # macOS: Phase 8 (after changes to app-orders.php / app-sheet.php / orders.js); the real web page in WebKit (webrun.swift, built into .build/)
cd app && flutter analyze && flutter test                                                  # 97 unit/widget tests
cd app && flutter test integration_test/<auth_flow|order_flow|lifecycle|files_flow|documents_flow|phase7_flow|phase8_flow|phase9_flow|phase10_flow>_test.dart --flavor dev -d <device> --dart-define=SA_PASS=...
#   SA_PASS = the superadmin password (in TEST-ACCOUNTS.md, never in git); the contract check and the Python tools read it from the environment
#   iOS simulator: 92655392-01BE-43D5-9D8B-74D7C9C01B99 (iPhone 18 Pro)   Android emulator: emulator-5554
#   When those run the user's own `flutter run`: iPhone 17 C2A505A3-ED39-45EA-BB1D-A2F97E3D9B75, and AVD Phase9_Test on port 5556
#   (~/Library/Android/sdk/emulator/emulator -avd Phase9_Test -port 5556 -no-window -no-snapshot; a second instance of the same AVD is refused)
cd app && flutter run --flavor dev  # integration tests uninstall the app: reinstall after them for the user
```
Logs: `main/logs/php_errors.log` (PHP fatals show as a blank 500), `main/logs/mysqld.log`.

## 4. Test accounts (dev only)
Seed logins (README.txt) all have default passwords -> the app forces a password change (API calls work without it).
Fixtures made by `contract_check --fixtures` (password `Fixture#2026` unless noted; no forced change):
| Login | Tab | Role | Note |
|---|---|---|---|
| `fx_rohan_ro` | rohan | Rohan Regional Officer under `rohan_c1`, BHOPAL RET RO / BHOPAL RETAIL SA | places orders for SAP `41000048` |
| `fx_hsuper` | hpcl | HPCL Super Admin | decides fx_rohan_ro's orders |
| `41000048` | sap | outlet login | |
| `41000049` / `fxruleoutlet_123` | sap | outlet on the rule password | tests the forced change; tests put the password back |
| `fx_rsuper` | rohan | Rohan Energy Super Admin (no forced change) | Phase 9 tests; contract check `--admin fx_rsuper:Fixture#2026` |
The user was offered fixtures for Rohan Super Admin, Rohan Zone Officer, HPCL Zone Officer, HPCL Regional Officer (no answer yet). Returns are decided by the Rohan super admin (`superadmin`). Its password was changed by hand on 8 Dec 2026; on 9 Dec the user gave the new one (in `TEST-ACCOUNTS.md` only). **Never write it into a tracked file**: tests and tools read `SA_PASS` (`--dart-define=SA_PASS=...` for integration tests, the environment for the contract check and the Python tools; without it they fall back to the kit's old password).

## 5. Backend additions so far (all additive)
- `app-auth.php`: a bearer token fills the PHP session of that request in memory (custom session handler); no token = nothing happens (web). Tokens hashed (SHA-256); access 1 h, refresh 30 d with rotation and reuse detection; a password-fingerprint change or deleted account revokes; `auth.php logout` with a bearer revokes. Fallback header `X-App-Authorization`; `.htaccess` passes `Authorization`.
- `app.php`: `token_issue` (from a fresh cookie sign-in: the password check stays in auth.php), `token_refresh`, `token_revoke`, `app_version` (`APP_VERSION_INFO` in the file), `device_register` / `device_unregister` (stored only; sending = Phase 6).
- `auth.php check`: `pages` (`appPages()` in app-auth.php copies the web's tab rules from index.html + orders.js) and `must_change_password` (set at login by `appIsDefaultPassword`).
- `orders.php`: `quote` (server works out a New Order form; also takes `{item, ea}` and returns qty in the product's unit), `client_ref` on `save` (table `portal_order_refs`), `ordCaps()` -> `can` flags on every order (edit, correct, submit, delete, decide, pay_confirm, pay_reject, upload_receipt, upload_pod, upload_invoice, return_request), list paging `limit/offset/has_more`.
- `orders.php` `doc_pdf` (Phase 6): the Sales Order / Tax Invoice PDF, drawn by `app-docs.php` (port of `salesorder.js` + jsPDF 2.5.1 subset, fonts in `app-docs-fonts.php`, QR in `app-docs-qr.php`); `can.sales_order` / `can.tax_invoice`. Optional `APP_PUBLIC_URL` in config.php for the QR link.
- Phase 7: `sap_import` takes the file (read by `app-sheet.php` = SheetJS + sapuRead copy) and returns `rows` in preview; `ro_report&view=1` (filters / totals of the web, `app-report.php`); `ro_report_xlsx`. `app-js.php` = shared JavaScript-behaviour helpers.
- Phase 8 (`app-orders.php`, the copies of the web's form code; see api-contract 6.6e): `quote` for the Super Admin's corrections; `get&figures=1`; `can.edit_invoice`, `invoice_form`, `edit_invoice` with the whole `form`; `meta.app_caps`, `prices_form`, `set_prices` with `dlp`; `min_hint`; `foc_page`, `foc_view`, `foc_read`, `foc_template`; `bulk` with a file (read like bulkRead), display texts and `client_ref` (table `portal_bulk_refs`). `app-js.php` gained JavaScript `parseFloat` / `parseInt` / `Number` / en-IN `toLocaleString`; `app-report.php`'s writer `book()` is public and writes formula cells.
- Phase 9 (`app-users.php`; see api-contract 6.6f): `users_view`, `user_form`, `officer_read` / `officer_import` / `officer_logins_xlsx`, `outlet_view` / `outlet_hint` / `outlet_read` / `outlet_logins_xlsx`; accounts change through the web's own auth.php actions. `auth.php list_users` loop moved into `listUsersOf()` (same answer). `app-auth.php`: a Rohan Super Admin renaming itself keeps this app sign-in.
- Phase 10 (`app-dash.php`, `app-mis.php`; see api-contract 6.6g): `api.php` dash_view / dash_sig / raw_view / outlet_dive / dash_csv / dash_report / exec_html (the Dashboard and Raw Data worked out on the server from what `sales` gives the user: `salesPayload()`, which `sales` now also uses, same answer); `orders.php dash_pending_xlsx`; `mis.php read_upload` (the MIS Excel read as mis.js reads it; nothing saved). The rest of MIS uses mis.php as it is.
- Dev only: `APP_TEST_HOOKS` in dev config.php (short token TTL for tests). Never on live.
- Tables (auto-created): `portal_app_tokens`, `portal_app_devices`, `portal_order_refs`, `portal_bulk_refs`; SQL also in `main/db/migrations/`.

## 6. Gotchas we hit (do not repeat)
- **Kit PHP files use CRLF.** Edit them with Python `open(p, newline='')` and `\r\n`, or the diff becomes the whole file. New files may be LF.
- **PHP `const` is not hoisted:** a const placed below the router in orders.php is undefined when actions run (blank 500). Put consts at the top.
- `orders.php` HPCL super admin has an allow-list of actions near the router: add new actions there when hsuper may use them.
- MySQL 8.0 on macOS: undo files after `--initialize` break the first start; `setup.sh` deletes them. A runaway mysqld once wrote an 8 GB log: kill stray mysqld before deleting `.devdb`.
- Riverpod 3: providers retry by themselves -> the app uses `ProviderScope(retry: noRetry)`; `Override` comes from `package:flutter_riverpod/misc.dart`; family notifiers take the arg in the constructor.
- go_router: re-checking routes on every session refresh raced with screens popping themselves -> the router listens to a routing key only (`router.dart _routingKey`).
- Integration tests: route transitions and moving lists ignore taps -> wait until the old screen is gone (`pumpUntil(..., gone:)`) and use `show()` (scroll, `ensureVisible`, pump ~0.8 s) before tapping; lazily built list items need scrolling; check state through the `ProviderContainer` when a widget may be off screen.
- `image_picker` exports its own `PickedFile`: import it with `hide PickedFile`. file_picker 13: `FilePicker.pickFile(type: FileType.custom, allowedExtensions: ...)`.
- **app-docs.php must stay a faithful copy of salesorder.js.** JavaScript semantics matter: `toFixed` rounds exact halves up (PHP `sprintf` rounds them to even), `toLocaleString` rounds the shortest digits, the string "0" is truthy, jsPDF writes numbers with 16 decimals, `getTextWidth` uses kerning but `align:'right'` does not. `AppJs` holds these; doc_compare catches any slip.
- **The copies of browser code (app-docs, app-sheet, app-report) must follow the web.** Their compare tools cut the web's functions out of orders.js at run time, so a web change shows up as a difference.
- The app's router sends a signed-in user home only from the sign-in-type screens (`_outside` in router.dart); new routes need no allow-listing.
- Seed accounts (rohan_c1 ...) get a forced password change in the app: integration tests change it and put the seed password back in `finally` (phase7_flow).
- osascript (JavaScriptCore) runs jsPDF with small stubs (atob/btoa, navigator, document.baseURI): `tools/doc_compare/web_pdf.js`.
- The app's `LiveUpdates` ticks every 10 s inside every widget / integration test: tests must not count requests across 10 s boundaries; integration taps need the target wholly in view (`ensureVisible` after `scrollUntilVisible`).
- Test orders accumulate in the dev DB (pending / approved ones cannot be deleted); `reset.sh` clears them. Contract checks must not assume "no files / no orders".
- **The web posts the action in the JSON body** (`omPost`: `fetch('orders.php', {body: {action, ...}})`), not in the URL: a test that intercepts the web's requests must look at the body (Phase 8: a first run let two real saves through; only dev test orders).
- **Copy the web's DOM quirks only where the app can produce the input.** The web's price / minimum boxes are `type=number` (the browser blanks what is not a number: the app sends `numberBoxValue()`); its quantity / FOC boxes strip non-digits after its own handler ran (the app's boxes take digits only). The FOC note of the correction form uses the GST % as the rows were last drawn (`gst0`), copied.
- webrun (WebKit) runs the real page: buttons are delegated `data-act` clicks; `XLSX.writeFile` must be patched after loading `xlsx.mini.min.js` yourself; restore any setting a run changes (`correct_compare --stock` and `misc_compare` do).
- The order page is a lazily built list: integration tests scroll to the review card, then fling back up before tapping the actions at the top.
- Phase 9: the web's officer import fires a check per change; when two answers race the web can show the older one. The app shows only the newest check (sequence number), and users_compare applies one change at a time.
- A dialog that owns a TextEditingController must dispose it in its own State (a StatefulWidget dialog), not right after `showDialog` returns: the closing animation still draws the box (found by phase9_flow).
- Users & Zones: the zone cards near the top have their own lists; an integration test's drag that starts on them scrolls the card, not the page. phase9_flow drags from near the bottom of the page.
- **MIS in integration tests: tick and delete only after the totals line shows the search's own totals, and check the confirm window's count.** On 10 Dec a test ticked "select all" before its search had loaded and deleted a page of 100 dev rows (98 order rows were put back from the MySQL binlog, `main/.devdb/binlog.*`: the web hides order rows with `gone = 1`, other rows are really deleted). The web keeps ticks across pages and filters too (by design); the confirm window shows the count.
- Phase 10 integration tests: a widget in a list just below the screen is built but "offstage": finders skip it unless `skipOffstage: false`. Typing right after a window closes can go nowhere: tap the box first, then check the text arrived.
- Phase 10: the Dashboard's last card has a table that scrolls by itself; dragging over it scrolls the table, not the page. phase10_flow scrolls down with drags from the top and goes back up with `jumpTo(0)` (a drag past the top bounces on iOS and can start a pull-to-refresh, after which the MIS search box was not found).
- `ensureVisible` on a button inside a bottom sheet or dialog can hang the test: phase10_flow's `tap(..., scroll: false)` for those.
- The `pdf` package's built-in Helvetica has Latin-1 only: `dash_exports.dart` `_t` maps —, –, •, ₹, ▲ / ▼, curly quotes and … (else the PDF throws or shows boxes). The "Helvetica has no Unicode support" line in debug logs is printed whenever the built-in font is used at all: not an error.
- Do not use `Printing.convertHtml` (HTML -> PDF through a WebView): it never finished on the Android emulator and `printing` deprecates it. The Executive Summary PDF is drawn with the `pdf` package from `exec_html`'s `parts` (`executivePdf`).
- A border with a radius must have one colour on every side (Flutter asserts): the metric tiles use a uniform border + a 3 px colour bar.
- The bottom bar shows the first 4 built pages in the server's order: with Dashboard / Raw Data built, Dashboard is the first tab for everyone who has it, and pages like Approvals moved into More. The More tab shows the sum of the badges of its pages; each item in More shows its own.
- Integration tests uninstall / replace the app on the device: when the user is running the app on the usual simulators, use other devices (see section 3).
- Integration tests that place an order the signed-in user decides: the 10 s check's "N new orders are waiting" notice can sit over a button at the bottom (the tap then misses). phase8_flow sets `pollIntervalProvider` to null and clears notices before each tap; close the keyboard too (`FocusManager.instance.primaryFocus?.unfocus()`).

## 7. App structure (Flutter)
- `lib/core`: `config/flavor.dart` (API base per flavor; dev: 10.0.2.2 Android / localhost iOS; `--dart-define=API_BASE=` for a real phone), `network/api_client.dart` (bearer + csrf, single-flight refresh on `token_expired`, any other 401 ends the session; JSON, multipart `upload`, `download`), `storage/token_store.dart` (Keychain / Keystore), `widgets/common.dart`, `util/format.dart` (en-IN display only), `providers.dart`.
- `lib/features/auth`: sign-in, session controller (update gate -> stored token -> `check`), forced / voluntary password change, splash.
- `lib/features/shell`: `page_registry.dart` (every web page, its phase, `built` flag, short label; `menuOf()` = bottom bar of built pages + More), `home_shell.dart` (`pageBody()` maps page id -> screen).
- `lib/features/orders`: models (freezed), repository, New Order (controller with quote debounce, `prepare` -> confirm -> `commit` with client_ref), lists (paged, filters), order page (actions from `can` only), returns page.
- `lib/features/files`: upload checks (`upload_prep.dart`), file source (camera / photo / file; fake in tests), Files section (open, upload with retry), `documents_section.dart` (Documents card, `DocumentScreen` route `/order/:id/doc/:doc`, `docActionsProvider` = viewer (printing PdfPreview) / share / save, fake in tests).
- Phase 7: `lib/core/util/json.dart` (`J`, typed reads of server JSON for the wide answers), `features/sap` (page, form, upload + review), `features/changelog`, `features/reports` (RO Report + officer screen), `features/people` (profile, superiors, my officers), `features/files/file_actions.dart` (Open / Share / Save of any download, share_plus).
- Phase 8: `features/admin`: `admin_data.dart` (AdminRepository), `correct_order.dart` + `correct_order_screen.dart` (route `/order/:id/correct`; the texts of the boxes, `sync` = the box typed in last, the server fills the others), `invoice_edit_screen.dart` (`/order/:id/invoice`), `prices.dart` (PricesEditor + `/prices`), `inventory_page.dart`, `foc_page.dart`, `perms_page.dart`, `bulk_screen.dart` (`/bulk`), `admin_widgets.dart` (SyncField: a box the server may fill in, unless it is being typed in). The order page shows `figures` (and the review table); `ApiClient.download` takes a POST body.
- Phase 9: `features/users`: `users_data.dart` (UsersRepository; the web's form steps: zone / state pickers, `zoneBody`, `statesPicked`, `pagesPicked`, OutletTotals), `users_page.dart` (Users & Zones, Regional Officers), `user_forms.dart` (`/users/zo`, `/users/ro`, `/users/sa`, query `u` = edit, `parent`), `officer_import.dart` (`/users/import`), `users_widgets.dart` (pickers, password line, tiles, reset / remove); `features/outlets`: `outlets_page.dart`, `outlet_import.dart` (`/outlets/import`). Screens pushed with `context.push<bool>` return true when something changed (the page reloads).
- Phase 10: `features/dash`: `dash_data.dart` (DashFilters, DashRepository, `dashViewProvider`, `rawViewProvider` / RawState: sort, dir, limit 300 + "Show more"; `htmlToPdfProvider`), `dash_widgets.dart` (tiles, fl_chart charts, heatmap, RawTable), `dash_page.dart` (DashboardPage, RawDataPage, filter bar, export menu, activity, outlet details; the 60 s `dash_sig` check), `dash_exports.dart` (Excel / CSV downloads; Dashboard, Executive Summary (`exec_html` parts) and Raw Data PDFs made on the phone with the `pdf` package); `features/mis`: `mis_data.dart` (MisQuery, MisRepository, formats), `mis_page.dart` (four sheets, filters, pager, edit fields / add / delete / select all, the 20 s `ver` check), `mis_upload.dart` (read_upload -> import window -> import).
- `lib/features/shell/live_updates.dart`: the web's 10 s check (foreground only, at once on resume): invalidates `ordersMetaProvider`, bumps `pollTickProvider` (pages listen and reload quietly), "N new orders waiting" via `rootMessengerKey`; `pollIntervalProvider` null = off.
- To build a new page: add its screen, set `built: true` in the registry, map it in `pageBody()`, add tests (unit/widget with `test/support/fake_portal.dart`; integration against the dev backend), extend the contract check for any new endpoint (shape, per-role probes, web-way = app-way).

## 8. Web features still to port (inventory, 3 Dec 2026)
Web code: `main/site/index.html` (3,623 lines: Dashboard, Raw Data, Data Entry, Admin), `orders.js` (3,986: order pages, SAP, users, outlets, FOC, inventory, permissions, RO report), `mis.js`, `dash-reports.js` (Excel reports), `salesorder.js` + jsPDF (Sales Order PDF), `invoice.html` + `qrcode.js` (Tax Invoice), `xlsx.mini.min.js` (Excel in the browser).
- `api.php` (Data Entry / Admin tab: Phase 11): add, update, delete, import, ro_lookup, ref_lists, add_pending, list_pending, my_pending, approve, reject, edit_pending, delete_pending, pending_count, save_note, get_targets, save_target. Errors are `{error}` without `ok`. (Done in Phase 10: sales via the server views, audit_log.)
- (Done in Phase 10) `mis.php`: get, ver, download, outlet, save_row, delete_row, delete_rows, import.
- (Done in Phase 9) `auth.php` admin: list_users, list_sales_areas, update_user_access, update_user_password, update_contact, add_user, add_regional_officer, update_regional_officer, delete_user, add_super_admin, update_super_admin, import_officers, convert_to_sales_areas, outlet_list / lookup / add / update / delete / import. **These have no CSRF check (security finding #3).**
- `orders.php` not yet in the app: sap_list (used read-only), sap_save, sap_history, sap_import, ro_report, bulk, bulk_template, set_min_order, set_perms, set_prices, set_stock, add_product, delete_product, save_foc_list, edit_invoice, change_log, outlet_officers, profile, superiors, public_invoice; the super admin's review edits (save with rates / FOC on others' orders: `can.correct`).
- Browser-only work that needs a decision per phase (server endpoint vs Dart): Sales Order / Tax Invoice PDFs, Excel imports (the browser parses and sends rows), Excel / CSV / PDF exports, dashboard figures (the browser aggregates every raw sales row).

## 9. Open items with the user
Phase 10 approval; MIS ticks that survive a new search (keep as the web, or clear on both: phases.md open item 7); Firebase project + Apple push key (Phase 12); extra fixtures; early order-flow pilot (yes/no); staging copy on cPanel (verify the Authorization header); deploy decision; security fixes (`security-findings.md`).
