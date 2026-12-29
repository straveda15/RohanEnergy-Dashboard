import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/storage/token_store.dart';
import '../../core/util/downloads.dart';
import 'push_service.dart';

/// Android resources (android/app/src/main/res): the white logo shape for the status bar, the colour logo shown in the notification.
const _smallIcon = 'ic_stat_rohan';
const _largeIcon = 'rohan_logo_large';

/// The same id as in AndroidManifest.xml (used when a message is sent from the Firebase console to try things out).
const _channel = AndroidNotificationChannel('rohan_orders', 'Orders and approvals',
    description: 'Orders, returns and Purchase Orders that need you or were decided', importance: Importance.high);

/// Finished downloads have their own channel, so a user can silence them without losing the order notifications.
const _downloads = AndroidNotificationChannel('rohan_downloads', 'Downloads', description: 'Files saved to the phone');

/// A notification's number in the tray: its history row, so reading the row in the app can remove it.
int _trayId(int nid) => nid.remainder(0x7fffffff);

const _initSettings = InitializationSettings(
  android: AndroidInitializationSettings(_smallIcon),
  iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
);

/// Android draws the notification itself from the message's data, so that the company logo shows whether the app is open or not.
/// (An iPhone gets a ready notification from the server.)
Future<void> _show(FlutterLocalNotificationsPlugin local, Map<String, dynamic> data) async {
  if (!Platform.isAndroid) return;
  final title = data['title'], body = data['body'];
  if (title is! String || body is! String) return;
  // signed out on this phone (also when the server could not be told, e.g. offline): show nothing
  try {
    if (await SecureTokenStore().read() == null) return;
  } catch (_) {/* storage not readable right now: show it */}
  final nids = PushTap.fromData(data)?.nids ?? const [];
  await local.show(
    id: nids.isNotEmpty ? _trayId(nids.first) : DateTime.now().millisecondsSinceEpoch.remainder(0x7fffffff),
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        icon: _smallIcon,
        largeIcon: const DrawableResourceAndroidBitmap(_largeIcon),
        color: const Color(0xFF1A56DB),
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
      ),
    ),
    payload: jsonEncode({'type': data['type'], 'id': data['id'], 'nid': data['nid']}),
  );
}

/// A message while the app is closed or in the background: Android runs this on its own, without the app's screens.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  final local = FlutterLocalNotificationsPlugin();
  await local.initialize(settings: _initSettings);
  await _show(local, message.data);
}

class FirebasePushService implements PushService {
  final _local = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<PushTap>.broadcast();
  final _tokens = StreamController<String>.broadcast();
  final _received = StreamController<void>.broadcast();
  Future<bool>? _started;

  @override
  Future<bool> start() => _started ??= _start();

  Future<bool> _start() async {
    try {
      await Firebase.initializeApp(); // reads google-services.json (GoogleService-Info.plist); throws when the build has none
      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      await _local.initialize(settings: _initSettings, onDidReceiveNotificationResponse: (r) => _tapped(r.payload));
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_channel);
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

      FirebaseMessaging.onMessage.listen((m) async {
        await _show(_local, m.data);
        _received.add(null);
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_opened);
      // the token API (deprecated for the newer "installation ID" registration, which has to be switched on): the server sends to tokens
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh.listen(_tokens.add);

      // the tap that opened the app
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _tapped(launch!.notificationResponse?.payload);
      final first = await FirebaseMessaging.instance.getInitialMessage();
      if (first != null) _opened(first);
      return true;
    } catch (e) {
      debugPrint('Push notifications are off: $e');
      return false;
    }
  }

  void _opened(RemoteMessage m) {
    final t = PushTap.fromData(m.data);
    if (t != null) _taps.add(t);
  }

  void _tapped(String? payload) {
    if (payload == null) return;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      if (data['type'] == 'download') {
        openDownload('${data['uri']}', '${data['mime']}');
        return;
      }
      final t = PushTap.fromData(data);
      if (t != null) _taps.add(t);
    } catch (_) {/* not one of ours */}
  }

  /// "Download complete" for a file the app just saved; tapping it opens the file.
  Future<void> downloaded(String name, String? uri, String mime) async {
    if (!Platform.isAndroid || !await start()) return;
    await _local.show(
      id: 0x40000000 + DateTime.now().millisecondsSinceEpoch.remainder(0x3fffffff), // clear of the order notifications' numbers
      title: 'Download complete',
      body: '$name · saved to Downloads',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(_downloads.id, _downloads.name,
            channelDescription: _downloads.description, icon: _smallIcon, color: const Color(0xFF1A56DB)),
      ),
      payload: uri == null ? null : jsonEncode({'type': 'download', 'uri': uri, 'mime': mime}),
    );
  }

  @override
  Future<void> askPermission() async {
    await FirebaseMessaging.instance.requestPermission();
  }

  @override
  Future<bool> allowed() async => (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus == AuthorizationStatus.authorized;

  @override
  // ignore: deprecated_member_use
  Future<String?> token() => FirebaseMessaging.instance.getToken();

  @override
  Stream<String> get tokenChanges => _tokens.stream;

  @override
  Stream<PushTap> get taps => _taps.stream;

  @override
  Stream<void> get received => _received.stream;

  @override
  Future<void> clear(List<int> nids) async {
    if (!await start()) return;
    for (final n in nids) {
      await _local.cancel(id: _trayId(n));
    }
  }

  @override
  Future<void> clearAll() async {
    if (await start()) await _local.cancelAll();
  }
}
