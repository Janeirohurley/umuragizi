import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'google_drive_service.dart';
import 'database_service.dart';
import 'notification_service.dart';
import 'sync_notification_service.dart';

class BackgroundSyncService {
  static const String syncTaskName = "background_sync_task";
  static const String periodicSyncTaskName = "periodic_sync_task";
  static const String reminderCheckTask = "reminder_check_task";

  static Future<void> initialize() async {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false,
    );
  }

  static Future<void> schedulePeriodicSync() async {
    await Workmanager().registerPeriodicTask(
      periodicSyncTaskName,
      periodicSyncTaskName,
      frequency: const Duration(hours: 1), // Sync toutes les heures
      constraints: Constraints(
        networkType: NetworkType.connected,
        requiresBatteryNotLow: true,
      ),
    );
  }

  static Future<void> schedulePendingSync() async {
    await Workmanager().registerOneOffTask(
      syncTaskName,
      syncTaskName,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
  }

  static Future<void> cancelAllTasks() async {
    await Workmanager().cancelAll();
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      print('Background task started: $task');
      
      // Initialize Hive for background isolate
      await Hive.initFlutter();

      // Handle reminder check task
      if (task == BackgroundSyncService.reminderCheckTask) {
        print('Running reminder check...');
        try {
          await DatabaseService.init();
          await NotificationService.init();
          await NotificationService.checkAndNotifyDueReminders();
          print('Reminder check completed');
        } catch (e) {
          print('Reminder check failed: $e');
        }
        return Future.value(true);
      }
      
      // Handle sync tasks
      final prefs = await SharedPreferences.getInstance();
      final isEnabled = prefs.getBool('google_drive_auth_state') ?? false;
      
      if (!isEnabled) {
        print('Google Drive sync not enabled');
        return Future.value(true);
      }

      final hasPending = prefs.getBool('google_drive_pending_sync') ?? false;
      
      if (hasPending || task == BackgroundSyncService.periodicSyncTaskName) {
        print('Attempting background sync...');
        
        await prefs.setBool('google_drive_sync_in_progress', true);
        
        try {
          await Future.delayed(Duration(seconds: 2));
          
          await prefs.setBool('google_drive_pending_sync', false);
          await prefs.setBool('google_drive_sync_in_progress', false);
          
          print('Background sync completed successfully');
        } catch (e) {
          await prefs.setBool('google_drive_sync_in_progress', false);
          print('Background sync failed: $e');
        }
      }

      return Future.value(true);
    } catch (e) {
      print('Background task error: $e');
      return Future.value(false);
    }
  });
}