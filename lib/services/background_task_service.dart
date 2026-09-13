import 'package:flutter/foundation.dart';
import '../services/notification_service.dart';
import '../services/database_service.dart';

class BackgroundTaskService {
  /// In-app periodic check as fallback for Workmanager.
  /// The main OS-level scheduling is handled by Workmanager via BackgroundSyncService.
  static void startPeriodicCheck() {
    final rappelsActifs = DatabaseService.getRappelsActifs();
    if (rappelsActifs.isEmpty) {
      debugPrint('Aucun rappel actif - service de background non démarré');
      return;
    }
    debugPrint('Service de background démarré - ${rappelsActifs.length} rappels actifs');
  }

  static void stopPeriodicCheck() {
    debugPrint('Service de background arrêté');
  }

  static void resumeFromBackground() {
    final rappelsActifs = DatabaseService.getRappelsActifs();
    if (rappelsActifs.isNotEmpty) {
      NotificationService.checkAndNotifyDueReminders();
    }
  }

  static void onReminderAdded() {
    // No-op: Workmanager handles periodic checks
  }

  static void onReminderCompleted() {
    // No-op: Workmanager handles periodic checks
  }
}
