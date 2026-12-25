# Rohan Portal: API contract for the mobile app

Status: **v0.5, 2 Dec 2026: reviewed (v0.2) + Phase 1 app sign-in (6) + Phase 3 New Order (6.5) + Phase 4 lifecycle (6.6) + Phase 5 files / returns (6.6b).** `main/tools/contract_check` signs in with all 9 seed logins and asserts the shapes (878 checks, 0 failed). The observed key/type lists (no values) are in `observed-shapes.md`. **Captured** = login/check/logout, meta, me, perms, min_order, receipt, list (+filters), get, events, history, profile, return_list, ro_report, sap_list, outlet lookup, save (validation error and draft) and delete, plus the 401/403/404/409/422 error cases and CSRF. **Still read from source only** (not exercised by the check, because they change order state or need uploads; to be captured in the phase that uses them): submit, approve/reject, confirm/reject payment, uploads, returns writes, file_download, change_password, update_contact. Roles without a fixture (Regional Officer, Outlet, HPCL Super Admin) are untested.

Scope: the actions the app needs for waves 1 to 3 (order workflow, then documents and returns). Admin-only actions (users, permissions, prices, stock, FOC list, MIS, bulk Excel, SAP list editing) are listed at the end as **out of scope** until the client asks for them.

---

## 1. Conventions (all endpoints)

| Topic | Today (cookie mode, what the web uses) |
|---|---|
| Base URL | dev: `http://10.0.2.2:8100` (Android emulator), `http://localhost:8100` (iOS simulator), `http://<Mac LAN IP>:8100` (real phone). Staging and prod use HTTPS only. |
| Endpoints | `auth.php` (sign-in, own account), `orders.php` (everything about orders), `api.php` (legacy dashboard / data entry), `mis.php` (MIS). |
| Action | `?action=<name>` on GET; for POST either `?action=` or `"action"` in the JSON body (the query string wins). |
| POST body | `Content-Type: application/json`. Uploads are `multipart/form-data` with the fields `action`, `id`, `csrf` and the file in `file`. |
| Session | PHP session cookie `PHPSESSID`. It is regenerated at login, so keep the cookie from the login response. The app uses a cookie jar until Phase 1 adds bearer tokens. |
| CSRF | `csrf` comes back from `auth.php` `login` and `check`. Every POST to `orders.php`, `api.php` and `mis.php` must carry `"csrf": "<token>"` in the body (in a form field for multipart). It stays the same for the whole session. **`auth.php` does not check CSRF** except on the outlet-profile actions (see the security notes). |
| Dates | `YYYY-MM-DD`, datetimes `YYYY-MM-DD HH:MM:SS` in server local time (IST in the kit). No timezone offset is sent. |
| Numbers | Order totals (`total_ea`, `total_vol`) are ints. `rate` and `gst` are float or null. Money is **not** calculated in the app; see Rules. |
| Caching | `Cache-Control: no-store` on every JSON response. |

### 1.1 Error format

| HTTP | Body | When |
|---|---|---|
| 200 | `{ "ok": true, ...data }` | success (`orders.php`, `auth.php`) |
| 400 | `{ "ok": false, "error": "Unknown action." }` | bad action or parameter |
| 401 | `{ "ok": false, "error": "Not authenticated. Please sign in again." }` | no session (`orders.php`) |
| 401 | `{ "ok": false, "error": "Invalid username or password. Please try again." }` | login failed |
| 403 | `{ "ok": false, "error": "Invalid security token. Please refresh the page and try again." }` | missing or wrong CSRF token |
| 403 | `{ "ok": false, "error": "<why>" }` | role is not allowed to do this |
| 404 | `{ "ok": false, "error": "Order not found." }` | not found **or not visible to this user** (scope is enforced in SQL) |
| 409 | `{ "ok": false, "error": "<why>" }` | wrong state ("already submitted", "no longer pending", "edited after you opened it") |
| 413 | `{ "ok": false, "error": "<size limit message>" }` | upload too large |
| 422 | `{ "ok": false, "error": "Please fix the highlighted fields.", "fields": { "<field>": "<message>" } }` | validation. Field keys: `date`, `sap_code`, `items`, `item_<i>`, `foc_<i>`, `rate_<i>`, `gst_<i>`, `reason`, `credit_note`, ... |
| 500 | `{ "ok": false, "error": "..." }` | server or DB error |

Inconsistencies the app must tolerate (we will not change them for the web):
- `auth.php` `change_password` and `update_contact` return **HTTP 200** with `{ "ok": false, "error": ... }` on validation failure.
- `api.php` errors are `{ "error": "..." }` **without** `ok`.
- `auth.php` `check` with no session returns 200 `{ "ok": false }`.
- `file_download` returns the raw file (binary) on success and JSON only on error.

**App rule:** treat `ok !== true` as a failure whatever the HTTP status. Show `error` as given (the texts are user-facing). Map `fields` keys onto form fields.

---

## 2. Roles

The server derives the role from the session on every request; `users.php` and the outlet table are read fresh each time.

| Role (as the app should name it) | How the server sees it | Seed login (README.txt) |
|---|---|---|
| Rohan Super Admin | `role=superadmin`, `org` null or `rohan` → `kind=admin` | `superadmin` |
| HPCL Super Admin | `role=superadmin`, `org=hpcl` → `kind=admin`, `hsuper=true` (read-mostly) | none in seed: **needs a fixture** |
| Rohan Zone Officer | `role=zone`, `org=rohan`, `level=zone` | `rohan_c1`, `rohan_c2`, `rohan_e1`, `rohan_n1` |
| Rohan Regional Officer | `role=zone`, `org=rohan`, `level=regional` (+ `sales_areas`) | none: **needs a fixture** |
| HPCL Zone Officer | `role=zone`, `org=hpcl`, `level=zone` | `hpcl_c1`, `hpcl_c2`, `hpcl_e1` |
| HPCL Regional Officer | `role=zone`, `org=hpcl`, `level=regional` | none: **needs a fixture** |
| Outlet (SAP No. login) | table `portal_outlet_users`; acts as HPCL Regional Officer limited to one SAP code | none: **needs a fixture** |
| Legacy dashboard user | `role=zone`, no `org` → no order access (403 on `orders.php`) | `cz_manager` |
| Data Entry operator | `role=entry` → no order access (403 on `orders.php`); pages Data Entry, Dashboard, Raw Data, MIS; its own submissions only | none in seed: fixture `fx_entry` (Phase 11) |

Which pages (tabs) a user sees is decided **in the browser JS** (`index.html` / `orders.js`) from `user` + `hidden_pages` + `meta.perms`. There is no server endpoint that lists them. → **Phase 1 candidate:** add a computed `pages` list to `auth.php?action=check` (additive) so the app menu is server-driven.

---

## 3. Authentication: `auth.php`

### 3.1 `login`: POST. Captured: yes, 2 Dec 2026
Body: `{ "action": "login", "username": "rohan_c1", "password": "…", "org": "rohan" | "hpcl" | "sap" | "" }`
- `org` is the sign-in tab. `sap` = outlet login (username = SAP number). An account with an `org` cannot sign in under the other org's tab (401 with a hint). Accounts without an org (super admin, legacy) may use either tab.
- The username match is case-insensitive when unambiguous.

200:
```json
{ "ok": true,
  "user": { "username": "rohan_c1", "role": "zone", "label": "Rohan Central 1",
            "filter": { "zone": "Central Zone" } | null,
            "hidden_cols": [], "hidden_pages": [],
            "org": "rohan" | "hpcl" | null, "ros": ["…"], "level": "zone" | "regional" | "",
            "sales_areas": ["…"],
            "outlet": true, "sap_code": "41042334" },        // outlet logins only
  "csrf": "64 hex chars" }
```
Errors: 400 (missing fields), 401 (wrong credentials or wrong tab), 403 (outlet not linked to a zone), 500.
Roles: everyone.

### 3.2 `check`: GET. Captured: yes, 2 Dec 2026
200 `{ "ok": true, "user": {…as login}, "csrf": "…" }` or 200 `{ "ok": false }` (no session, or the account was deleted).
The app should call this on start-up and when it resumes.

### 3.3 `logout`: POST
`{ "action": "logout" }` → `{ "ok": true }`. No CSRF.

### 3.4 `change_password`: POST
`{ "action": "change_password", "current_password": "…", "new_password": "…" }` (at least 8 chars, must differ) → `{ "ok": true }` or **200** `{ "ok": false, "error": "…" }`. No CSRF (see security notes). Roles: everyone, including outlets.

### 3.5 `update_contact`: POST (wave 2)
`{ "action": "update_contact", "email": "…", "mobile": "…" }` → `{ "ok": true, "email", "mobile" }`. Not for outlets (403).

---

## 4. Orders: `orders.php`

### 4.0 The order object (`ordFormat`). Used by `list`, `get`, `save`, `submit`, `approve`, uploads, ...
```json
{ "id": 123, "ref": "RE-ORD-000123",
  "status": "draft" | "pending" | "approved" | "rejected",
  "delivery_stage": "" | "transit" | "delivered",        // only for approved orders
  "doc_type": "so" | "invoice",                           // invoice = placed by HPCL (Sales Order + Tax Invoice)
  "order_date": "2026-12-02", "zone": "Central Zone", "state": "…", "ro": "INDORE RET RO",
  "sap_code": "41042334", "ro_code": "41042334", "outlet": "…", "district": "…", "sales_area": "…" | null,
  "outlet_address", "outlet_phone", "outlet_pincode", "outlet_gstin", "outlet_pan",
  "invoice_name", "invoice_address", "invoice_state", "invoice_pan", "invoice_gstin",
  "remarks": "…" | null, "total_ea": 106, "total_vol": 2120,
  "items": [ { "item": "HP DEF - 1X20L", "ea": 106, "paid": 100 | null, "foc": 6, "vol": 2120,
               "rate": 1400.0 | null, "gst": 18.0 | null } ],
  "created_by", "created_by_name", "created_at", "updated_at", "submitted_at",
  "decided_by", "decided_by_name", "decided_at", "decided_org": "" | "hpcl" | "rohan" | "admin",
  "review_comment": "…" | null, "placed_role": "rohan_zone" | "rohan_regional" | "rohan_admin" | "hpcl_zone" | "hpcl_regional" | "hpcl_admin" | "hpcl_outlet",
  "approvers_label": "who may approve it, in words",
  "tax_inv": true, "invoice_mode": "auto" | "manual", "invoice_no": "…" | null, "invoice_edits": {…} | null,
  "has_receipt": false, "has_invoice_file": false,
  "pay": null | { "status": "confirmed" | "rejected", "utr": "…", "reason": "…", "by": "…", "at": "…" },
  "ret": null | { return request, see 4.12 },
  "direct": false,
  "can_decide": true                                       // set by ordMarkDecidable: may THIS user approve/reject it now
}
```
Plus other raw `portal_orders` columns (`o.*`). **The app must ignore unknown keys.** `get` adds `events`, `pod`, `receipt`, `invoice_file`, `approvers`.

Quantities: `paid` = EA billed, `foc` = free EA from the FOC list, `ea = paid + foc` (delivered, stock, MIS). For 1X5L `paid` counts **cans** (cartons × 4) and `foc` = 0. `paid = null` = a line from before the FOC list existed.

### 4.1 `meta`: GET. Captured: yes, 2 Dec 2026
Query: `exclude=<order id>` (optional: the order open in the edit form, so its own stock is not counted).
```json
{ "ok": true,
  "me": { "username", "label", "kind": "rohan"|"hpcl"|"admin", "zone", "zones": [], "ros": [], "level": "zone"|"regional",
          "sap_code": "", "sales_areas": [], "hsuper": false, "ast": [],
          "email", "mobile", "org": "rohan"|"hpcl", "org_name", "role_name" },
  "outlet": null | {…outlet profile},
  "zones": {…}, "zone_ros": {…}, "sheet_zones": {…}, "state_ro": {…}, "state_zones": {…},
  "items": ["HP DEF - 1X20L", …], "products": [ {pid, name, brand, …} ], "brands": {…},
  "foc": {…FOC rules per item}, "foc_info": {…}, "litres_per_ea": …,
  "min_order": { …, "max": <ORD_MAX_EA> }, "prices": {…}, "perms": { "hpcl_edit_rates", "auto_invoice", "hpcl_receipt", "payment_step", "hpcl_tax_invoice", "ret_*" },
  "stock": [ {pid, item, ea|null} ], "stock_enabled": true,
  "pod": { "max_bytes": n, "types": ["pdf","xls","xlsx","doc","docx","csv"] },
  "receipt": { "max_bytes": n, "types": [… + "jpg","jpeg","png"], "required": true },
  "outlets_loaded": n, "approvers": [ … ],
  "counts": { "draft": {count, vol, ea}, "pending": {…}, "approved": {…}, "rejected": {…} },
  "awaiting": { "count", "vol", "ea" }, "month": { "approved": {count, vol}, "rejected": {count, vol} },
  "ret": { "can_decide": bool, "awaiting": n } }
```
Roles: every order role. Legacy `cz_manager` → 403 "Your account does not have access to orders."
The app uses `prices`, `foc`, `min_order` and `stock` **for display hints only**. The server re-validates everything.

### 4.2 `outlet`: GET (SAP lookup for New Order). Captured: yes, 2 Dec 2026
Query: `code=<6–12 digits>`, `zone=` (super admin only).
`{ ok, found: false, loaded: bool }` · `{ ok, found: true, allowed: false, zone, ro?, sales_area?, sheet_zone?, own_only?, state_limit? }` · `{ ok, found: true, allowed: true, outlet: { sap_code, zone, state, ro, outlet, district, sales_area, address, phone, pincode, gstin, pan } }`
Errors: 400 bad code; 403 role.

### 4.3 `list`: GET. Captured: yes, 2 Dec 2026
Query (all optional): `status` (draft|pending|approved|rejected), `awaiting=1` (only orders waiting for my decision), `month=YYYY-MM`, `date_from`, `date_to`, `q` (ref / outlet / SAP code), `zone` (admin only).
`{ ok, orders: [order…] }`. Newest first. **No paging:** limit 500 (3000 for admin). → **Phase 1 candidate:** additive `page`/`per` params; the web keeps the current behaviour.

### 4.4 `get`: GET
Query `id`. `{ ok, order: { …order, events: [ {action, from_status, to_status, username, user_label, org, comment, created_at} ], pod: file|null, receipt: file|null, invoice_file: file|null, approvers: [] } }`
`file = { name, size, mime, uploaded_by_name, created_at }`. 404 when not visible.

### 4.5 `history`: GET
`{ ok, events: [ { order_id, ref, outlet, action, from_status, to_status, user_label, org, comment, created_at } ] }` (latest 100, or 300 for admin).

### 4.6 `save`: POST (create or update a draft; with `submit: true` it also submits)
```json
{ "action": "save", "csrf": "…", "id": 0, "sap_code": "41042334", "date": "",
  "remarks": "…", "items": [ { "item": "HP DEF - 1X20L", "ea": 100 } ], "submit": false }
```
- `id: 0` = new. `date` is ignored except for the Rohan super admin's own orders (the server uses today, IST).
- `items[].ea` = the **paid** quantity (for 1X5L: cans = cartons × 4; must be a multiple of 4). The server adds the FOC.
- Super admin editing a pending HPCL order also sends `items[].rate`, `items[].gst` and `items[].foc`.
- 200 `{ ok, order, submitted: bool }`. 422 `fields`. 409 wrong state or no approver mapped. 404 not own.
- Roles: Rohan officers; HPCL officers and outlets (their orders are `doc_type=invoice`); Rohan super admin (own orders, or correcting pending ones); HPCL super admin.
- **Idempotency:** none. A retried `save` with `id: 0` creates a second draft. → **Phase 1/3 candidate:** an optional `client_ref` (UUID) so a resend returns the same order. Additive.

### 4.7 `submit`: POST
`{ action, csrf, id }` → `{ ok, order }`. 409 "already submitted" (safe against double tap: the second call fails, no duplicate). 422 minimum, stock or prices.

### 4.8 `delete`: POST
`{ action, csrf, id }` → `{ ok }`. Own drafts only (409 otherwise).

### 4.9 `approve` / `reject`: POST
`{ action, csrf, id, comment, seen_updated_at }`. `comment` is required to reject. `seen_updated_at` = the order's `updated_at` as displayed (409 if it changed since). → `{ ok, order }`.
Who: the people named for the order (`approvers_label`; `can_decide` on the order). 403 with the reason otherwise.

### 4.10 `confirm_payment` / `reject_payment`: POST
`{ action, csrf, id, utr }` (UTR 6–40 chars `[A-Za-z0-9-_/.]`) or `{ action, csrf, id, reason }`. → `{ ok, order }`.
Who: Rohan super admin, Rohan Zone/Regional Officer for their orders. 409 if `perms.payment_step` is off.

### 4.11 Uploads: POST multipart
`upload_receipt` | `upload_pod` | `upload_invoice` with fields `action`, `csrf`, `id`, `file`.
- Types: receipt = pdf, xls(x), doc(x), csv, jpg, jpeg, png. POD = the same **without images**. Invoice = as receipt. Content is sniffed (magic bytes): a renamed file gets 422.
- Size: `meta.receipt.max_bytes` (≤ 10 MB, capped by PHP `upload_max_filesize`). Too big → 413.
- Order of steps: approved → receipt → confirm payment (if `payment_step`) → POD → delivered. Wrong order → 409.
- → `{ ok, order: {…, pod, receipt, invoice_file} }`.
- **Note for Phase 5:** camera photos are JPEG, and the POD does not accept images. Either the app converts the photo to PDF, or the server allows images for the POD. That is a behaviour change, so it needs your decision.

### 4.12 Returns
- `return_request` POST `{ action, csrf, id, reason, credit_note }` → `{ ok, order, ret }`. Delivered orders only.
- `return_list` GET `status=`, `q=` → `{ ok, returns: [ {id, order_id, status, reason, credit_note, requested_by(_name), requested_org, requested_at, decided_by_name, decided_org, decided_at, decision_comment, ref, outlet, ro_code, zone, ro, state, sales_area, total_ea, total_vol, order_date, can_decide} ], can_decide }`
- `return_decide` POST `{ action, csrf, rid, approve: bool, comment }` → `{ ok, ret }`.

### 4.13 File download: GET
`file_download?id=<id>&kind=payment|invoice|pod&inline=1` (`pod_download?id=` = the POD). Success = the binary with `Content-Type` and `Content-Disposition`. Errors = JSON 404/403. Cookie session required. → **Phase 1:** must work with a bearer token so the app can download without a WebView cookie.

### 4.14 Read-only lists (wave 2)
- `profile` GET → `{ ok, profile: { name, username, org_name, role_name, email, mobile, zones, regions, sales_areas?, states?, sap_count, created_by?, password_changed?, regional_officers?, outlet?, officers? } }`
- `superiors` GET → `{ ok, me, chains, top }`
- `outlet_officers` GET `code=` → `{ ok, sap, officers }`
- `sap_list` GET `q, sheet_zone, state, ro, district, page, pick` → `{ ok, rows, total, page, pages, per: 50, … }`
- `ro_report` GET (Zone Officers and super admin; 403 for Regional Officers) → `{ ok, groups, from, to, … }`
- `edit_invoice` POST `{ action, csrf, id, edits: {…ORD_INV_FIELDS} }` → `{ ok, order }` (Rohan officers and super admin; wave 2).

### 4.15 Public invoice (no sign-in)
`orders.php?action=public_invoice&t=<32 hex>` → `{ ok, order }` (invoice fields only). Rendered by `invoice.html?t=…` and opened from the QR code. Phase 6 shows it in a WebView.

---

## 5. Rules for the app (from the brief, enforced by the server)
- Pricing, FOC, minimums, carton maths, stock and permissions are decided **only** by the server. The app shows `meta` values as hints and the server's `order` as the truth after every save.
- After any mutating call, replace local state with the returned `order`.
- `404` can mean "not visible to you". Never assume the order is gone for everyone.

## 6. App sign-in and app-only actions (Phase 1, implemented 2 Dec 2026). Captured: yes

All additive: the web portal does not call any of this and nothing it calls changed. Code: `main/site/app-auth.php`, `main/site/app.php`, a few lines in `auth.php`.

### 6.1 How the app signs in
1. `POST auth.php` `login` exactly like the web (all three tabs: `rohan`, `hpcl`, `sap`). Keep the `PHPSESSID` cookie of this response and the `csrf`.
2. `POST app.php` `token_issue` with that cookie and `{ "csrf": "...", "device": "Pixel 8", "platform": "android" | "ios" }`. The cookie session is ended by this call.
3. From then on send **`Authorization: Bearer <access_token>`** to every endpoint (`auth.php`, `orders.php`, `api.php`, `mis.php`, `app.php`) and **no cookie**. Every action works as documented above, with the same role checks. POST bodies still carry `csrf` (the one returned by `token_issue` / `token_refresh`; it stays the same for the life of the access token).
4. On `401` with `code: "token_expired"`: call `token_refresh` once and retry. Any other `401` (`token_invalid`, `token_revoked`, `refresh_expired`): go to the sign-in screen.

Fallback header for hosts that strip `Authorization`: `X-App-Authorization: Bearer <token>` (same meaning). `.htaccess` also passes `Authorization` on to PHP.

`token_issue` / `token_refresh` 200:
```json
{ "ok": true, "access_token": "43 chars", "refresh_token": "43 chars", "token_type": "Bearer", "expires_in": 3600, "refresh_expires_in": 2592000,
  "csrf": "64 hex", "user": { ...same as login... }, "pages": [ { "id": "dashboard", "label": "Dashboard" }, ... ], "must_change_password": true }
```

| Rule | Behaviour |
|---|---|
| Access token | 1 hour. Stored only as a SHA-256 hash. |
| Refresh token | 30 days, renewed at every refresh. Refreshing returns a new pair; the old pair stops working at once. |
| Refresh token used twice | The whole sign-in is revoked (a stolen copy is useless). 401 `token_revoked`. |
| Password changed (web, app, or reset by an admin) | Every app sign-in of the account ends (401 `token_revoked`), **except** the device that changed it in the app: it stays signed in and its `must_change_password` becomes false. |
| Account deleted / outlet removed | 401 `token_revoked`. |
| `auth.php` `logout` with a bearer | Revokes that sign-in (same as `token_revoke`). |
| Cookies in token mode | None are set or read. |

### 6.2 `app.php` actions
| Action | Method | Auth | Body / query | 200 |
|---|---|---|---|---|
| `token_issue` | POST | cookie session of a fresh login + `csrf` | `device`, `platform` | token response (above). 401 `session_missing` without a sign-in, 403 bad csrf |
| `token_refresh` | POST | none (the refresh token is the credential) | `refresh_token` | token response. 400 missing, 401 `token_invalid` / `token_revoked` / `refresh_expired` |
| `token_revoke` | POST | bearer | `all: true` optional (sign out every app session of the account) | `{ ok: true }` |
| `app_version` | GET | none | `?platform=android\|ios` | `{ ok, min_app_version, latest, update_url, message }` (values in `APP_VERSION_INFO`, top of `app.php`) |
| `device_register` | POST | bearer | `fcm_token`, `platform` (`android`/`ios`), `app_version` | `{ ok: true }`. Same phone again = update; a phone that signs in with another account moves to it. 422 bad platform / no token |
| `device_unregister` | POST | bearer | `fcm_token` | `{ ok: true }` |
| `notifications` | GET | bearer | | `{ ok, unread, items: [{ id, title, body, type, ref, age (seconds), read }] }`: the account's newest 50 |
| `notifications_read` | POST | bearer | `ids: [..]` or `all: true` | `{ ok, unread }`. Only the account's own rows; 422 with neither |

Signing out (`token_revoke`, `auth.php` `logout`) also removes the devices registered with that sign-in.

### 6.3 Additions to `auth.php` `check` (both modes)
- `pages`: the pages (tabs) this user has, in web order, `[{id, label}]`. Same rules as `index.html` + `orders.js` (`appPages()` in `app-auth.php`); the contract check pins the list per role. The app builds its menu from this only.
- `must_change_password`: signed in with a published or rule-based password (`Rohan@123`, the kit's test passwords, the outlet `name_123` rule). The app must show the change-password screen first. The web ignores it (no change for web users).

### 6.4 Error codes (new `code` field, token mode only)
`token_missing`, `token_invalid`, `token_expired`, `token_revoked`, `refresh_expired`, `session_missing`. Format: `{ "ok": false, "error": "user-facing text", "code": "..." }`.

### 6.5 New Order (Phase 3, implemented 2 Dec 2026). Captured: yes
**`orders.php` `quote`** (POST, signed in, csrf): what saving the form WOULD give. Nothing is saved. The app shows these figures and never calculates FOC, cans, litres, amounts or minimums itself.

Body: `{ id?, date? (Rohan super admin's own order only), sap_code, items: [{ item, qty }] }`. `qty` is in the product's unit: **EA**, or **cartons** for the 5 L. A saved line may be sent as `{ item, ea }`: the answer then gives its `qty` in the product's unit (used to reopen a draft).

```json
{ "ok": true, "quote": {
  "date": "2026-12-02", "date_editable": false, "date_error": null, "sap_fixed": false,
  "outlet": { "sap_code", "zone", "state", "ro", "outlet", "district", "sales_area", "address", "phone", "pincode", "gstin" } | null,
  "sap_error": "SAP code not found in the outlet list." | null,
  "lines": [ { "item": "HP DEF - 1X20L", "unit": "EA"|"cartons", "per_carton": 1, "litres_per_ea": 20, "qty": 100,
               "paid": 100, "foc": 6, "ea": 106, "vol": 2120, "dlp": 1652.0, "amount": 165200.0,
               "min": 20, "available": null, "error": null, "min_error": null } ],
  "totals": { "paid": 100, "foc": 6, "ea": 106, "vol": 2120, "amount": 165200.0 },
  "submit_errors": { "items": "The minimum for each item is ..." }, "can_submit": false,
  "approvers_text": "the Rohan Zone Officer who placed it, Rohan Super Admin, ...", "final_on_submit": false } }
```
- `paid` = EA ordered and billed; `foc` = free EA from the FOC list (none for the 5 L); `ea` = paid + foc (delivered, stock, MIS); `dlp` = rate per EA incl. GST (rate x (1 + GST %), 2 decimals, as the web); `amount` = paid x dlp.
- `error` blocks the line; `min_error` only blocks a submission. `submit_errors` uses the save's field keys (`date`, `sap_code`, `items`).
- Users: an officer's own order (Rohan / HPCL / outlet), the HPCL super admin, the Rohan super admin's own order. Correcting other people's orders: 403 ("not available in the app yet").
- The contract check pins: quote lines = the saved lines, for quantities around the FOC steps and the cartons.

**`save` with `client_ref`** (new orders only): `client_ref` = one id per order form (8 to 64 of `A-Z a-z 0-9 _ -`). Saving a new order again with the same ref (double tap, retry after a dropped connection, two requests at once) returns the order the first one made, with `"replayed": true`; no second order is made. Bad ref: 400. Without `client_ref` nothing changes (the web). Table `portal_order_refs` (created on first use; `main/db/migrations/2026-12-02_order_refs.sql`).

**How the app saves:** fresh `quote` -> stop if it shows problems -> (submit: confirm with `approvers_text`) -> `save` with `items: [{ item, ea: <quote paid> }]` and the form's `client_ref`. Network failure: "could not confirm", same `client_ref` on the next press. A 409 on re-submitting an existing draft: the app reads the order; if it is `pending`, the submission had gone through.

### 6.6 Order lifecycle (Phase 4, implemented 2 Dec 2026). Captured: yes
**`can` on every order** (`list`, `get`, and the `order` returned by save / submit / approve / reject / payment actions): what THIS user may do with it, by the rules the actions themselves check. The app shows only these buttons; the server checks every action again.
```json
"can": { "edit": false, "correct": false, "submit": false, "delete": false, "decide": true, "pay_confirm": false, "pay_reject": false }
```
| Flag | Meaning | Action |
|---|---|---|
| `edit` | open it in the order form: own order, draft / rejected / pending (Rohan), draft / rejected (HPCL) | `save` with `id` |
| `correct` | the Rohan super admin's correction of somebody else's pending order (quantities, FOC, rates) | web portal only for now |
| `submit` / `delete` | own draft (or rejected, for submit) | `submit` / `delete` |
| `decide` | pending and waiting for this user (= `can_decide`) | `approve` / `reject` (`comment` required to reject; send `seen_updated_at`: a changed order gives 409) |
| `pay_confirm` / `pay_reject` | the "Confirm payment" step (switch `payment_step`) | `confirm_payment` `{utr}` / `reject_payment` `{reason}` |

**`list` paging:** `limit` (1-200) and `offset`; the answer adds `has_more`, `offset`, `limit`. Without `limit` the list is as before (500 / 3000).

The contract check probes, for every role and order, that each action whose flag is false is refused, and (`--e2e`) runs the life cycle across roles the web's way and the app's way: the end states are equal.

### 6.6b Files and returns (Phase 5, implemented 2 Dec 2026). Captured: yes
More `can` flags (same rules as `upload_receipt` / `upload_pod` / `upload_invoice` / `return_request`):
| Flag | True when |
|---|---|
| `upload_receipt` | approved, not delivered, and this user may upload it (Rohan placer / covering officer, super admin, HPCL officer of the order when `hpcl_receipt` is on; never the HPCL super admin) |
| `upload_pod` | as above for Rohan officers / super admin, **and** the receipt is in **and** the payment is confirmed (when `payment_step` is on). Uploading it confirms the delivery |
| `upload_invoice` | the order has a Tax Invoice uploaded by hand (`invoice_mode` manual), by the super admin or the Rohan officer of the order |
| `return_request` | approved and delivered, and no return pending or approved |

Uploads: `POST orders.php?action=upload_receipt|upload_pod|upload_invoice`, multipart: `id`, `csrf`, `file` (bearer header in the app). Server checks: type by extension (receipt / invoice: pdf, xls, xlsx, doc, docx, csv, jpg, jpeg, png; POD: no images), content matches the extension, at most `meta.receipt.max_bytes` (10 MB). Download: `GET file_download&id&kind=payment|pod|invoice` (the file, or the JSON error).

What the app does before sending (UX only; the server checks again): photos shrunk to at most 2000 px (JPEG); a POD photo becomes a one-page PDF (the POD takes documents only, so the stored file is a normal PDF for the web too); type, content and size checked with the server's words. After a broken connection the app reads the order: if the server has the file (same name and size) it is done, otherwise "Upload failed, Try again".

Returns: `return_request` `{id, reason (3+ chars), credit_note}`, `return_list` `{status?, q?}` (rows with `can_decide`), `return_decide` `{rid, approve, comment (required to reject)}`. Who decides: the Permissions page (`ret_<org>_<level>`; by default the Rohan super admin).

### 6.6c Documents (Phase 6, implemented 3 Dec 2026). Captured: yes
`GET orders.php?action=doc_pdf&id=<id>&doc=so|invoice` (bearer or cookie). Answer: the PDF itself (`Content-Type: application/pdf`, `Content-Disposition: attachment; filename="<the web's file name>"`), or the JSON error:
| Status | When |
|---|---|
| 404 `Order not found.` | not visible to this user |
| 409 `The Sales Order is generated only after the order is approved.` | not approved |
| 404 `This order has no Sales Order (imported order history).` | `can.sales_order` false |
| 404 `This order has no Tax Invoice.` / `…uploaded, not generated: open it from the order's files.` | `can.tax_invoice` false (none, hidden from HPCL, or uploaded by hand) |

New `can` flags (the web's document buttons, `docBtn` in orders.js): `sales_order` = approved and not imported history; `tax_invoice` = approved, has a Tax Invoice, generated (`invoice_mode` auto), and not hidden from this HPCL user (Permissions `hpcl_tax_invoice`). The HPCL super admin may call `doc_pdf` (allow-list). Before drawing, the action does what `get` does for an approved order (`ordHealStages`, `ordFinalizeSO`), exactly as the web calls `get` before it draws.

How the PDF is made: `site/app-docs.php` is a line-by-line port of the web's `salesorder.js` on a small copy of jsPDF 2.5.1 (its own Helvetica metrics in `app-docs-fonts.php`, its number formatting and rounding), and `app-docs-qr.php` a port of `qrcode.js`. Given the order as `get` returns it, it writes the same drawing commands as the browser: **identical PDF except the creation date and the file ID** (checked by `main/tools/doc_compare/run.py` on 1,000 random orders + every dev order, and by the contract check per role against the web's own code). The Tax Invoice's QR code opens `invoice.html?t=<token>` next to `orders.php`, on the address the app called (set `APP_PUBLIC_URL` in config.php to force one, e.g. behind a proxy). Nothing is stored.
**Keep in step:** any change to `salesorder.js`, `jspdf.umd.min.js` or `qrcode.js` must be made in `app-docs*.php` too; then run `python3 main/tools/doc_compare/run.py --real` (macOS).

Live updates (app only, no backend change): the app reads `meta` every 10 s in the foreground and at once when it comes back (the web's `POLL_MS` / visibilitychange): badges My Orders = `counts.pending.count`, Approvals = `awaiting.count`, Returns = `ret.awaiting`; the open list / order / returns page reloads quietly; more orders awaiting than at the last check -> "N new orders are waiting for your approval" (kinds admin / hpcl / rohan, as the web).

### 6.6d SAP Numbers, RO Report, people (Phase 7, implemented 4 Dec 2026). Captured: yes
Used as they are (no change): `sap_list` (q, sheet_zone, state, ro, district, page; 50 a page; `can_edit`, `scope`, `edit_regions`), `sap_save` (orig + the 16 fields; 422 `fields`), `sap_history` (code), `change_log` (area sap | mis | foc, page, q; 50 a page), `profile`, `superiors` (`me`, `chains[].tiers[].people[]`, `top`), `outlet_officers` (outlet logins), `auth.php update_contact` (mobile, email; `ok:false` + `error` when refused).

**`sap_import` + file (additive).** Multipart `action=sap_import`, `mode=preview`, `csrf`, `file` (.xlsx / .csv). The server reads the file with `site/app-sheet.php`, a copy of the web's reading (SheetJS 0.18.5 `XLSX.read` + `sheet_to_json(header:1, raw, defval null, blankrows)` + orders.js `sapuRead`), so the rows are the ones the browser would have sent; then the usual preview. The preview answer adds `rows` (only for a file): the app sends them back with `mode=apply` exactly like the web (the new / changed rows, or the whole sheet with `remove:true, remove_n` for the Super Admin's overwrite). A file the web cannot read gets the web's words (422): "Please choose the outlet Excel sheet (.xlsx).", "This file could not be read as an Excel sheet.", "The sheet is empty.", "The SAP_CODE column was not found…", "Column(s) not found: …", "No outlet rows were found…", the 25 MB / 20,000-row limits. Like the web: no old .xls; CSV without a BOM is read byte by byte; CSV dates as Safari reads them.

**`ro_report` + `view=1` (additive).** With `org`, `zone`, `q`: adds `view` = what the web works out in drawRoReport: `zones` (zone filter), `cards` {n, total, pending, transit, completed, rejected, litres, amount}, `groups` (filtered, each with `team_totals` + `done_pct`, each officer with `done_pct`, each order item with `line_total`), `no_team` [{label, org, org_name}] (`site/app-report.php`). Without `view` the answer is unchanged. Internally `ordRoReport` was split into `ordRoReportData` (same answer).

**`ro_report_xlsx` (new).** GET from, to, org, zone, q — or `only` = a Regional Officer's username: the web's Excel (sheets Regional Officers, Orders, Order items, By sales area; the same rows, columns, widths and file name, e.g. `Regional Officer report 2026-12-01 to 2026-12-31.xlsx`). 404 "Nothing to download for this selection." when nobody matches, 403 without the RO Report page. HPCL super admin allowed.

Checked by `main/tools/sheet_compare` (`run.py`: the reading, `ro_compare.py`: the RO Report) against the web's own code in JavaScriptCore, and by the contract check per role.

### 6.6e Order administration (Phase 8, implemented 4 Dec 2026). Captured: yes
Used as they are (no change): `set_min_order` (min_ea / min_ctn), `set_stock` (enabled + [{item, ea}]), `add_product` (name, brand), `delete_product` (pid), `save_foc_list`, `set_perms` (every switch, true / false), `bulk_template` (GET, the .xlsx), `save` (the Super Admin's correction: `foc` per line; `rate` + `gst` per line on an order HPCL placed), `edit_invoice` with `edits` (the web's way; `{}` = put back as generated).
New / additive (all app-only; the web's requests answer exactly as before). The figures and checks are copies of orders.js in `site/app-orders.php`; JavaScript number behaviour from `app-js.php`:
- **`quote` for a correction.** The Rohan Super Admin's quote with the `id` of someone else's pending order (was refused): `open: true` = the form as it opens, else `sap_code` + `items` [{item, qty (text), foc (text, or null = follows the FOC list), rate, gst, final (texts), sync: rate | gst | final | blur (the box typed in last), gst0 (the GST % as the rows were last drawn)}]. Answer `quote`: `mode: 'correct'`, `rates` (an HPCL order: rate / final rate / GST % boxes), `stock_on`, `order` {id, ref, zone, doc_type, order_date, remarks, updated_at}, `sap_code`, `outlet`, `sap_error`, `lines[]` {item, unit, per_carton, qty, foc, manual, foc_editable, rate, gst, final, gst0, vol, list_rate, amount, gst_amount, foc_note, calc_note, ctn_note, available, over_error, min_error, `save` = the line exactly as Save sends it}, `totals` {ea, foc, vol, amount, gst} (texts), `free_items`, `errors` (saveForm's checks, then the server's: sap_code, items, item_i, foc_i, rate_i, gst_i), `can_save`, `banner`. Then `save` with the lines' `save` (submit false: the order stays pending).
- **`get&figures=1`**: adds `figures` {priced, items {lines [{item, qty, vol, rate, gst, amount, foc_note, calc_note}], total {qty, vol, amount}, note}, review (only for an order this user decides) {lines [{item, ordered, foc, total, vol, rate_after_foc, gst, amount, calc_note}], total, notes[]}}: the web's itemsTable / reviewItemsTable, every figure a text as the web shows it.
- **`can.edit_invoice`** on every order (the web's canEditInv). **`invoice_form`** (GET id): {id, title, note, groups [{title, fields [{key, label, type text | date | gstin | area, value}]}], items [{item, label, rate, gst}], edited}. **`edit_invoice` with `form`** {fields: {key: text}, items: {item: {rate, gst}}}: the server keeps what differs from the generated values (the web's saveInvoiceEdit), then the usual edit_invoice (errors `fields`: key or `rate:<item>` / `gst:<item>`).
- **`meta.app_caps`** {set_prices, bulk}: the web's "Set prices" and "Bulk order" buttons by the server's rules. **`prices_form`** (GET; who may set prices): prices [{pid, item, dlp (text, as the web's box shows it), gst, per_can}], last {by, at}, hpcl_may_edit. **`set_prices` with `dlp`** instead of `rate`: the server turns it into the rate before GST as savePrices does (DLP / (1 + GST %), toFixed(2)).
- **`min_hint`** (GET ea, ctn as typed; Super Admin): {ea|ctn: {hint, error (saveMinOrder's own check), value (what Save sends)}}.
- **`foc_page`** (GET; Super Admin): cards [{pid, name, brand, litres, draft {mrp_type, mrp, gst, dlp}, mrp, dlp, gst (texts), rows [{p, f, cells [FOC %, DLP after FOC /EA, /Ltr, total, units]}], save_rows, errors, error, save}]. **`foc_view`** (POST pid + the card's texts): the same card for what is on screen (focSave's checks: `errors` p<i>/f<i>, `save` = what Save sends to `save_foc_list`). **`foc_read`** (multipart file): {rows, message} as focReadSheet reads the sheet, 422 with its words. **`foc_template`** (POST pid, dlp, rows): the "Sheet format" .xlsx (focTemplate: formulas, widths, file name).
- **`bulk` + file / client_ref.** Multipart `mode=preview` + `file`: read as the web's bulkRead (sheet named "DEF order", else the first), answer + `rows` (sent back to create), 422 with bulkRead's words. A create (mode draft / submit) with `client_ref` [8-64 of A-Za-z0-9_-]: the answer is kept (table `portal_bulk_refs`); the same client_ref again gets it back with `replayed: true` (never created twice); 409 while the first is still running. For the app's requests the answer adds display texts: `sum` {orders, ea, vol, small}, per order `items_text`, `notes_text` [{text, warn}], `qty_text`, `vol_text`.

Checked by `main/tools/admin_compare` (the real web page in WebKit against the server; 0 differences) and by the contract check (per role, e2e).

### 6.6f Users & Zones, Regional Officers, Outlet Profiles (Phase 9, implemented 8 Dec 2026). Captured: yes
Used as they are (no change; the app sends the web's bodies): `add_user`, `update_user_access`, `add_regional_officer`, `update_regional_officer`, `add_super_admin`, `update_super_admin`, `update_user_password`, `delete_user`, `convert_to_sales_areas`, `outlet_add`, `outlet_update`, `outlet_delete` (`sap_codes` or `all` + q / ro / zo), `outlet_import` (rows, reset; slices of 150). `list_users` gives the same answer (its loop moved into `listUsersOf()` so the new views can use it).
New (app-only, `site/app-users.php`, loaded by auth.php; copies of orders.js's drawing code; the web's requests answer exactly as before):
- **`users_view`** (GET page = zones | team, org, zone, q): Users & Zones: `cards` (zone mapping), `filters` {orgs (or null), zones}, `title`, `groups` (each Zone Officer: label, org, zone_line, kids text, password {value, own, who, when} or {recorded:false, hint}, `regionals` with region, sales areas, contact, password), `orphans`, `super_admins` (Rohan Super Admin only: list with type, states, created_by, `you`), `convert` (the old-style Regional Officers note, or null), `add_regional` {parents, empty}, `warnings`. Regional Officers (team): `intro`, `title`, `officers`. Who may: as the web's tabs (`actor`).
- **`user_form`** (GET form = zo | ro | sa, username = edit, parent): what the form offers. zo: `user`, `orgs`, `zones` [{name, zone, regions [{value, name, on}]}], `send_ros` (partial | always: the HPCL Super Admin always sends the regions), `kids`, `org_hint`, `zones_hint`, `org_confirm` {title, text with %label% %from% %to%} or null, `pages` [{id, label, on}] or null. ro: `user`, `sales_areas` {region: [areas]}, `regions` [{value, name}] (a Zone Officer's own), `parents` (add: a list; edit: {rohan: [...], hpcl: [...]}) each with its regions, `orgs`, `parent`, `pages`. sa: `user`, `types`, `states` (zones of states, a state may be under two zones), `pages`. 404 "This user is not in your list." for someone the caller may not manage.
- **`officer_read`** (multipart file, csrf; Super Admins): the sheets as impFile reads them: `sheets` [{label, level, rows}], `levels`, `error`. **`officer_import`** (dry_run, org, areas_by, sheets): import_officers + `table` [{name, email, role, region, parent, sales_areas, sales_area, username, password, status new | exists | error, status_label, note}], `note`, `warn`, `confirm`, `button`, `sent`, `result`. A dry run writes nothing. **`officer_logins_xlsx`** (result, sent): "Officer logins.xlsx".
- **`outlet_view`** (q, ro, zo, page; 50 a page): outlet_list + `title`, `rows` [{sap_code, label, region, sales_area, under, under_all, password}], `pager`, `empty`, `regions`, `zos` (Super Admins only), `delete_all`, `import_note`. **`outlet_hint`** (sap_code): {ok_hint, text, name, password}. **`outlet_read`** (multipart file): {sheet, rows [{sap, name, idx}], dup, bad, summary, example, blocks, button}, 422 with outFile's words. **`outlet_logins_xlsx`** (q, ro, zo): "Outlet logins.xlsx".
- `app-auth.php`: when a Rohan Super Admin renames itself (`update_super_admin` with `new_username`), the app sign-in that made the change moves to the new name; other devices of the old name must sign in again (as on the web).

Checked by `main/tools/admin_compare/users_compare.py` (the real web pages in WebKit; 0 differences) and by the contract check (per role; `--e2e-only phase9`).

### 6.6g Dashboard, Raw Data and MIS (Phase 10, implemented 9-10 Dec 2026). Captured: yes
Used as they are (no change; the app sends the web's bodies): `api.php audit_log` (limit 20: the Dashboard's "Recent activity"), `mis.php` `get` (sheet, page, per 100, sort, month, zone, state, q, lists, pivots), `ver`, `outlet`, `save_row` (id, f, ver), `delete_row`, `delete_rows` (ids, or all + the filter), `download` (the workbook), `import` (rows, mode replace | append, name).
New (app-only; the web's requests answer exactly as before):
- **`api.php`** (`site/app-dash.php`; read only; every action takes `f`, the filters as JSON: m months, z zones, s states, r regional offices, i items, os order statuses, ps, q search; a month that is not in the data is dropped). The server reads what "sales" gives this user (same rows, same column access: `salesPayload()`, which "sales" now also uses) and works the page out as the web's browser does:
  - **`dash_view`**: `filters` (options and labels), `selected`, `active_month`, `month_label`, `metrics` (tiles: key, label, value, sub, tone, the Excel key / arg), `targets`, `mom`, `charts` (daily / cumulative, state, product, product by day, regional office, trend, heatmap: labels, series, colours, tips), `top` (outlets), `orders`, `raw_count`, `raw_count_text`, `rev`, `sig`.
  - **`dash_sig`**: {sig} only: the app checks it every 60 s and reloads when it changes (the web's 60 s refresh).
  - **`raw_view`** (sort, dir 1 | -1, limit; 300 by default): the Raw Data table: columns the user may see, rows as the web writes them, count, the "Show more" state.
  - **`outlet_dive`** (name): the outlet details window (meta, cards, rows).
  - **`dash_csv`** (kind = raw for Raw Data): the CSV the web downloads (BOM, same name).
  - **`dash_report`** (key, arg): the web's Excel reports (`dash-reports.js`): mtd, item (arg = the item), outlets, proj, transit, delivered, targets, mom, daily, state, product, productDaily, ro, trend, heatmap, top, data, full. 422 "Unknown report." for another key.
  - **`exec_html`**: {html, title, parts}: the Executive Summary page the web prints, and the same page as data (`parts`: title, sub, brand, kpis [{label, value}], targets [{scope, target, actual, pct, tone green | orange | red}], zones / states [{name, vol, share}], top [{rank, outlet, state, ro, vol}], footer; texts as the page shows them). The app draws `HPCL_DEF_Executive_Summary.pdf` from `parts` (turning the HTML into a PDF through a WebView never finished on Android).
- **`orders.php dash_pending_xlsx`**: the Dashboard's "Orders pending approval" Excel (the same list the web reads with `list&status=pending`); allowed to the HPCL Super Admin like `list`.
- **`mis.php read_upload`** (POST multipart `file`, csrf; MIS editors only, else 403): the Excel / CSV read as mis.js reads it in the browser (`site/app-mis.php`): {file, sheet, sheets, rows, skipped, months, missing, view (the texts of the import window)}. 422 with the web's words (not an Excel file, larger than 15 MB, no sheet with the MIS columns, no row with a valid date, too many rows). Nothing is saved: the app then sends the rows with the web's `import`.
- The Dashboard, Executive Summary and Raw Data PDFs are made on the phone from these answers (data, not a screenshot of the page).

Checked by `main/tools/admin_compare/dash_compare.py` (8,859 comparisons) and `mis_compare.py` (247): the real web page in WebKit against the server, 0 differences; and by the contract check (per role; anonymous calls refused with 401).

### 6.6h Data Entry and the Admin tab (Phase 11, implemented 10 Dec 2026). Captured: yes
Additive. The web works these out in the browser (index.html); the app asks the server, which works them out with the web's own rules (`site/app-entry.php`, and `admin_view` in `site/app-dash.php`). Saving uses the web's existing api.php actions unchanged: `ro_lookup`, `add_pending`, `my_pending`, `edit_pending`, `delete_pending`, `pending_count`, `add`, `update`, `delete`, `save_note`, `get_targets`, `save_target`, `audit_log`; accounts with auth.php `list_users`, `add_user`, `update_user_access`, `update_user_password`, `delete_user`.
- **`api.php entry_form`** (GET, page = entry | admin; 400 "Unknown page." for another): page=entry for the "entry" role, page=admin for the Rohan Energy Super Admin; anyone else 403 {error: "Access denied"} (api.php's own error form), signed out 401.
  - Both: {page, lists {outlets, districts, sales_areas, ro_codes} (the web's suggestions: the user's own sales rows, so an operator with none gets empty lists), today_free (false: the Data Entry date is today; true: the Admin tab may pick any date), form {states, zones, ros, items, state_zone, state_ro, all_ros}}.
  - page=entry adds queue_edit {states, zones, ros, items} (the choices of the queue's edit row).
  - page=admin adds edit {states, zones, ros, items, order_status, payment_status} (the edit row), bulk {fields [{value, label}], values} (Order / Payment Status for the ticked rows), cols [{key, label}] (column permissions), roles / new_roles [{value, label}], scope {zone, state, ro} (the access choices of each role).
- **`api.php entry_dup`** (POST {rows: [{outlet, date, vol}]}, csrf; the "entry" role): {dup: [bool]}, the web's checkDuplicate for each row.
- **`api.php entry_read_upload`** (POST {name, data: base64}, csrf; the "entry" role): the Excel / CSV read as the web's entryProcessFile reads it (the sheet "SECONDARY RO_BZR Wise ", else "SALES_DATA", else the first; the heading row; the same columns): {rows (the 21 fields the web keeps), dup, message "N rows loaded from file (M possible duplicates)"}, or {error} with the web's words ("No header row found in file", "No valid rows found in file", "File error: ..."). 422 when no file / larger than 15 MB. Nothing is saved: the app then sends each row with `add_pending`. (JSON with base64, not multipart: api.php reads the security token from the JSON body.)
- **`api.php admin_view`** (GET f (the dashboard's filters, as dash_view), limit (300 by default); the Rohan Energy Super Admin, else 403): the Admin tab's "All entries": {cols (the user's visible columns), rows [{id, outlet, notes, state_class, cells (as the web writes them), row (the fields, for edit and bulk)}], ids (every id of the selection, for "tick all"), count, count_text, shown, more_text, month_label, filters, sig (= dash_sig)}. Rows that came from orders are left out, as on the web.

Checked by `main/tools/admin_compare/entry_compare.py` (156 comparisons: the form, 16 upload files, the table with 10 filter sets): the real web page in WebKit against the server, 0 differences; and by the contract check (per role, cookie and token; refused without the security token; anonymous 401).

### 6.6a Still to come (later phases)
Nothing from the list of 4 Dec 2026: push sending was added on 21 Dec 2026 (below).

**Push messages** (`app-push.php`, FCM HTTP v1; on when `config.php` defines `FCM_SERVICE_ACCOUNT`). Data: `{title, body, type, id, nid}` (`nid`: the history row(s) it stands for, comma separated); `type` is `order` (with the order's `id`), `approvals`, `orders`, `returns`, `purchase` or `dpo`. Android gets data only (the app draws it), iOS also gets a `notification`. Who is told: `push-notifications.md`.

### 6.7 Deploying to cPanel (when you decide to)
Upload: `app-auth.php`, `app.php`, `app-js.php`, `app-docs.php`, `app-docs-fonts.php`, `app-docs-qr.php`, `app-sheet.php`, `app-report.php`, `app-orders.php`, `app-users.php`, `app-dash.php` (new), `app-mis.php` (new), `app-entry.php` (new), `auth.php`, `orders.php`, `api.php`, `mis.php`, `.htaccess` (changed). Nothing else (`tools/` stays on the Mac). The four new tables create themselves on first use (or run the files in `main/db/migrations/` once in phpMyAdmin). **Do not** set `APP_TEST_HOOKS` in the live `config.php`. Then test the web for every role and run the contract check against staging (`--allow-host`).

## 6.7 UPDATE 35 additions (17 Dec 2026, all additive)
- `orders.php?action=quote`: per line, optional `foc` (EA, digits), `final` (DLP incl. GST), `rate` (a saved draft's rate before GST) and `gst` (%), honoured only for users who may type them (`meta.rate_foc` and `quote.rate_foc` are true). Each answered line carries `foc_editable`, `manual_foc`, `final`, `gst` and `save` ({foc, rate, gst}: what `save` must send for that line, together with `item` and `ea` = `paid`; a line equal to the list price sends no rate / gst). Line errors come back in `errors` / `item_N` as before.
- `orders.php?action=save` / `submit`: when the form held HP DEF and TATA goods the answer also has `split: true` and `order2` (the TATA order); `order` is the HP DEF one.
- `orders.php?action=sap_template` (GET): the SAP Numbers "Sheet format" workbook (xlsx), editors only. `sap_list` takes `sales_area` and rows carry `sa_show`; `scope.sales_areas` lists each region's sales areas with counts. `sap_delete` {code} answers what the number is used by; with `confirm: 1` it deletes (Rohan Super Admin only; refused for an Admin account with `NO_DELETE_MSG`).
- Distributors (`orders.php`, distributor.php): `po_meta`, `po_list`, `po_create`, `po_decide`, `po_pay`, `po_upload`, `po_download`, `po_inventory`, `po_dist_list` / `po_dist_save` / `po_dist_delete`, `po_geo`, `po_profile` / `po_profile_save`, `po_password`. A Distributor's token session: user key `dist:<username>`; `auth.php check` returns `pages` (data pages, then dnew, dpo, dinv).
- `orders.php?action=meta`: `foc_edit`, `rate_foc`, `foc_ann` ({v, at}); `me.ast`, `me.ros`. `foc_page` answers `edit`; `foc_view` / `foc_template` / `foc_read` need `foc_edit`. `ordCaps().can.pay_balance`. User objects carry `nodelete` (an Admin account).
- `auth.php?action=list_sales_areas` and the app's `user_form` (ro): `sa_info` = region -> sales area -> {n: SAP numbers, d: up to 3 districts}.

## 7. Not in the app yet (later phases)
Nothing of the web's visible pages. Hidden on the web since 16 Nov 2026 and so not in the app: the Admin tab's Pending approvals, Upload Excel data and Working month cards (`list_pending`, `approve`, `reject`, `import` from that tab).
