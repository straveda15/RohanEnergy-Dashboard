# Push notifications (Firebase Cloud Messaging)

Added 21 Dec 2026. Android is done in source and builds; not yet tried on a phone or emulator with a real Firebase project. iPhone: see the end.

## 1. Firebase console (once, about 10 minutes)

1. Open https://console.firebase.google.com, **Create a new Firebase project**, name `Rohan Portal`. Google Analytics is not needed (switch it off). Create.
2. In the project, **Add app -> Android**, three times, with exactly these package names (nickname as you like). On each: **Register app**, then skip the download and SDK steps (Next, Next, Continue to console). No SHA-1 is needed.
   - `com.rohanenergy.portal.dev`
   - `com.rohanenergy.portal.staging`
   - `com.rohanenergy.portal`
3. Gear icon -> **Project settings -> General -> Your apps**: download **google-services.json** (after all three are registered: the one file holds all of them).
4. **Project settings -> Service accounts -> Generate new private key**: this downloads the server's key file.
5. **Project settings -> Cloud Messaging**: "Firebase Cloud Messaging API (V1)" should say Enabled.

## 2. Where the two files go

There is no `.env` file in this project.

| File | Goes to | Secret? |
|---|---|---|
| `google-services.json` | `app/android/app/google-services.json` | Not in git (`app/.gitignore`) |
| the private key (rename to `firebase-service-account.json`) | **outside** the project and outside `public_html` | **Yes.** Never commit, e-mail or share it. |

Then one line in the server's `config.php`:

```php
// this computer (local-dev\site\config.php)
define('FCM_SERVICE_ACCOUNT', 'C:/Users/<you>/RohanSecrets/firebase-service-account.json');

// cPanel
define('FCM_SERVICE_ACCOUNT', '/home/<cpanel user>/rohan-secrets/firebase-service-account.json');
```

Without the line nothing is pushed (the bell's history is still kept). A key file inside the web folder is refused (it could be downloaded). The server writes its Google sign-in token next to the key (`...json.token`).

## 3. Server files

`app-push.php` (new), `orders.php`, `distributor.php`, `app.php`, `app-auth.php`. The live server also needs the app's other files (`app.php`, `app-*.php`, and the app's versions of `auth.php`, `api.php`, `mis.php`: list in `api-contract.md` 6.7); the web upload packages do not include all of them.

PHP needs `curl` and `openssl`.

## 4. Who is told what

| When | Who | Tap opens |
|---|---|---|
| An order is submitted | the officers / super admins who can approve it | the order |
| An order is approved or rejected | the person who placed it | the order |
| A return is asked for | those who may decide returns | Returns |
| A return is decided | the person who asked | the order |
| A Purchase Order is placed | Rohan Energy Super Admins | Purchase Orders |
| A Purchase Order is approved or rejected | its Distributor | Purchase Orders |

Since 28 Dec 2026 the person who did the action is told too when it concerns them (e.g. they place an order they may approve themselves); the More > App settings page has a test button (app.php push_test). Several of a kind in one go (a split order, a bulk upload) make one summary. No amounts in the text. Payment and delivery steps send nothing.

### The bell

Every notification is also kept in the app's bell (all pages, top right), for each account that has used the app, also when it was signed out or had
notifications switched off at the time. 90 days, newest 50 shown. Tapping the phone's notification or the row marks it read, and reading in the app
removes it from the phone's tray. Swiping it away leaves it unread. Table `portal_app_notifications` (made on first use;
`main/db/migrations/2026-12-21_app_notifications.sql`). The web's Activity bell is a different thing; in the app that log is in the Admin tab.

## 5. Try it on the emulator

The Pixel_8 emulator has Google Play, so it can receive.

1. Put both files in place and add the `config.php` line.
2. Stop `flutter run` and start it again (a hot reload is not enough), sign in, **Allow** notifications.
3. In the browser on the local portal, sign in as someone else and place an order this user must approve (or approve one they placed).
4. Try with the app open, in the background, and swiped away.

Nothing arrives? Look at `local-dev\php_errors.log` for lines starting `app-push:`. The app's console says `Push notifications are off: ...` when `google-services.json` is missing or wrong. A phone is registered when `portal_app_devices` has a row for it.

Force-stopping the app (Settings -> Force stop) stops notifications until it is opened again; some phone makers' battery savers do the same when an app is swiped away.

## 6. iPhone (later, needs a Mac and a paid Apple developer account)

Add an iOS app in Firebase (the bundle ids), put `GoogleService-Info.plist` into the Xcode project, upload the Apple push key (`.p8`) under Project settings -> Cloud Messaging, and switch on Push Notifications and Background Modes (remote notifications) in Xcode. The Dart and server code already handle iPhones; none of it is tested on iOS. An iPhone notification shows the app icon.

## How it works (for the next developer)

- App: `lib/features/push/`. After sign-in it calls `app.php device_register`. `lib/features/notifications/` is the bell (`app.php notifications`, `notifications_read`). Android messages are **data only** and the app draws them, so the logo shows in every state. Small icon `ic_stat_rohan` (white shape), large icon `rohan_logo_large`, channel `rohan_orders`.
- Server: `app-push.php`. `ordLogEvent` / `poLog` queue the event; after the answer is sent it re-reads the database and picks recipients with `ordScope` / `ordAwaitCond` / `ordRetMayDecide`, then calls FCM HTTP v1.
- Sign-out deletes the phone on the server with the sign-in. Phones of signed-out, expired or password-changed sign-ins get nothing.
