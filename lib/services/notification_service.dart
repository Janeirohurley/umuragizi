import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import '../models/rappel.dart';
import '../services/database_service.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;
  static bool _initializationFailed = false;

  static Future<void> init() async {
    if (_isInitialized || _initializationFailed) return;

    try {
      // Initialize timezone database
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.local);

      const androidSettings = AndroidInitializationSettings('@drawable/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notifications.initialize(
        settings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );

      _isInitialized = true;
      debugPrint('Service de notifications initialisé avec succès');
    } catch (e) {
      _initializationFailed = true;
      debugPrint('Échec de l\'initialisation des notifications: $e');
    }
  }

  static void _onNotificationTap(NotificationResponse response) async {
    if (response.payload != null) {
      await _playAlarmSound();
    }
  }

  static Future<void> _playAlarmSound() async {
    try {
      await SystemSound.play(SystemSoundType.alert);
      HapticFeedback.vibrate();
    } catch (e) {
      // Ignore if sound/vibration fails
    }
  }

  /// Schedules a notification for a rappel.
  /// - If the rappel date is in the past: shows immediately.
  /// - If in the future: schedules with zonedSchedule (fires even if app is killed).
  static Future<void> scheduleReminderNotification(Rappel rappel) async {
    if (_initializationFailed) return;
    if (!_isInitialized) await init();
    if (_initializationFailed) return;

    if (rappel.dateRappel.isBefore(DateTime.now())) {
      await showImmediateNotification(rappel);
    } else {
      await _scheduleFutureNotification(rappel);
    }
  }

  /// Schedules a zoned notification that fires at the rappel's date.
  static Future<void> _scheduleFutureNotification(Rappel rappel) async {
    try {
      final scheduledDate = tz.TZDateTime.from(rappel.dateRappel, tz.local);

      // Don't schedule if date is in the past
      if (scheduledDate.isBefore(tz.TZDateTime.now(tz.local))) return;

      const androidDetails = AndroidNotificationDetails(
        'reminder_channel',
        'Rappels umuragizi',
        channelDescription: 'Notifications pour les rappels d\'animaux',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.alarm,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.critical,
      );

      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notifications.zonedSchedule(
        rappel.id.hashCode,
        'Rappel: ${rappel.titre}',
        rappel.description,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        payload: rappel.id,
      );

      debugPrint('Notification programmée pour ${rappel.titre} le ${rappel.dateRappel}');
    } catch (e) {
      debugPrint('Échec de la programmation de notification: $e');
    }
  }

  /// Cancels a notification and its recurring variants.
  static Future<void> cancelReminderNotification(String rappelId) async {
    if (_initializationFailed || !_isInitialized) return;

    try {
      await _notifications.cancel(rappelId.hashCode);

      // Cancel recurring notifications
      for (int i = 1; i <= 10; i++) {
        await _notifications.cancel(rappelId.hashCode + i);
      }
    } catch (e) {
      debugPrint('Failed to cancel notification: $e');
    }
  }

  /// Marks a rappel as complete and cancels its notification.
  static Future<void> markReminderComplete(String rappelId) async {
    await cancelReminderNotification(rappelId);
    await DatabaseService.marquerRappelComplete(rappelId);
  }

  /// Shows an immediate notification (used for overdue rappels).
  static Future<void> showImmediateNotification(Rappel rappel) async {
    if (_initializationFailed) return;
    if (!_isInitialized) await init();
    if (_initializationFailed) return;

    try {
      const androidDetails = AndroidNotificationDetails(
        'reminder_channel',
        'Rappels umuragizi',
        channelDescription: 'Notifications pour les rappels d\'animaux',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.alarm,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.critical,
      );

      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notifications.show(
        rappel.id.hashCode,
        'Rappel: ${rappel.titre}',
        rappel.description,
        details,
        payload: rappel.id,
      );

      await _playAlarmSound();
    } catch (e) {
      debugPrint('Failed to show notification: $e');
    }
  }

  /// Checks all active rappels and shows immediate notifications for overdue ones.
  static Future<void> checkAndNotifyDueReminders() async {
    if (_initializationFailed) return;

    final rappels = DatabaseService.getRappelsActifs();
    if (rappels.isEmpty) return;

    if (!_isInitialized) await init();
    if (_initializationFailed) return;

    final now = DateTime.now();

    for (final rappel in rappels) {
      if (!rappel.estComplete && rappel.dateRappel.isBefore(now)) {
        await showImmediateNotification(rappel);
      }
    }
  }

  /// Re-schedules all active rappels' notifications.
  /// Call this on app startup to ensure notifications are registered with the OS.
  static Future<void> rescheduleAllActiveNotifications() async {
    if (_initializationFailed) return;
    if (!_isInitialized) await init();
    if (_initializationFailed) return;

    final rappels = DatabaseService.getRappelsActifs();
    if (rappels.isEmpty) return;

    int scheduled = 0;
    for (final rappel in rappels) {
      if (!rappel.estComplete && rappel.dateRappel.isAfter(DateTime.now())) {
        await _scheduleFutureNotification(rappel);
        scheduled++;
      }
    }

    debugPrint('Re-programmation de $scheduled notifications actives');
  }
}
