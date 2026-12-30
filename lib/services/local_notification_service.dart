import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/app_config.dart';

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const AndroidNotificationChannel _notifChannel =
      AndroidNotificationChannel(
    AppConfig.alarmChannelId,
    AppConfig.alarmChannelName,
    description: 'Peringatan saat pangkalan yang Anda ikuti membagikan gas.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    showBadge: true,
  );

  Future<void> init() async {
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_notifChannel);

      await android?.requestNotificationsPermission();
      _ready = true;
    } catch (e) {
      debugPrint('LocalNotificationService.init gagal: $e');
    }
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_ready) return;
    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          AppConfig.alarmChannelId,
          AppConfig.alarmChannelName,
          channelDescription:
              'Peringatan saat pangkalan yang Anda ikuti membagikan gas.',
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          playSound: true,
          enableVibration: true,
          ticker: 'SiGas',
          styleInformation: BigTextStyleInformation(body),
        ),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('LocalNotificationService.show gagal: $e');
    }
  }
}
