import 'package:hive/hive.dart';

/// Common interface for all syncable models
abstract class SyncableModel {
  String get id;
  int get version;
  DateTime get lastModified;
  bool get deleted;
}