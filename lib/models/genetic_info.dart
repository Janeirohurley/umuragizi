import 'package:hive/hive.dart';
import 'syncable_model.dart';

part 'genetic_info.g.dart';

@HiveType(typeId: 9)
class GeneticInfo extends HiveObject implements SyncableModel {
  @HiveField(0)
  final String animalId;

  @HiveField(1)
  final double ebv;

  @HiveField(2)
  final double inbreedingCoefficient;

  @HiveField(3)
  final DateTime lastCalculatedAt;

  @HiveField(20)
  final int version;

  @HiveField(21)
  final DateTime lastModified;

  @HiveField(22)
  final bool deleted;

  @override
  String get id => animalId;

  GeneticInfo({
    required this.animalId,
    required this.ebv,
    required this.inbreedingCoefficient,
    required this.lastCalculatedAt,
    this.version = 1,
    DateTime? lastModified,
    this.deleted = false,
  }) : lastModified = lastModified ?? DateTime.now();
}
