import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'agent_client.dart';
import 'vault.dart';

// ------------------------------------------------------------------
// SignalHub — Firebase Messaging + local presentation.
//
// Push targets:
//   cold-start tap  -> stashed to the vault, consumed by BootGate
//   warm tap        -> handed straight to the live portal (never stashed)
//   foreground push -> shown as a local notification, tap re-routes live
//
// Everything is wrapped defensively: with no Firebase config the app
// still runs, simply without push.
// ------------------------------------------------------------------

const String _channelId = 'lava_alerts_channel';
const String _channelName = 'Lava Alerts';
const String _iconRes = '@drawable/ic_notification';

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  // OS renders the tray entry; the tap is picked up on resume/cold-start.
}

class SignalHub {
  SignalHub(this._vault);

  final Vault _vault;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fcm;
  String? _token;
  bool _ready = false;

  /// Delivers a URL to the live portal (warm taps / foreground taps).
  void Function(String url)? onLiveTarget;

  /// Fires when the FCM token rotates.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> start() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
      _fcm = FirebaseMessaging.instance;

      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
      await _configureLocal();

      _token = await _fcm!.getToken();
      _fcm!.onTokenRefresh.listen((t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final initial = await _fcm!.getInitialMessage();
      if (initial != null) _onColdTap(initial);

      _ready = true;
    } catch (_) {
      // No push without Firebase — the app carries on.
    }
  }

  Future<void> _configureLocal() async {
    const androidInit = AndroidInitializationSettings(_iconRes);
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null) return;
        try {
          final map = jsonDecode(payload) as Map<String, dynamic>;
          final url = map['url'] as String?;
          if (url != null && url.isNotEmpty) onLiveTarget?.call(url);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'Fresh drops and reminders',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Ask for the system push permission. Records an OS-level denial so
  /// the promo stage is never shown again for a case it cannot satisfy.
  Future<bool> askPermission() async {
    if (_fcm == null) return false;
    final settings = await _fcm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final status = settings.authorizationStatus;
    final granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
    await _vault.setPromoGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _vault.setPromoOsBlocked();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final note = message.notification;
    if (note == null || !Platform.isAndroid) return;

    final imageUrl = note.android?.imageUrl;
    AndroidNotificationDetails? details;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      final bytes = await _fetchBytes(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _iconRes,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      _channelId,
      _channelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _iconRes,
    );

    final payload = message.data.isNotEmpty ? jsonEncode(message.data) : null;
    await _local.show(
      note.hashCode,
      note.title,
      note.body,
      NotificationDetails(android: details),
      payload: payload,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) _vault.stashPushTarget(url);
  }

  void _onWarmTap(RemoteMessage message) {
    final url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) onLiveTarget?.call(url);
  }

  Future<Uint8List?> _fetchBytes(String url) async {
    try {
      final resp = await AgentClient.instance
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) return resp.bodyBytes;
    } catch (_) {}
    return null;
  }
}
