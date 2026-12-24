import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  FirebaseMessaging? _fcm;
  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();

  String? _deviceToken;
  String? get deviceToken => _deviceToken;

  void Function(String route, Map<String, String>? params)? onNotificationTap;

  /// Safe to call unconditionally at app startup even when Firebase native
  /// config (google-services.json / GoogleService-Info.plist) is missing:
  /// every step that depends on it is wrapped so a misconfigured or absent
  /// Firebase project degrades to "notifications disabled" instead of
  /// crashing app boot.
  Future<void> initialize() async {
    try {
      _fcm = FirebaseMessaging.instance;
      // Native FCM / local-notification plugin paths are device-only.
      // coverage:ignore-start
      await _initLocalNotifications();
      await _requestPermission();
      await _getToken();
      _setupHandlers();
      // coverage:ignore-end
    } catch (error) {
      debugPrint('NotificationService.initialize skipped: $error');
    }
  }

  // coverage:ignore-start
  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _local.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: (response) {
        _handleTap(response.payload);
      },
    );
  }

  Future<void> _requestPermission() async {
    final settings = await _fcm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      debugPrint('Notification permission not granted');
    }
  }

  Future<void> _getToken() async {
    _deviceToken = await _fcm!.getToken();
    if (kDebugMode) debugPrint('FCM Token: $_deviceToken');
    // The user may have signed in before the token was there. The server
    // refuses this without a session, which is fine.
    unawaited(_registerDeviceToken());
    _fcm!.onTokenRefresh.listen((token) {
      _deviceToken = token;
      _registerDeviceToken();
    });
  }

  void _setupHandlers() {
    FirebaseMessaging.onMessage.listen(_showLocalNotification);

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleTap(jsonEncode(message.data));
    });

    FirebaseMessaging.onBackgroundMessage(_backgroundHandler);
  }

  @pragma('vm:entry-point')
  static Future<void> _backgroundHandler(RemoteMessage message) async {
    debugPrint('Background message: ${message.notification?.title}');
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    final androidDetails = AndroidNotificationDetails(
      'reloop_default',
      'ReLoop Notifications',
      channelDescription: 'Notifikasi ReLoop',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await _local.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: jsonEncode(message.data),
    );
  }
  // coverage:ignore-end

  void _handleTap(String? payload) {
    if (payload == null) return;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      final route = data['route'] as String?;
      final params = (data['params'] as Map<String, dynamic>?)
          ?.map((k, v) => MapEntry(k, v.toString()));
      if (route != null && onNotificationTap != null) {
        onNotificationTap!(route, params);
      }
    } catch (_) {}
  }

  /// Test-only helpers for covering tap/token registration without FCM.
  @visibleForTesting
  void debugHandleTap(String? payload) => _handleTap(payload);

  @visibleForTesting
  set debugDeviceToken(String? token) => _deviceToken = token;

  Future<void> registerDeviceToken() async {
    if (_deviceToken == null) return;
    await _registerDeviceToken();
  }

  Future<void> _registerDeviceToken() async {
    if (_deviceToken == null) return;
    try {
      await ApiClient.dioForNotification?.post('/api/devices/register', data: {
        'token': _deviceToken,
        'platform': defaultTargetPlatform == TargetPlatform.android ? 'android' : 'ios',
      });
    } catch (_) {}
  }

  void setApiClient(ApiClient api) {
    ApiClient.dioForNotification = api.dio;
  }

  Future<void> unregisterDeviceToken() async {
    if (_deviceToken == null) return;
    try {
      await ApiClient.dioForNotification?.post('/api/devices/unregister', data: {
        'token': _deviceToken,
      });
    } catch (_) {}
  }
}
