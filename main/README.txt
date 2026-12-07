ROHAN ENERGY / HPCL ORDER PORTAL - TEST PACKAGE  (build of 23 Nov 2026, includes UPDATE 24)
==========================================================================================

1. Extract the WHOLE zip to a normal folder (e.g. Desktop). Do not run from inside the zip.
2. Double-click START.bat. First run takes 1-2 minutes (creates the database). Later runs take a few seconds.
   If Windows SmartScreen warns, click "More info" -> "Run anyway".
3. Your browser opens at   http://127.0.0.1:8100/index.html   (bookmark it).
4. When finished, double-click STOP.bat.

Everything is bundled (PHP 8.2 + MySQL 5.7). Nothing is installed except, if missing, the free Microsoft
Visual C++ runtimes (needs internet once). Windows 10/11 64-bit required.

BULK ORDER EXCEL FORMAT (1 Dec 2026)
  - "Download the sheet format" (Bulk order popup) now builds the file for the signed-in officer / outlet login: enter PO Date,
    SAP_CODE, Brand and ORDER Qty; outlet details, FOC, litres, rate (incl. GST) and amount fill in by themselves. The SAP_CODE
    and Brand cells have dropdowns; only the outlets that user may order for are listed. 20 L and 5 L products.
  - CHANGED: the PO Date of a bulk upload follows New Order: it must be today, except for the Rohan Energy super admin (today or
    earlier). The PO Date cell is a dropdown of the valid dates (Excel has no pop-up calendar without macros).
  - 5 L: ORDER Qty is the number of CARTONS (4 cans each), as on New Order; rate is per can; no FOC.
  - The file is a snapshot: download it again when outlets, prices or FOC change. It holds outlet GSTIN / PAN / phone.
  - CHANGED: bulk upload always takes the FOC from the FOC list. A different FOC Qty in the sheet is no longer used (the preview
    says so), also for sheets in the old format.
  - The Rohan Energy super admin has bulk order too (New Order tab). The HPCL super admin does not.

NEW IN THIS BUILD (UPDATE 24 - 1X5L cartons, Confirm payment step, Super Admin editing; includes UPDATE 18 to 23)
  - 1X5L (5 L can): ordered in CARTONS of 4 cans. New Order shows a cartons box; 5 cartons = 20 cans, priced at the DLP per can
    (440 incl. GST) x 20 = 8,800.00. No FOC on 1X5L. The minimum is separate (cartons for 1X5L, EA for 1X20L).
    Sales Order and Tax Invoice list CANS only (e.g. "80 NOS") with "(20 box)" under it for 1X5L.
  - Order flow after Transit: NEW step "Confirm payment". Rohan Super Admin, Zone Officer and Regional Officer press it on an
    approved order -> popup, the UTR / transaction id is MANDATORY (6-40 letters, digits, - _ / .). "Reject" needs a reason instead
    (no UTR). A rejected payment can still be confirmed later. The Proof of Delivery can only be uploaded after the payment is
    confirmed (the payment receipt is still needed too). Then the order goes on to Delivery Confirmed. HPCL officers only see it.
    Super Admin -> Permissions -> "Keep the Confirm payment step in the order flow": untick it and the step is skipped (no UTR,
    the POD follows the receipt); tick it again to bring the step back.
  - Inventory -> "Rates & GST %" card: set the DLP (incl. GST) and the GST % of every SKU (1X5L is per can). This preview already
    has the two 1X5L SKUs with DLP 440 and a minimum of 15 cartons.
  - Users & Zones (Rohan Super Admin only): Super Admins can be edited - user name, e-mail and phone. Two users may now share the
    same e-mail address.
  Test: place a 1X5L order as rohan_c1 (e.g. 5 cartons), approve as superadmin, Confirm payment with a UTR, upload receipt + POD.

EARLIER (UPDATE 21 - Outlet profiles + "SAP No." sign-in tab; includes UPDATE 18, 19 and 20)
  - Sign-in page has a third tab "SAP No.": the username is the outlet's SAP number.
  - Super Admin (and HPCL Zone Officers) get an "Outlet Profiles" tab: type a SAP number -> the outlet name, region and the
    HPCL Zone Officer it goes under show up and a password is suggested (outlet name in small letters, no spaces + _123) ->
    Create outlet profile. Excel upload ("Retail Outlet Details" layout with NAME and SAP_CODE columns) is in the tab too;
    the client's Excel is NOT bundled in this package.
  - An outlet is an HPCL Regional Officer login for ONE SAP number: same pages and actions as an HPCL Regional Officer
    (Dashboard, Raw Data, MIS, Pending Approvals, All Orders, New Order, SAP Numbers), but orders, approvals and the SAP list are
    limited to its own SAP number. Orders a Rohan officer places for that SAP number wait for the outlet's approval; the outlet's
    own orders go to the Super Admin; it can upload the payment receipt of its own approved orders.
  - To try it: log in as superadmin -> Outlet Profiles -> add a SAP number from the SAP Numbers tab -> sign out -> "SAP No." tab.

EARLIER (UPDATE 20 - FOC page, DLP price, one set of figures; includes UPDATE 18 and 19)
  - FOC tab (Super Admin): one pill per SKU. Press Edit to change the chart, tick rows to delete several at once,
    Add row, Upload Excel (the "New order formula sheet" layout), Sheet format (download), then Save (or Discard changes).
    HP DEF - 1X20L comes with the Nov 2026 chart (100 bought = 6 free, ...). The MRP is a reference only; the DLP (incl. GST,
    1,652) is the PRICE orders use (rate before GST = DLP / 1.18 = 1,400). "Set prices & GST %" takes the DLP too.
  - An officer orders 100: the order carries 100 + 6 FOC = 106 EA. Stock, quantity and MIS count 106.
    New Order page: rate 1,652.00, amount 1,65,200.00 (incl. GST) with the note "DLP 1,652.00 x 100 = 1,558.49 after FOC x 106".
    Sales Order and Tax Invoice: line 100 NOS 1,652.00 = 1,65,200.00, a second line "- FOC" 6 NOS with "FOC" in the Rate column
    (amount 0.00), then Taxable value 1,40,000.00 and IGST (included) 25,200.00, total 1,65,200.00.
  - Dashboard, Raw Data and MIS are one set of figures; MIS: tick rows + delete several, Upload Excel.
  - Super Admin (Rohan and HPCL) can place orders (New Order tab) and has an approval scope by STATE.
  - Admin "Add single entry" lists (state / zone / RO / item) are complete.

TEST LOGINS
  superadmin   Admin#12345     Super Admin (approves HPCL orders, permissions, users, inventory, all orders, MIS, SAP numbers)
  cz_manager   Legacy#12345    old-style zone user, dashboard only
  rohan_c1     Rohan#12345     Rohan officer, Central Zone      (rohan_c2 same password)
  hpcl_c1      Hpcl#12345      HPCL officer, Central Zone       (hpcl_c2 same password)
  hpcl_e1      Hpcl#12345      HPCL officer, East Central Zone
  rohan_e1     Rohan#12345     Rohan officer, East Central Zone
  rohan_n1     Rohan#12345     Rohan officer, North Central Retail (no HPCL officer: submit is blocked)
  Zone Officers and Regional Officers are not pre-made: log in as superadmin and create them (see test 7 below).

WHAT TO TEST
  1. Super Admin -> "Permissions" tab: three tick-boxes (HPCL may edit product rates / auto-generate the Tax Invoice /
     HPCL may upload the payment receipt). Save, then log in as the other users and see the effect.
  2. HPCL places an order (hpcl_c1) -> Super Admin approves it under "Pending Approvals" (newest on top).
     - Auto-generate ON: approving creates the Sales Order and the Tax Invoice (with QR code).
     - Auto-generate OFF: only the Sales Order is created; the Super Admin uploads the Tax Invoice file.
  3. Tax Invoice: Rohan officers (rohan_c1) AND the Super Admin get an "Edit invoice" button on an approved order with an
     auto-generated invoice (buyer, consignee, dates, vehicle, destination, item lines...). The edit is not shown in the
     status history. Once an order is completed (delivered) its invoice is locked.
  4. Receipt and Proof of Delivery (POD): the Super Admin, Zone Officers and Regional Officers can upload them on an order.
  5. Super Admin -> Review -> "Edit order & rates": the blue boxes with a pencil are the fields that can be changed.
  6. Refresh the browser on any page: you stay on the same page. Status changes, uploaded files and new orders appear
     within ~10 seconds without refreshing.
  7. Officers (NEW in this build)
       - As superadmin open the Admin / Team area: create a Zone Officer, then create Regional Officers UNDER that Zone Officer
         (the Super Admin can now create Regional Officers for any Zone Officer; pick the Zone Officer, one region and its districts).
       - Password fields everywhere (login, creating a profile, changing a password) have an eye button to show/hide.
       - Every user has a "Password" button in the top bar to change their own password (current password required).
       - A Regional Officer's new password becomes visible to their Zone Officer and the Super Admin; a Zone Officer's to the
         Super Admin. They can overwrite it with "Reset password". Accounts created before this build show "Not recorded"
         until the password is next set or changed.
  8. "RO Report" tab: per-Regional-Officer report. "SAP Numbers" tab: outlet list the Rohan side can edit (feeds order creation).
     "MIS" tab: the live 4-sheet Excel workbook (Rohan / Super Admin edit, HPCL view + download).
  9. Phone view: open the same link on a phone or a narrow browser window for Super Admin, Zone Officer and Regional Officer.
     Every page should fit the screen with no sideways scrolling; the top bar is two rows (logos + buttons, then the role line).
  Super Admin -> All Orders also holds 2,125 historical orders (refs HIST-xxxxxx) imported from the client's sheet.
  Before submitting a Rohan order, prices and GST % are already set (HP DEF - 1X20L: DLP 1,652.00 incl. 18% GST; Tata 20L 118.00; the two 1X5L SKUs 440.00 per can incl. GST); the minimum order is 20 EA (15 cartons for 1X5L).

RESET: to wipe all test orders and restore the original data, run STOP.bat, delete the "data" folder, run START.bat.
Users you create are kept in site\users.php and are NOT removed by that (delete them in the portal, or for a completely
clean start extract the zip again into a new folder).

TROUBLESHOOTING
  "Port already in use": another program uses port 3307 or 8100 - close it (or restart the PC) and retry.
  Anything else: send the files in the "logs" folder to Viraj.

CONFIDENTIAL: contains a copy of client data. Do not share outside the team.
