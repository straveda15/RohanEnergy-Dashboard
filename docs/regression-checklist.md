# Regression checklist

Re-run the earlier phases' rows after every phase, and the **Web** rows after every backend change. Mark each row with date, environment and result.

## Phase 0: environment and contract
| # | Test | How | Last result |
|---|---|---|---|
| 0.1 | Dev backend starts from scratch | `main/dev/mac/reset.sh`, then `start.sh`; open http://127.0.0.1:8100/index.html | PASS 2026-12-02 (mysql@8.0 + PHP 8.2, setup.sh from scratch; web UI in a browser still to eyeball) |
| 0.2 | Web: every seed login signs in and sees its tabs | README "TEST LOGINS" in the browser | PASS 2026-12-02 (server side + visual check in Safari by user) |
| 0.3 | Web: README test 2 (HPCL order → super admin approves → SO + Tax Invoice) | browser | not run |
| 0.4 | Contract check (read-only) | `cd main && dart run tools/contract_check/bin/contract_check.dart` | PASS 2026-12-02: 837 checks, 0 failed |
| 0.5 | Contract check (write flow) | `… contract_check.dart --write` | PASS 2026-12-02: 878 checks, 0 failed |
| 0.6 | Dev server refuses protected paths | `curl -i localhost:8100/mis-data/seed.json` → 403; `/pod-files/` → 403 | PASS (403 on mis-data, pod-files, config.php) |
| 0.7 | Blank app launches: Android emulator, iOS simulator, 1 real Android, 1 real iPhone, each flavor | `flutter run --flavor dev` | PARTIAL: dev flavor launched on Android emulator and iOS simulator; dev/staging/prod build on both platforms (prod release APK too); cleartext HTTP only in dev (Android manifest, iOS Info-dev.plist) verified 2026-12-02. Real devices deferred by user decision (do in Phase 5) |
| 0.8 | CI: analyse, test, build APK and iOS (no codesign) | CI run | PASS 2026-12-02 on GitHub Actions (Hollow3k/Rohan-energy-HPCL, private): analyse-test, build-android, build-ios |

## Phase 1: backend additions
| # | Test | How | Last result |
|---|---|---|---|
| 1.1 | Contract check, cookie mode (= the web's calls), all roles | `dart run tools/contract_check/bin/contract_check.dart --mode cookie --write` | PASS 2026-12-02: 923 checks, 0 failed |
| 1.2 | Contract check, cookie + token mode, all roles incl. fixtures (HPCL Super Admin, Regional Officer, 2 outlets) | `… --fixtures --write` | PASS 2026-12-02: 3476 checks, 0 failed |
| 1.3 | Pages per role equal the web's tabs | in 1.2 (`pages match the web`) | PASS (13 accounts, 8 roles) |
| 1.4 | Expired / revoked / unknown / reused tokens rejected; bad CSRF rejected in token mode | in 1.2 (token life cycle) | PASS |
| 1.5 | Password change: in app keeps device + signs out others; on web ends app sessions | in 1.2 (`--write --fixtures`) | PASS |
| 1.6 | No cookie set in token mode; web session unaffected by tokens | in 1.2 | PASS |
| 1.7 | Web portal in a browser, every role | Safari, README logins | pending (user) |
| 1.8 | Authorization header reaches PHP on the real host (Apache / cPanel) | staging: `curl -H "Authorization: Bearer x" …/orders.php?action=meta` → 401 `token_invalid` (not 401 "Not authenticated") | pending (needs staging) |

## Phase 2: app shell and sign-in
| # | Test | How | Last result |
|---|---|---|---|
| 2.1 | Unit / widget tests (fake portal: tokens, refresh, errors, gate, sign-in flows) | `cd app && flutter test` | PASS 2026-12-02: 23 tests |
| 2.2 | All 13 accounts sign in, server pages = web tabs, forced change shown for default passwords, reopen stays signed in, sign out forgets tokens | `flutter test integration_test/auth_flow_test.dart --flavor dev -d <device>` (backend running, fixtures made) | PASS 2026-12-02: 15 tests on iOS simulator and Android emulator |
| 2.3 | Sign-in error messages (wrong password, wrong tab, unknown SAP, empty) | in 2.2 | PASS |
| 2.4 | Forced password change, then voluntary change from Account | in 2.2 | PASS |
| 2.5 | Real process kill and reopen stays signed in | Android: `adb shell am force-stop`, relaunch | PASS 2026-12-02 |
| 2.6 | CI (analyse, test, Android + iOS builds) | GitHub Actions | PASS 2026-12-02 (run 46836829514) |

## Phase 3: order creation
| # | Test | How | Last result |
|---|---|---|---|
| 3.1 | quote = save for quantities around the FOC steps and cartons; amount = web formula (DLP x billed EA) | contract check `--write` | PASS 2026-12-02 |
| 3.2 | App order = web order, line by line | contract check `--write` (API) and `integration_test/order_flow_test.dart` (through the app's screens) | PASS (iOS + Android) |
| 3.3 | Double tap Submit makes one order | integration 3.2 + contract (same client_ref twice, two at once) + unit test (second commit while saving sends nothing) | PASS |
| 3.4 | Connection dropped after the server saved: app warns, retry makes no second order | integration (adapter drops the answer of the first save) + contract (socket cut before the answer) | PASS |
| 3.5 | Draft: reopen (5 L back in cartons), change, save (same order), delete | integration | PASS |
| 3.6 | Server field errors shown on the right line; submit refused before any request when the quote says so | unit / widget tests | PASS (30 tests) |
| 3.7 | Web portal New Order unchanged (no `client_ref` sent = same behaviour) | contract check cookie mode `--write` | PASS (6,379 checks in all) |
| 3.8 | CI (analyse, test, Android + iOS builds) | GitHub Actions | PASS 2026-12-02 (run 46847710249) |

Note: the submit tests leave a few pending orders (remarks `itest-...`) in the dev database; `main/dev/mac/reset.sh` clears them.

## Phase 4: order lifecycle
| # | Test | How | Last result |
|---|---|---|---|
| 4.1 | `can` flags on list / get; every false flag refused by the server (decide, edit, delete, submit, confirm payment), all roles | contract check `--write` | PASS 2026-12-02 |
| 4.2 | Paging = unpaged list order, all roles | contract check | PASS |
| 4.3 | Life cycle across roles (reject, edit & resubmit, approve, payment rejected, confirmed; outlet order approved by the super admin): web way = app way | contract check `--e2e` | PASS |
| 4.4 | The same life cycle through the app's screens = the web flow's end state; placer sees no approve / reject | `integration_test/lifecycle_test.dart` | PASS iOS + Android 2026-12-02 |
| 4.5 | Buttons follow the flags; reject needs a reason; approve sends the version seen; payment UTR / reason; paging; Approvals query | widget tests | PASS (36 tests) |
| 4.6 | CI (analyse, test, Android + iOS builds) | GitHub Actions | PASS 2026-12-02 (run 46857162234; the Android job was cancelled by GitHub the first time, passed on re-run) |

## Phase 5: files and returns (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 5.1 | Every forbidden upload (receipt / POD / invoice) and return request is refused, all roles | contract check `--write` | PASS 2026-12-02 |
| 5.2 | Server checks: fake PDF, .exe, > 10 MB, POD before receipt, second POD | contract check `--e2e` | PASS |
| 5.3 | Files byte for byte across sign-ins; life cycle to delivered + returned, web way = app way | contract check `--e2e` | PASS |
| 5.4 | App checks: big photo shrunk, POD photo -> PDF, wrong type, renamed file, oversize, unreadable photo | unit tests | PASS (7) |
| 5.5 | Files section follows the flags; denied camera; wrong file; connection lost before / after; Open gets the server's bytes; return decide | widget tests | PASS |
| 5.6 | Real backend: 4000x3000 photo (answer lost -> no 2nd upload), web = app bytes both ways, payment, POD photo as PDF (connection lost -> Try again), return | `integration_test/files_flow_test.dart` | PASS iOS + Android 2026-12-02 |
| 5.7 | CI (analyse, test, Android + iOS builds; actions v5) | GitHub Actions | PASS 2026-12-02 (run 46881751959) |

## Phase 6: documents and live badges (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 6.1 | Server PDF = web PDF (salesorder.js + jsPDF in JavaScriptCore): 1,000 random orders over every branch + every dev order, both documents, uncompressed byte for byte and compressed after unpacking; file names | `python3 main/tools/doc_compare/run.py --real --synthetic 1000 --seed 99` | PASS 2026-12-03 (2,076 identical, 0 different) |
| 6.2 | Rendered pixel for pixel the same (PDFKit, 2x) | scratch renderer, 6 documents | PASS 2026-12-03 |
| 6.3 | doc_pdf follows can.sales_order / can.tax_invoice for every role; not approved -> 409; app's doc_pdf = the web's own PDF from the same `get` (token mode) | contract check (all roles, both modes) | PASS 2026-12-03 (11,576 checks) |
| 6.4 | Permissions: HPCL Tax Invoice hidden -> HPCL gets the Sales Order only; Tax Invoice uploaded (manual) -> no generated invoice, Sales Order = web | contract check `--e2e` (switches put back) | PASS 2026-12-03 |
| 6.5 | Documents card follows the flags; View / Share / Save get the server's bytes and name; refusal shows the server's words + Try again; badges incl. My Orders follow meta every 10 s; "N new orders waiting"; nothing in the background, check on return | widget tests | PASS (55 tests) |
| 6.6 | Real backend: order approved on the web while its page is open -> the page and the My Orders badge follow by themselves; Sales Order + Tax Invoice drawn by the phone's PDF engine; app bytes = server; Share / Save hand over that file | `integration_test/documents_flow_test.dart` | PASS iOS + Android 2026-12-03 |
| 6.7 | Phases 2-5 integration suites again (live checks running underneath) | all `integration_test/*` | PASS iOS + Android 2026-12-03 (files_flow: buttons now scrolled wholly into view before the tap) |
| 6.7b | CI (analyse, test, Android + iOS builds, with the printing plugin) | GitHub Actions | PASS 2026-12-03 (run 47155166432) |
| 6.8 | Native share sheet and "save as" dialog, push | by hand / Phase 12 real phones | not yet |

## Phase 7: SAP Numbers, RO Report, people (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 7.1 | Server reads uploads as the web: hand-made .xlsx / CSV cases, 1,500 random workbooks + 1,500 random CSV, the portal's own bulk template; cells and SAP rows | `python3 main/tools/sheet_compare/run.py --random 1500 --seed 11` (+ `--real`) | PASS 2026-12-04 (3,040 files, 0 differences) |
| 7.2 | RO Report view and Excel = the web's drawRoReport / rrDownload: 4 roles, 3 date ranges, org / zone / search, per officer, "nothing to download" | `python3 main/tools/sheet_compare/ro_compare.py` | PASS 2026-12-04 (450 views, 222 files) |
| 7.3 | Per role: ro_report view / Excel allowed or 403; superiors, outlet_officers, change_log shapes; sap_import by file: preview = the web's rows preview (editors), refused for viewers, the web's messages for bad files; upload round trip (CSV -> preview -> apply -> list + log -> put back) | contract check `--fixtures --write --e2e` | PASS 2026-12-04 (12,204) |
| 7.4 | SAP page filters / search / paging; viewer vs editor; form checks + server field errors; upload: nothing to change, Super Admin's removal question, review, apply rows; change log paging; RO Report figures, filters, Excel share; profile contact; superiors; my officers | widget tests | PASS (68 tests in all) |
| 7.7 | CI (analyse, test, Android + iOS builds, with share_plus) | GitHub Actions | PASS 2026-12-04 (run 47316079528) |
| 7.6 | Phases 2-6 integration suites again (router change, longer More page: auth_flow now waits for the More page itself) | all `integration_test/*` | PASS iOS + Android 2026-12-04 |
| 7.5 | Real backend: SAP edit + history, upload (removal declined -> review -> 1 change), log, RO Report figures = server, Excel (all + one officer), officer's orders, superiors, profile; all put back | `integration_test/phase7_flow_test.dart` | PASS iOS + Android 2026-12-04 |

## Phase 8: order administration (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 8.1 | The Super Admin's "Edit order & rates" form = the web's own form (WebKit: the real page typed into): every box, figure, note, error, total after each keystroke; Save's checks or the exact request; FOC orders and HPCL orders (rate / final rate / GST %), with stock limits and minimums on | `python3 main/tools/admin_compare/correct_compare.py --cases 12` (+ `--stock`) | PASS 2026-12-04 (2,854 + 2,658 values, 0 differences) |
| 8.2 | Order page and review figures (4 roles); Edit Tax Invoice form and the corrections stored (app's whole form = web's edits); Set prices (DLP -> rate) dialog and Inventory card; minimum hints and checks; FOC page view / edit / Save / sheet format (cells, formulas, widths, file name) | `python3 main/tools/admin_compare/misc_compare.py` | PASS 2026-12-04 (584 + 337 + 273 comparisons, 0 differences) |
| 8.3 | Reading an upload as the web: bulk order sheets (random layouts, sheet names, dates, CSV, the server's own format filled in) and FOC lists | `python3 main/tools/admin_compare/sheets_compare.py --n 40 --nfoc 30` | PASS 2026-12-04 (72 files, 0 differences) |
| 8.4 | Per role: app_caps, prices_form / min_hint / foc_page / foc_view / foc_template / foc_read / bulk allowed or refused as the web; figures.review only for the decider; correction form only with can.correct; invoice_form / edit_invoice only with can.edit_invoice; e2e: prices by DLP, a permission switch changes what HPCL may do, minimum, SKU add / delete, FOC save, a correction (FOC 9 -> web), bulk twice with one client_ref = one order, Tax Invoice correction -> web; all put back | contract check `--fixtures --write --e2e` | PASS 2026-12-04 (13,285 / 0) |
| 8.5 | Phase 7 proofs again (the sheet reader and the Excel writer were extended) | `sheet_compare/run.py`, `ro_compare.py` | PASS 2026-12-04 (640 files; 450 views, 222 files) |
| 8.6 | Correction form (FOC typed / following the list, final rate -> rate, checks stop Save, Save = the server's lines); Tax Invoice form (every field sent, errors listed, Put back); Set prices (number-box rule); Inventory (hints, checks, stock, SKUs); FOC (figures from the server, Save's checks, save payload); Permissions (words, every switch); Bulk (file, preview, dropped connection -> same client_ref) | widget tests | PASS (76 tests in all) |
| 8.7 | Real backend: correct an order's FOC (review figures shown), minimum, a permission, a FOC row, a Tax Invoice correction and Put back, a price by DLP, a bulk upload (draft) — each read back from the server, all put back | `integration_test/phase8_flow_test.dart` | PASS iOS + Android 2026-12-04 (the 10 s check is off in this test: its notice sat over the buttons; documents_flow tests it) |
| 8.8 | Phases 2-7 integration suites again | all `integration_test/*` | PASS iOS + Android 2026-12-04 |
| 8.9 | CI (analyse, test, Android + iOS builds) | GitHub Actions | PASS 2026-12-04 (run 47340909795) |

## Phase 9: Users & Zones, Regional Officers, Outlet Profiles (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 9.1 | The server's users_view / user_form / officer import / outlet_view = what the real web pages show and send (WebKit, 4 accounts: fx_rsuper, fx_hsuper, rohan_c1, hpcl_c1): zone cards, groups, filters, search, Super Admins, every form (zones, regions, states, parents, sales areas, page access), the officer import table and texts (one change at a time), Outlet Profiles with 110 temporary profiles (filters, pages, hints, sheet reading) | `python3 main/tools/admin_compare/users_compare.py` (`--only zones,team,forms,officer,outlets`) | PASS 2026-12-08 (132 + 28 + 144 + 144 + 429, 0 differences) |
| 9.2 | Per role: users_view / user_form / officer_* / outlet_* allowed or refused as the web's pages; shapes. e2e: a Zone Officer made the app's way (web lists it, same pages web / app), a Regional Officer by it, page access off, password reset (old one refused), refusals of who may manage whom, an HPCL Super Admin with 2 states, a Rohan Super Admin renaming itself (this sign-in carries on, another device must sign in again), an outlet profile (SAP No. tab, same pages), rename, a real officer import + logins workbook; all removed | `dart run tools/contract_check/bin/contract_check.dart --fixtures --admin fx_rsuper:Fixture#2026 --e2e-only phase9` (in `main/`) | PASS 2026-12-08 (11,394 / 0) |
| 9.3 | Form steps (zones / regions left out, states kept in step, page access); Zone Officer form (checks, add_user body, server refusal shown); Super Admin form (all states = none sent); officer import (a slow old check is not shown; Create sends the same choices); outlets (hint fills unless typed, add -> list filtered to it, delete selected / all with the filters, edit checks, import in slices of 150 with totals) | widget tests `test/phase9_test.dart` | PASS (88 tests in all) |
| 9.4 | Real backend through the screens: Super Admin adds an HPCL Zone Officer, resets its password; the officer signs in (same pages as the web), adds a Regional Officer and an outlet profile, deletes the profile; each account signs in on web and app with the same pages; refusal by the server; all removed | `integration_test/phase9_flow_test.dart` (needs `fx_rsuper`) | PASS iOS (iPhone 17) + Android (Phase9_Test, emulator-5556) 2026-12-08 |
| 9.5 | Phases 2-8 integration suites again | all `integration_test/*` | Run in Phase 10 (10.6): PASS |

## Phase 10: Dashboard, Raw Data and MIS (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 10.1 | The server's dash_view / raw_view / outlet_dive / CSVs / Excel reports / exec_html = what the real web page shows and downloads, per account and filter set (months, zones, states, regional offices, items, order statuses, search; sort, show more) | `SA_PASS=... python3 main/tools/admin_compare/dash_compare.py` | PASS 2026-12-09 (8,859 comparisons, 0 differences) |
| 10.2 | The server's MIS upload reading (read_upload) = mis.js in the browser: rows, skipped lines, months, missing columns, the import window's texts, the error words | `python3 main/tools/admin_compare/mis_compare.py` | PASS 2026-12-09 (247 comparisons, 0 differences) |
| 10.3 | Per role: dash_* / raw_view / outlet_dive / dash_report / exec_html shapes, an unknown report = 422, a month not in the data dropped; mis get / pivots / ver; HPCL cannot edit, Rohan roles can; read_upload needs the security token and an editor; MIS download is the workbook; anonymous = 401 | `SA_PASS=... dart run tools/contract_check/bin/contract_check.dart --fixtures` (in `main/`) | PASS 2026-12-10 (13,860 / 0) |
| 10.4 | Dashboard (filters sent as `f`, tiles, charts, a tile's Excel, pending orders to orders.php, Executive Summary from `parts`, PDFs incl. targets in every tone); Raw Data (sort, show more, outlet details); MIS (reader view, pivots, search after 350 ms clears ticks, edit save_row body, delete, upload replace asks first / append) | widget tests `test/phase10_test.dart` | PASS 2026-12-10 (10 tests; 97 in all) |
| 10.5 | Real backend through the screens: `fx_rsuper`'s tiles = the web's; newest month picked: tiles, targets, row count = the web's; every export (tile Excel, full report, CSV, Executive Summary PDF, Dashboard PDF, Raw Data CSV / Excel / PDF); Raw Data sort, show more, outlet details; MIS totals, title, pager, pivot grand total; add a row and fill two fields (checked on the web), delete it; upload a 2-row CSV (append), delete them; Excel download; `fx_hsuper` (HPCL): its own tiles = the web's, MIS "View & download only" with its totals. Deletes only after the totals show the search and the confirm window names the count | `integration_test/phase10_flow_test.dart` (`--dart-define=SA_PASS=...`; needs `fx_rsuper`, `fx_hsuper`) | PASS iOS (iPhone 17, 3 min) + Android (Phase9_Test, emulator-5556, 4 min) 2026-12-10 |
| 10.6 | Phases 2-9 integration suites again | all `integration_test/*` with `--dart-define=SA_PASS=...` | PASS iOS + Android 2026-12-10 (auth_flow 15, order_flow 4, lifecycle, files_flow, documents_flow, phase7_flow 2, phase8_flow, phase9_flow) |

## Phase 11: Data Entry and the Admin tab (simulators)
| # | Test | How | Last result |
|---|---|---|---|
| 11.1 | The server's entry_form / entry_dup / entry_read_upload / admin_view = what the real web page works out: the form's lists and maps, 16 upload files (template CSV / Excel, MIS sheet, SALES_DATA, first sheet, no header, holes in the header, numbers as headings, a broken file...), the Admin table for 10 filter sets | `SA_PASS=... python3 main/tools/admin_compare/entry_compare.py` | PASS 2026-12-10 (156 comparisons, 0 differences) |
| 11.2 | Per role: entry_form entry / admin, admin_view, entry_dup, entry_read_upload (shapes, who may, the security token, an unknown page = 400, no file = 422); the "entry" role's pages, no orders; anonymous = 401 | `SA_PASS=... dart run tools/contract_check/bin/contract_check.dart --fixtures --write --e2e` (in `main/tools/contract_check`) | PASS 2026-12-10 (20,270 / 0) |
| 11.3 | Data Entry (form, look-up, queue, duplicate warning, submit with failures, upload preview / edit / submit, templates, My submissions edit / fix / delete, the rejected notice); Admin tab (add + queue keeps refused entries, edit with the web's checks, note, delete, tick all -> rows not loaded fetched first, user manager, column permissions, targets, activity log); MyPendingWatch; number helpers | widget tests `test/phase11_test.dart` | PASS 2026-12-10 (10 tests; 107 in all) |
| 11.4 | Real backend through the screens: `fx_entry` queues and submits two entries (the web holds them with the same fields), edits one, reads a CSV into the preview (cancelled); `fx_rsuper` approves one and rejects the other (web API); the operator sees the rejection, fixes it, deletes it; the Admin tab shows the approved entry with the web's count and cells; an Admin entry added, edited, noted, deleted (each checked on the web) | `integration_test/phase11_flow_test.dart` (`--dart-define=SA_PASS=...`; needs `fx_rsuper`, `fx_entry`) | PASS iOS (iPhone 17, 2 min) + Android (Phase9_Test, 4 min) 2026-12-10 |
| 11.5 | After 11.4 (dev only): the approved test submission stays in `fx_entry`'s history (the web cannot delete approved ones) | `source main/dev/mac/env.sh; mysql_client rohangma_DEF_Database_Sheet -e "DELETE FROM pending_entries WHERE submitted_by='fx_entry' AND outlet LIKE 'IT P11 %'"` | done 2026-12-10 |
| 11.6 | Phases 2-10 integration suites again | all `integration_test/*` with `--dart-define=SA_PASS=...` | PASS iOS + Android 2026-12-10 (auth_flow 15, order_flow 4, lifecycle, files_flow, documents_flow, phase7_flow 2, phase8_flow, phase9_flow, phase10_flow); iOS lifecycle passed on the second run (the first tapped Sign In while the sign-in page was still coming in) |

## Web portal (after every backend change), for each seed role
| Role | Sign in | Tabs as before | Place / approve | Upload | Sign out |
|---|---|---|---|---|---|
| superadmin | | | | | |
| rohan_c1 | | | | | |
| hpcl_c1 | | | | | |
| rohan_n1 (no HPCL officer: submit blocked) | | | | | |
| cz_manager (dashboard only) | | | | | |
| Regional Officer / outlet / HPCL super admin (fixtures to be added) | | | | | |
