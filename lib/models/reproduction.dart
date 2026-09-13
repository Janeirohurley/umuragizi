import 'package:hive/hive.dart';
import 'syncable_model.dart';

part 'reproduction.g.dart';

@HiveType(typeId: 5)
class Reproduction extends HiveObject implements SyncableModel {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String animalId;

  @HiveField(2)
  final DateTime dateEvenement;

  @HiveField(3)
  final String typeEvenement; // ex: "Saillie", "Insémination", "Diagnostic gestation", "Mise bas", "Avortement"

  @HiveField(4)
  final String? notes;

  @HiveField(5)
  final DateTime? datePrevueMiseBas;

  @HiveField(6)
  final String? partenaireId; // Mâle associé si saillie naturelle

  @HiveField(7)
  final bool succes;

  @HiveField(20)
  final int version;

  @HiveField(21)
  final DateTime lastModified;

  @HiveField(22)
  final bool deleted;

  Reproduction({
    required this.id,
    required this.animalId,
    required this.dateEvenement,
    required this.typeEvenement,
    this.notes,
    this.datePrevueMiseBas,
    this.partenaireId,
    this.succes = true,
    this.version = 1,
    DateTime? lastModified,
    this.deleted = false,
  }) : lastModified = lastModified ?? DateTime.now();
}
