import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/database_service.dart';
import 'notification_service.dart';

class ReminderGeneratorService {
  static const _uuid = Uuid();

  // ─── Vaccination schedules by species ──────────────────────────
  // Key: species name, Value: (firstVaccMonths, boosterIntervalMonths)
  static const Map<String, ({int firstMonths, int boosterInterval})> _vaccinationSchedule = {
    'Bovin': (firstMonths: 3, boosterInterval: 12),
    'Ovin': (firstMonths: 2, boosterInterval: 12),
    'Caprin': (firstMonths: 2, boosterInterval: 12),
    'Porcin': (firstMonths: 1, boosterInterval: 12),
    'Volaille': (firstMonths: 0, boosterInterval: 6),
    'Équin': (firstMonths: 4, boosterInterval: 12),
    'Lapin': (firstMonths: 2, boosterInterval: 12),
  };

  // ─── Deworming schedules by species ────────────────────────────
  // Key: species name, Value: (firstDewormMonths, intervalMonths)
  static const Map<String, ({int firstMonths, int interval})> _vermifugeSchedule = {
    'Bovin': (firstMonths: 2, interval: 3),
    'Ovin': (firstMonths: 1, interval: 2),
    'Caprin': (firstMonths: 1, interval: 2),
    'Porcin': (firstMonths: 1, interval: 2),
    'Volaille': (firstMonths: 1, interval: 2),
    'Équin': (firstMonths: 3, interval: 3),
    'Lapin': (firstMonths: 2, interval: 2),
  };

  // ─── Weighing schedule: which species need monthly weigh-in ────
  static const Set<String> _weighingSpecies = {'Bovin', 'Ovin', 'Caprin', 'Porcin', 'Équin'};

  // ══════════════════════════════════════════════════════════════
  // Feature 1: Auto-generate initial reminders for a new animal
  // ══════════════════════════════════════════════════════════════

  /// Generates vaccination, deworming, and weighing reminders for a newly added animal.
  /// Returns the number of reminders created.
  static int genererRappelsInitiaux(Animal animal) {
    int count = 0;

    // ── Vaccination reminders ──
    final vaccSchedule = _vaccinationSchedule[animal.espece];
    if (vaccSchedule != null) {
      final firstVaccDate = DateTime(
        animal.dateNaissance.year,
        animal.dateNaissance.month + vaccSchedule.firstMonths,
        animal.dateNaissance.day,
      );

      // If first vaccination is in the future (animal is young), schedule it
      if (firstVaccDate.isAfter(DateTime.now())) {
        _creerRappelSiAbsent(
          animalId: animal.id,
          titre: 'Vaccination initiale',
          description: 'Première vaccination de ${animal.nom}',
          dateRappel: firstVaccDate,
          type: 'Vaccination',
        );
        count++;
      }

      // Annual booster reminders (for the next 2 years)
      for (int yearOffset = 1; yearOffset <= 2; yearOffset++) {
        final boosterDate = firstVaccDate.add(Duration(days: 365 * yearOffset));
        if (boosterDate.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: animal.id,
            titre: 'Rappel vaccination',
            description: 'Rappel annuel de vaccination pour ${animal.nom}',
            dateRappel: boosterDate,
            type: 'Vaccination',
          );
          count++;
        }
      }
    }

    // ── Deworming reminders ──
    final vermSchedule = _vermifugeSchedule[animal.espece];
    if (vermSchedule != null) {
      final firstDewormDate = DateTime(
        animal.dateNaissance.year,
        animal.dateNaissance.month + vermSchedule.firstMonths,
        animal.dateNaissance.day,
      );

      // Schedule recurring deworming every N months for the next 2 years
      DateTime nextDate = firstDewormDate;
      final deadline = DateTime.now().add(const Duration(days: 730)); // 2 years max

      while (nextDate.isBefore(deadline)) {
        if (nextDate.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: animal.id,
            titre: 'Vermifuge',
            description: 'Traitement vermifuge pour ${animal.nom}',
            dateRappel: nextDate,
            type: 'Vermifuge',
          );
          count++;
        }
        nextDate = nextDate.add(Duration(days: vermSchedule.interval * 30));
      }
    }

    // ── Weighing reminders (monthly for applicable species) ──
    if (_weighingSpecies.contains(animal.espece)) {
      // Only schedule if animal is at least 1 month old
      if (animal.ageEnMois >= 1) {
        final nextWeighDate = _prochainPremierDuMois();
        if (nextWeighDate.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: animal.id,
            titre: 'Pesée mensuelle',
            description: 'Pesée de suivi pour ${animal.nom}',
            dateRappel: nextWeighDate,
            type: 'Soin spécifique',
          );
          count++;
        }
      }
    }

    debugPrint('Rappels initiaux générés pour ${animal.nom}: $count rappels');
    return count;
  }

  // ══════════════════════════════════════════════════════════════
  // Feature 2: Auto-generate health follow-up reminders
  // ══════════════════════════════════════════════════════════════

  /// Generates follow-up reminders after a health event is recorded.
  /// Returns the number of reminders created.
  static int genererRappelsSante(Sante sante, String animalNom) {
    int count = 0;

    switch (sante.type) {
      case 'traitement':
        // Follow-up 14 days after treatment
        final followUpDate = sante.date.add(const Duration(days: 14));
        if (followUpDate.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: sante.animalId,
            titre: 'Contrôle fin de traitement',
            description: 'Vérifier l\'efficacité du traitement pour $animalNom',
            dateRappel: followUpDate,
            type: 'Soin spécifique',
          );
          count++;
        }
        break;

      case 'maladie':
        // Short-term follow-up: 7 days
        final shortFollowUp = sante.date.add(const Duration(days: 7));
        if (shortFollowUp.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: sante.animalId,
            titre: 'Suivi post-maladie',
            description: 'Contrôle de rétablissement pour $animalNom',
            dateRappel: shortFollowUp,
            type: 'Visite vétérinaire',
          );
          count++;
        }

        // Long-term follow-up: 30 days
        final longFollowUp = sante.date.add(const Duration(days: 30));
        if (longFollowUp.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: sante.animalId,
            titre: 'Contrôle rétablissement',
            description: 'Contrôle complet post-maladie pour $animalNom',
            dateRappel: longFollowUp,
            type: 'Visite vétérinaire',
          );
          count++;
        }
        break;

      case 'vaccination':
        // Annual vaccination reminder
        final nextVaccDate = DateTime(
          sante.date.year + 1,
          sante.date.month,
          sante.date.day,
        );
        if (nextVaccDate.isAfter(DateTime.now())) {
          _creerRappelSiAbsent(
            animalId: sante.animalId,
            titre: 'Rappel vaccination',
            description: 'Rappel annuel de vaccination pour $animalNom',
            dateRappel: nextVaccDate,
            type: 'Vaccination',
          );
          count++;
        }
        break;

      default:
        // 'visite' and 'autre': no auto-reminders
        break;
    }

    if (count > 0) {
      debugPrint('Rappels santé générés pour $animalNom: $count rappels');
    }
    return count;
  }

  // ══════════════════════════════════════════════════════════════
  // Helpers
  // ══════════════════════════════════════════════════════════════

  /// Creates a reminder only if no identical one exists (prevents duplicates).
  static void _creerRappelSiAbsent({
    required String animalId,
    required String titre,
    required String description,
    required DateTime dateRappel,
    required String type,
  }) {
    // Check if an identical non-deleted rappel already exists
    final existing = DatabaseService.getRappelsParAnimal(animalId).where(
      (r) => r.titre == titre && !r.estComplete && !r.deleted,
    );
    if (existing.isNotEmpty) return;

    final rappel = Rappel(
      id: _uuid.v4(),
      animalId: animalId,
      titre: titre,
      description: description,
      dateRappel: dateRappel,
      type: type,
    );

    DatabaseService.ajouterRappel(rappel);
    NotificationService.scheduleReminderNotification(rappel);
  }

  /// Returns the first day of the next month.
  static DateTime _prochainPremierDuMois() {
    final now = DateTime.now();
    if (now.month == 12) {
      return DateTime(now.year + 1, 1, 1);
    }
    return DateTime(now.year, now.month + 1, 1);
  }
}
