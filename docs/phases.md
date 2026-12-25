# Rohan Portal mobile app: phases and progress

Last updated: **10 Dec 2026** (Phase 10 approved; Phase 11 done on simulators, awaiting your approval). Updated at the end of every phase. Goal: a Flutter version of the web portal with ALL its features (same features, no new ones), on Android and iOS, using the existing PHP backend with small additive changes.

| Phase | What | Status | Done |
|---|---|---|---|
| 0 | Environment and contract | **Complete** (real devices moved to Phase 12) | 100% |
| 1 | Backend additions for the app | **Complete** (staging check of the sign-in header pending) | 95% |
| 2 | App shell and sign-in | **Complete** | 100% |
| 3 | Order creation | **Complete** | 100% |
| 4 | Order lifecycle | **Complete** | 100% |
| 5 | Files and returns | **Complete** (approved 3 Dec 2026; real phones: Phase 12) | 100% |
| 6 | Documents and live badges | **Complete** (approved 4 Dec 2026; real phones: Phase 12) | 100% |
| 7 | SAP Numbers, RO Report and people pages | **Complete** (approved 4 Dec 2026; real phones: Phase 12) | 100% |
| 8 | Order administration (Super Admin and settings) | **Complete** (approved 8 Dec 2026; real phones: Phase 12) | 100% |
| 9 | Users & Zones, Outlet Profiles, Regional Officers | **Complete** (approved 9 Dec 2026; real phones: Phase 12) | 100% |
| 10 | Dashboard, Raw Data and MIS | **Complete** (approved 10 Dec 2026; real phones: Phase 12) | 100% |
| 11 | Data Entry and the Admin tab (sales entries) | **Complete on simulators, awaiting your approval** | 100% |
| 12 | Push notifications, hardening, real phones and pilot | Not started | 0% |

**Goal changed on 3 Dec 2026: every feature of the web portal goes into the app** (it was: the order flow first, the rest only if the client asks).
Overall: phases 0-11 are done; by effort about 85% of the whole.

---

## Phase 0: Environment and contract. Complete
- [x] `main` under local git, `.gitignore` written first, no secrets committed
- [x] Portal runs on the Mac (`main/dev/mac/setup.sh`, `start.sh`): PHP 8.2 + MySQL 8.0 (the kit ships 5.7.44, not available for Apple Silicon)
- [x] Sample config and users files
- [x] Flutter project `com.rohanenergy.portal`, flavors dev / staging / prod (own IDs and names; plain HTTP only in dev)
- [x] CI on GitHub (analyse, test, Android build, iOS build)
- [x] `docs/api-contract.md` captured from real calls; reviewed by you
- [x] `tools/contract_check`
- [x] Blank app on Android emulator and iOS simulator
- [ ] One real Android phone and one real iPhone: **moved to Phase 12** (your decision: all real-phone testing at the end)

## Phase 1: Backend additions. Complete
- [x] Token sign-in for the app (issue, refresh with rotation, revoke; tokens stored hashed)
- [x] App-version endpoint (update gate)
- [x] Phone registration for push (storing only; sending is Phase 6)
- [x] File download works with the token
- [x] Forced password change flag for default / rule passwords
- [x] Server-computed menu (`pages`) matching the web's tabs
- [x] Contract check in cookie and token mode: 3,476 checks pass; web calls unchanged
- [ ] Verify on the real host (staging) that the `Authorization` header reaches PHP: **needs a staging copy**
- [ ] Deploy to live: **your decision** (steps in `api-contract.md` 6.6)

## Phase 2: App shell and sign-in. Complete
- [x] Sign-in with the web's three tabs (Rohan Energy / HPCL / SAP No.), same texts, remembers the last tab
- [x] Tokens in the Keychain / Keystore
- [x] Expired session refreshed silently; revoked / password changed elsewhere -> back to sign-in with the reason
- [x] Menu only from the server's `pages`; pages not built yet are hidden (dev builds list them as "coming in Phase N")
- [x] Forced password change; voluntary change from Account
- [x] Update-required screen
- [x] Shared loading / error / retry / empty components; web logos and colours; English
- [x] Survives kill and reopen (real process kill on Android checked; Keychain re-read on iOS checked)
- [x] Tests: 23 unit / widget, 15 integration against the local backend on iOS **and** Android (all 13 accounts)

## Phase 3: Order creation. Complete
- [x] Backend `quote`: the server works out the form (FOC, cans, litres, rate incl. GST, amount, minimums, stock, totals, what blocks a submission); the app calculates nothing
- [x] New Order for every product (20 L in EA, 5 L in cartons of 4); SAP code with search and outlet details; remarks
- [x] Draft save, submit (with the server's "who approves" text), drafts list: reopen, submit, delete
- [x] Server validation errors shown on the right fields and lines
- [x] Safe retry of save (backend `client_ref`, item 9): double tap and dropped connection make one order
- [x] Bottom bar short labels ("Approvals", "Orders"; full name in the title)
- [x] Exit: totals = server = web formula; double tap -> one order; dropped connection -> no second order; app order = web order line by line (iOS + Android)
- Not in this phase: the super admin correcting other people's orders (FOC / rate columns) is Phase 4 with approvals; editing rejected orders comes with My Orders (Phase 4)

## Phase 4: Order lifecycle. Complete
- [x] Backend: `can` flags on every order (what this user may do, by the actions' own rules) and list paging (item 8)
- [x] My Orders / Pending Approvals / All Orders: search, status, month, dates, zone (super admin), 30 at a time, pull to refresh; Approvals badge
- [x] Order page: outlet, lines (paid + FOC), totals, rates where the web shows them, history with the web's wording, steps still to come
- [x] Approve / reject (reason required, the version seen is sent), edit & resubmit, submit, delete, confirm payment (UTR) / reject payment (reason); only the buttons the server allows
- [x] Exit: the life cycle across roles through the app's screens ends in the same state as on the web (iOS + Android); every "not allowed" action is refused by the server (contract probes, all roles)
- Not in this phase: the super admin's corrections of other people's orders (web only, the app says so); receipt / POD / invoice uploads and delivery confirmation are Phase 5

## Phase 5: Files and returns. Complete (approved 3 Dec 2026)
- [x] Backend: `can` flags for the receipt, POD (only after receipt + payment), Tax Invoice (manual) uploads and return requests
- [x] Order page Files section: open (the phone's viewer), upload / replace when allowed, the reason when not ("Upload the payment receipt first…")
- [x] Upload from camera, photo or file; the app's checks first (type, content, size with the server's words); big photos shrunk to 2000 px; a POD photo sent as a PDF; progress bar; "Try again" after a broken connection, and no second upload when the server already has it
- [x] Returns: request (reason + credit note) on a delivered order; Returns page with search / status and approve / reject for those allowed; badge
- [x] Exit (simulators): large photo, wrong type, renamed file, oversize, denied camera, connection lost before and after the server got the file, POD before receipt / payment, files byte for byte between app and web (both ways), return approved; contract: every forbidden upload / return refused
- Real-phone checks of this phase (camera, HEIC photos, permission prompts, Files / Drive / WhatsApp pickers, uploads on real networks): **in Phase 12**

## Phase 6: Documents and live badges. Complete (approved 4 Dec 2026)
- [x] Decision (3 Dec 2026, yours): the **server** makes the PDFs. `app-docs.php` copies the web's `salesorder.js` line by line on a small copy of jsPDF (its own font metrics, number formatting, rounding) and `qrcode.js`: the same PDF as the web, drawing command for drawing command (only the creation date and file ID differ)
- [x] Backend: `orders.php?action=doc_pdf` (Sales Order / Tax Invoice) and `can.sales_order` / `can.tax_invoice` by the rules of the web's buttons (imported history: none; uploaded invoice: in Files; Tax Invoice hidden from HPCL when the Permissions switch says so)
- [x] Proof it matches the web: `main/tools/doc_compare` runs the web's own code (JavaScriptCore) against the server's: 2,076 documents identical (1,000 random orders over every branch + every dev order), compressed and uncompressed, file names too; pixel-identical when rendered; the contract check compares the app's PDF with the web's for every role
- [x] App: Documents card on the order page; in-app viewer (the phone's PDF engine), Share (WhatsApp, e-mail, Drive…) and Save (the phone's "save as")
- [x] Live badges like the web: every 10 s in the foreground and at once on return (the web's `POLL_MS`): My Orders (new: pending orders), Approvals, Returns; the open list / order / returns page reloads quietly; "N new orders are waiting for your approval"; nothing in the background
- [x] Exit (simulators): order approved on the web while its page is open in the app -> page and badge follow by themselves, both PDFs drawn and = server; all earlier integration suites pass again on iOS + Android; contract check 11,576 / 0
- Moved: **push notifications -> Phase 12** (your decision, 4 Dec 2026: at the end, with the real phones and the Firebase crash reports); the Admin tab's pending-entries badge comes with the Admin tab (Phase 11)
- Real phones (native share sheet, "save as", big documents on a small screen): **Phase 12**

## Phase 7: SAP Numbers, RO Report and people pages. Complete (approved 4 Dec 2026)
- [x] SAP Numbers: the list (search; zone / state / region / district filters as the web shows them; 50 a page; the figures), add / edit / view a SAP code with the web's checks and the server's field errors, its recent changes
- [x] SAP Numbers Excel upload: the app sends the file; the **server reads it exactly as the web's browser does** (new `app-sheet.php`: a copy of SheetJS's reading of .xlsx / CSV and of the web's `sapuRead`), then the web's steps: applied straight away, the Super Admin asked before outlets are removed, the review (changed / new / problems / not in the sheet, tick boxes) when declined or when saving fails
- [x] Change log ("who changed what"), with search and older pages: built for SAP Numbers; the MIS and FOC pages open the same screen when they are built (Phases 8 / 10)
- [x] RO Report: the web's filters (month, dates, organisation, zone, search), cards, teams with their totals, each Regional Officer's orders with every detail (Sales Order / Tax Invoice buttons) and by sales area; **figures and totals worked out by the server** (`ro_report` view=1)
- [x] RO Report Excel (everybody on screen, or one officer): made by the server, the same 4 sheets as the web's; Open / Share / Save on the phone
- [x] My profile (all the details; mobile and e-mail editable, not for outlet logins), My superiors (the hierarchy above, tap to call / write), My Officers (outlet logins)
- [x] Proof: 3,040 sheets read identically by server and web (cells and SAP rows); 450 RO Report views and 222 Excel files identical to the web's own code (4 roles); contract check 12,204 / 0 incl. file preview = web preview for every editor role and an upload round trip
- [x] Exit (simulators): iOS + Android: an outlet changed in the app's form and by an upload (removal declined, review, one change applied), the log, the RO Report's figures = the server's, both Excel downloads, an officer's orders, superiors, profile; every change put back; all earlier suites pass again
- Notes: an old .xls cannot be read (the web cannot either); in a CSV, dates follow Safari's reading (browsers differ; the SAP sheet has no dates)
- Real phones (Files / Drive pickers for the Excel file, share / save of the report, big lists on a small screen): **Phase 12**

## Phase 8: Order administration. Complete (approved 8 Dec 2026)
- [x] Same approach as Phases 6-7: the **server** works out every figure and check of these screens (new `site/app-orders.php`: copies of the web's form code), reads the uploaded sheets as the web does, and makes the FOC sheet format; the app only shows the server's texts
- [x] The Super Admin's corrections of other people's pending orders ("Edit order & rates"): quantity and FOC of every line (the FOC follows the FOC list until typed by hand), and for an order HPCL placed the rate, final rate and GST % (each worked out from the others as the web does); the order stays pending, the change is in its history. The order page now shows the web's figures (rates, amounts, the "DLP × qty = … after FOC" notes) and, for the one who decides, the review table
- [x] Tax Invoice corrections ("Edit invoice"): every field of the web's form (e-Invoice, invoice details, consignee, buyer, rates / GST % per item); only what differs from the generated invoice is kept; "Put back as generated". (The manual Tax Invoice upload / replace was done in Phase 5.)
- [x] Bulk order from Excel: the sheet format (download), the file read by the server exactly as the web reads it, the preview (orders, notes, rows with problems), create as drafts or submit (HPCL: placed at once); a retry after a dropped connection never creates the orders twice
- [x] "₹ Set prices & GST %" on New Order (Rohan officers, the Super Admin; HPCL when the switch allows) and on the Inventory page: the DLP incl. GST, turned into the rate before GST by the server
- [x] Inventory page: minimum order (EA and cartons, with the web's hints), rates & GST %, stock on / off and quantities, brands & SKUs (add / delete)
- [x] FOC page: one card per SKU (view / edit), MRP / DLP / GST %, rows with every figure of the scheme chart, select and delete rows, Excel upload, sheet format, change log
- [x] Permissions page: the five switches with the web's words for on / off, who approves returns, Save
- [x] Proof: the real web page run in WebKit (Safari's engine) and typed into, against the server: the correction form after every keystroke (5,512 values), figures for 4 roles, Tax Invoice, prices, minimum, FOC page and its workbook (1,194 comparisons), 72 uploaded files read the same: 0 differences; contract check 13,285 / 0 incl. e2e (settings made the app's way change what the web does, all put back)
- [x] Exit (simulators): iOS + Android, as the Super Admin through the app's screens: a pending order's FOC corrected (the review figures shown), the minimum, a permission, a FOC row, a Tax Invoice correction and "Put back as generated", a price set by its DLP, a bulk upload (draft); each read back from the server the web uses, all put back. All earlier suites pass again; CI green (run 47340909795)
- Real phones (Files / Drive pickers for the bulk and FOC sheets, the big FOC chart on a small screen): **Phase 12**

## Phase 9: Users & Zones, Outlet Profiles, Regional Officers. Complete (approved 9 Dec 2026)
- [x] Same approach as Phases 6-8: the **server** works out what the web's pages show (new `site/app-users.php`: users_view, user_form, officer_read / officer_import / officer_logins_xlsx, outlet_view / outlet_hint / outlet_read / outlet_logins_xlsx); accounts are made, changed and removed with the web's **own** auth.php actions, so the rules of who may manage whom stay in one place
- [x] Users & Zones (Super Admins): zone cards, every Zone Officer with the Regional Officers under them (search, organisation / zone filters, open / close all), Super Admins; add / edit a Zone Officer (organisation, zones and the regions left out, page access, e-mail, mobile, new username; the "move N Regional Officers" warning), a Regional Officer under any Zone Officer (region, sales areas), a Super Admin (Rohan Energy Super Admin only: type, the states it approves, page access); readable passwords (eye, copy), Reset password, Remove; convert to sales areas
- [x] Officer import from Excel: the file read by the server as the web reads it, the level of each sheet, organisation, sales areas by sheet / whole region, the check before creating (only the newest check is shown while choices change), Create, the logins workbook
- [x] Regional Officers (Zone Officers): their team, add / edit with region and sales areas, passwords, remove
- [x] Outlet Profiles: list (search, Zone Officer, region, pager), add with the SAP number hint (name and password filled in unless typed), edit, delete one / selected / all shown, readable passwords, login sheet (Excel), import from the outlet Excel in slices of 150 with the web's totals
- [x] Not here: **column access** (the web edits it on the Admin tab: Phase 11)
- [x] Proof: the real web pages run in WebKit against the server: Users & Zones 132, Regional Officers 28, the forms 144, the officer import 144, Outlet Profiles 429 comparisons: 0 differences; contract check 11,394 / 0 incl. Phase 9 e2e (a Zone Officer, a Regional Officer by it, page access off, password reset, refusals, an HPCL Super Admin with 2 states, a Rohan Super Admin renaming itself keeps this sign-in / the other device must sign in again, an outlet profile signs in on the SAP No. tab, a real officer import and its logins workbook)
- [x] Exit (simulators): iOS (iPhone 17) + Android (a second emulator, Phase9_Test), through the app's screens: the Rohan Super Admin adds an HPCL Zone Officer and resets its password; that officer signs in to the app (the same pages as the web), adds a Regional Officer and an outlet profile, deletes the profile; each new account signs in on the web and in the app with the same pages; the server refuses the Zone Officer removing a Super Admin; everything removed
- [x] Earlier simulator suites (phases 2-8): re-run in Phase 10 with the new `superadmin` password from `SA_PASS` (see Phase 10)
- Real phones (Files / Drive pickers for the officer and outlet sheets, the long user lists on a small screen): **Phase 12**

## Phase 10: Dashboard, Raw Data and MIS. Complete (approved 10 Dec 2026)
- [x] Same approach as Phases 6-9: the **server** works out what the web's pages show (new `site/app-dash.php`: dash_view, dash_sig, raw_view, outlet_dive, dash_csv, dash_report, exec_html; `site/app-mis.php`: the MIS Excel read as mis.js reads it). The app draws the server's answers; MIS editing uses mis.php as it is
- [x] Dashboard: filters (months, zones, states, regional offices, products, order / payment status, search; Reset), the tiles (each with its Excel), target progress, month-over-month, the charts (cumulative daily by state, by state, by product, product by day, by Regional Office, daily trend, state x month heatmap), top outlets, the data table, outlet details, recent activity; the web's 60 s refresh (only when the figures changed)
- [x] Exports: Dashboard CSV and PDF, the Executive Summary PDF, the full Excel report and every tile / chart Excel (`dash-reports.js`), the "Orders pending approval" Excel. The PDFs are made on the phone from the server's data (not a picture of the page)
- [x] Raw Data: the table with the user's columns, the same filters and search, sort by a heading, "Show 500 more" / "Show all", outlet details, CSV / Excel / PDF
- [x] MIS: the four sheets (Data, Region / SA / State wise, Secondary RO_BZR wise), month / zone / state filters, search, sort, pager; for editors (Super Admin, Rohan Energy officers): Edit, tap a field to change it (saved at once with the web's checks and the row's version), + Add row, delete one / selected / all that match; Upload Excel (read on the server, the web's import window, Replace asks first, Add); Download Excel (the workbook); the change log; the web's 20 s check for changes by others. HPCL: view and download only
- [x] The bottom bar: with Dashboard and Raw Data built, **Dashboard is the first tab** for everyone who has it (the server's page order) and pages such as Approvals moved into More; More shows the sum of its pages' badges
- [x] Proof: the real web page run in WebKit against the server: Dashboard / Raw Data / exports 8,859 comparisons, the MIS upload reading 247: 0 differences; contract check 13,860 / 0 (all roles, cookie + token; anonymous refused)
- [x] Exit (simulators): iOS (iPhone 17) + Android (Phase9_Test), through the app's screens: the Rohan Super Admin's tiles = the web's; the newest month picked: tiles, targets and row count = the web's; every export opened (Excel, CSV with the web's header, Executive Summary and Dashboard PDFs, Raw Data CSV / Excel / PDF); Raw Data sort, show more, outlet details; MIS totals, title, pager, a pivot's grand total; a row added and two fields typed (checked on the web), deleted; a 2-row CSV uploaded (Add) and deleted; the Excel downloaded; an HPCL Super Admin: its own tiles = the web's, MIS view only with its totals. Nothing left behind
- [x] Earlier simulator suites (phases 2-9) again, iOS + Android, with `superadmin`'s new password from `SA_PASS`: all pass. Updated for the new first tab (order_flow, lifecycle open New Order after signing in) and order_flow's connection-drop check reads the message even when the page has just moved (Android)
- Real phones (the charts and big tables on a small screen, Files / Drive pickers for the MIS upload, saving the PDFs / Excel files): **Phase 12**

## Phase 11: Data Entry and the Admin tab. Complete on simulators, awaiting approval
- [x] Same approach as Phases 6-10: the **server** works out what the web works out in the browser (new `site/app-entry.php`: entry_form (the form's lists and the state -> zone / regional office maps), entry_dup (the web's duplicate check), entry_read_upload (the Excel / CSV read as the web's entryProcessFile reads it); `app-dash.php`: admin_view (the Admin tab's "All entries" table)). Saving uses the web's **own** api.php / auth.php actions, so the rules stay in one place
- [x] Data Entry (the "entry" role; its first page, as on the web): the form (date = today, outlet / RO code / district / sales area with the web's suggestions, the RO code look-up that fills the outlet's details, state -> zone and regional offices, EA x 20 = litres), the queue (edit, remove, duplicate warning), Submit for approval; templates (kept on the phone, as the web keeps them in the browser); Upload Excel / CSV (the preview, duplicates marked, edit / remove a row, Submit all); My submissions (edit while pending, Fix & resubmit when rejected, delete); the web's notices: a rejected entry when the page opens, and while the app is open (every 60 s) a newly rejected / approved one
- [x] Admin tab (Rohan Energy Super Admin): Add single entry (any date) and its queue (an entry the server refuses stays in the queue with the reason); All entries (the dashboard's filters and search, the web's columns, tick / tick all, Order / Payment Status for the ticked rows, note, edit with the web's checks, delete, "Show 500 more" / "Show all"); user accounts (add with the web's checks, role / access / password, column permissions, delete); targets; activity log; the badge with the number of pending entries (a notice when it grows)
- [x] Not built, as on the web: the **Pending approvals** card and the **Upload Excel data** / **Working month** cards are hidden on the web since 16 Nov 2026 (approve / reject is reachable only through the API). See the open items
- [x] Proof: the real web page run in WebKit against the server: the entry form, uploads (16 files: the web's template as CSV / Excel, the MIS sheet, SALES_DATA, no header, holes in the header, numbers as headings, a broken file...) and the Admin tab's table (10 filter sets): 156 comparisons, 0 differences; contract check 20,270 / 0 incl. e2e (a new fixture `fx_entry`; entry_form / entry_dup / entry_read_upload / admin_view per role, cookie + token, refused without the security token and when signed out); 107 unit / widget tests
- [x] Exit (simulators): iOS (iPhone 17) + Android (Phase9_Test), through the app's screens: the Data Entry operator queues two entries and submits them -> the web holds both with the same date, state, regional office, zone, product, EA and litres; edits one; a CSV read into the preview (cancelled); the Rohan Super Admin approves one and rejects the other (web API); the operator sees the rejection, fixes it (pending again on the web), deletes it; the Admin tab shows the approved entry with the web's count and cells; an entry added in the Admin tab, edited, noted and deleted, each checked on the web. Nothing left behind
- [x] Earlier simulator suites (phases 2-10) again, iOS + Android: all pass (iOS lifecycle on the second run: its first tap on Sign In came while the sign-in page was still coming in)
- Real phones (Files / Drive pickers for the upload, the wide Admin table on a small screen): **Phase 12**

## Phase 12: Push notifications, hardening, real phones and pilot. Push built in source (21 Dec 2026), rest not started
- [ ] **Push notifications**: Android built (app + `app-push.php`), checked on a test copy with a stand-in for Firebase; waiting for your Firebase project and a real try on the emulator / phones. iPhone needs a Mac and the Apple push key. Steps: `push-notifications.md`
- [ ] **Real-phone verification:** a real Android and a real iPhone; sign-in and kill / reopen; camera, gallery (HEIC, large photos, rotation), Files / Drive / WhatsApp pickers, permission prompts and "Don't allow", uploads and downloads on real Wi-Fi and mobile data; push in foreground / background / killed; the big tables, charts and Excel files of phases 7-11 on a small screen; fixes for whatever they show
- [ ] Crashlytics, analytics, performance (large lists and reports on a low-end phone), accessibility
- [ ] Signed Android release build, TestFlight build
- [ ] Full role matrix on a low-end Android, a recent Android and two iPhones; poor-network tests; a 5 to 10 person pilot for 1 to 2 weeks

## Phase 13: Port to web UPDATE 35 (17 Dec 2026). Done in source; not built on a device, not committed
The app was at web UPDATE ~24. Brought to **UPDATE 35** (the web in `main/site`), server first, then the screens. Widget tests added; `flutter analyze` clean, `flutter test` 113 passed (Flutter 3.50.1).
- **Order flow:** the payment steps (Confirm payment with UTR, Proceed / Balance, short-payment card, "Amount paid"), the Tata delivery flow (POD -> Confirm payment -> receipt -> Delivered) and the split of a mixed HP DEF + TATA form into two orders on submit (`order2`, the web's wording). Only a Rohan Super Admin back-dates; HPCL Super Admin bulk.
- **Rate / FOC typed on the line** (users who may: `meta.rate_foc`): FOC (EA), Final rate (incl. GST) and GST % boxes on New Order. The server (`ordQuote`) works out the figures and says what Save sends (`save` of each line); the app only sends what was typed. The "Set prices" button is gone, as on the web.
- **FOC page:** viewable by everyone, editable only with `foc_edit` (permissions "FOC page: who may edit"); the "FOC scheme has changed" banner. **Permissions:** the new switches (rate/FOC for HPCL, HPCL Super Admin bulk, FOC edit, Tata payment step).
- **Distributors and Purchase Orders** (new): a Distributor signs in on the "Rohan Energy" tab (token sign-in supported, user key `dist:<username>`) and gets New Purchase, Purchase Orders and Inventory; the Rohan Super Admin gets the Purchase Orders tab (rates, approve / reject, invoice and receipt, Confirm payment), the Distributors list / form and the distributors' inventory on the Inventory page.
- **SAP Numbers:** Sales area filter, Sheet format (server-built workbook, `sap_template`), Delete (Rohan Super Admin, not an Admin account; confirmation screen first), sales-area names as the FY27 list shows them. **Admin account type** (`nodelete`): no delete offered, no Super Admin cards; the server refuses with its own message. Regional Officer form: SAP counts per sales area (`sa_info`). Password dates show the date only.
- **Server copies brought up to date:** `appCorrectQuote` / price rate now 4 decimals (`rate4`, as UPDATE 29).
- **Not ported (legacy only):** the Tax Invoice corrections `part=tata` and the two-invoice PDF of an order numbered in two sets before orders were split by brand; new orders never hold both brands. Push notifications and real-phone tests stay in Phase 12.
- **Needs you:** accept the Android SDK licences (`flutter doctor --android-licenses`), then `flutter build apk --flavor <flavor>` with Flutter 3.50.1 (the machine's 3.41.7 is too old for the app's Dart ^3.14).

## Open items for you
1. Staging copy on cPanel (to verify the sign-in header on the real server) before real users.
2. Deploy Phase 1 to live: your decision.
3. Real phones (one Android, one iPhone; a low-end Android and a second iPhone for the full matrix): Phase 12.
4. A Firebase project (free) + Apple push key: for Phase 12 (push and crash reports). What to send: see Phase 12.
6. Decisions for the new phases (see "What the full-parity goal changes" below).
5. Security fixes in `security-findings.md`: your decision.
7. MIS (web and app alike): rows ticked stay ticked when the search or page changes, and "Delete selected" deletes them even when they are no longer shown (the confirm window gives the count). Keep as the web does, or clear the ticks of rows a new search hides (both web and app): your decision.
8. Data Entry approvals (Phase 11): the web's **Pending approvals** card on the Admin tab is hidden on purpose since 16 Nov 2026, so entries of Data Entry operators can only be approved / rejected through the API, and the app has no such screen either. Show it again on the web (and build it in the app), or keep it hidden: your decision.
9. Web bug found in Phase 11: every Data Entry upload on the web fails with "File error: Can't find variable: editingUploadIdx" (index.html never declares it). One line fixes it (`let editingUploadIdx=-1;`); the app works as the web was meant to. Fix the web: your approval (it changes index.html).
10. Web and app alike (Phase 11): the Admin tab's bulk Order / Payment Status and the status / invoice fields of an edit are not saved (api.php `update` keeps only the 11 MIS fields); a note cannot be cleared (the box is required); a CSV upload turns dates into "7/15/26" (also the web's own template saved as CSV); in the MIS sheet "Outlet" matches the "Sale Type" heading first. Keep as the web does, or fix both: your decision.

## What the full-parity goal changes (3 Dec 2026)
- **Scope:** about 20 web pages instead of the order flow's 6. Phases 0-5 stay as they are; phases 7-11 are new; hardening / pilot moves from 7 to 12.
- **The pilot comes later** (after Phase 11) unless it starts earlier with the order flow only (decision).
- **Browser-only features need a home.** The web makes these in the browser, so the app needs either a Dart copy or a small additive server endpoint each:
  Sales Order / Tax Invoice PDFs (Phase 6), the Excel imports (bulk order, SAP numbers, outlets, officers, FOC, MIS, entries: the browser reads the sheet and sends rows),
  the Excel / CSV / PDF exports and the dashboard reports, and the dashboard's figures (the browser adds up the raw sales rows). Recommendation: server endpoints for the
  figures and the documents (one source of truth, less data on a phone), Dart only for reading a picked Excel file. Each is decided at the start of its phase.
- **Big tables on a phone** (Raw Data, MIS sheets, Users & Zones, Permissions): a mobile layout (cards, filters, horizontal scroll), and tablets in landscape.
- **Backend changes stay additive** (new actions / files, nothing renamed), the web re-tested for every role after each, as before.

## Where things are
- Backend: `main/` (local git; GitHub branch `backend`). App: `app/` (GitHub branch `main`, CI). Docs: `docs/` (not in git).
- How to run: `main/dev/mac/start.sh`, then `cd app && flutter run --flavor dev`.
