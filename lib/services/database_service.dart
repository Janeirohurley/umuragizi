import 'package:hive_flutter/hive_flutter.dart';
import '../models/models.dart';
import '../models/syncable_model.dart';
import '../models/chat_message.dart';
import 'google_drive_service.dart';

class DatabaseService {
  static const String animalBoxName = 'animals';
  static const String alimentationBoxName = 'alimentations';
  static const String santeBoxName = 'santes';
  static const String croissanceBoxName = 'croissances';
  static const String rappelBoxName = 'rappels';
  static const String reproductionBoxName = 'reproductions';
  static const String transactionBoxName = 'transactions';
  static const String productionBoxName = 'productions';
  static const String geneticInfoBoxName = 'genetic_infos';
  static const String chatMessageBoxName = 'chat_messages';

  static Future<void> init() async {
    await Hive.initFlutter();

    // Enregistrer les adaptateurs
    Hive.registerAdapter(AnimalAdapter());
    Hive.registerAdapter(AlimentationAdapter());
    Hive.registerAdapter(SanteAdapter());
    Hive.registerAdapter(CroissanceAdapter());
    Hive.registerAdapter(RappelAdapter());
    Hive.registerAdapter(ReproductionAdapter());
    Hive.registerAdapter(TransactionAdapter());
    Hive.registerAdapter(ProductionAdapter());
    Hive.registerAdapter(GeneticInfoAdapter());
    Hive.registerAdapter(MessageTypeAdapter());
    Hive.registerAdapter(ChatMessageAdapter());

    // Ouvrir les boxes
    await Hive.openBox<Animal>(animalBoxName);
    await Hive.openBox<Alimentation>(alimentationBoxName);
    await Hive.openBox<Sante>(santeBoxName);
    await Hive.openBox<Croissance>(croissanceBoxName);
    await Hive.openBox<Rappel>(rappelBoxName);
    await Hive.openBox<Reproduction>(reproductionBoxName);
    await Hive.openBox<Transaction>(transactionBoxName);
    await Hive.openBox<Production>(productionBoxName);
    await Hive.openBox<GeneticInfo>(geneticInfoBoxName);
    await Hive.openBox<ChatMessage>(chatMessageBoxName);
  }

  // Box getters
  static Box<Animal> get animalBox => Hive.box<Animal>(animalBoxName);
  static Box<Alimentation> get alimentationBox => Hive.box<Alimentation>(alimentationBoxName);
  static Box<Sante> get santeBox => Hive.box<Sante>(santeBoxName);
  static Box<Croissance> get croissanceBox => Hive.box<Croissance>(croissanceBoxName);
  static Box<Rappel> get rappelBox => Hive.box<Rappel>(rappelBoxName);
  static Box<Reproduction> get reproductionBox => Hive.box<Reproduction>(reproductionBoxName);
  static Box<Transaction> get transactionBox => Hive.box<Transaction>(transactionBoxName);
  static Box<Production> get productionBox => Hive.box<Production>(productionBoxName);
  static Box<GeneticInfo> get geneticInfoBox => Hive.box<GeneticInfo>(geneticInfoBoxName);
  static Box<ChatMessage> get chatMessageBox => Hive.box<ChatMessage>(chatMessageBoxName);

  // ─── HELPERS ────────────────────────────────────────────────────────
  static DateTime _now() => DateTime.now();

  /// Mark an animal as modified and bump its version
  static void _touchAnimal(Animal a) {
    a.lastModified = _now();
    a.version++;
  }

  static void _touchAlimentation(Alimentation a) {
    a.lastModified = _now();
    a.version++;
  }

  static void _touchSante(Sante s) {
    s.lastModified = _now();
    s.version++;
  }

  static void _touchCroissance(Croissance c) {
    c.lastModified = _now();
    c.version++;
  }

  static void _touchRappel(Rappel r) {
    r.lastModified = _now();
    r.version++;
  }

  static void _touchReproduction(Reproduction r) {
    // Reproduction has final fields — create new instance
    // Caller must handle this separately
  }

  static void _touchTransaction(Transaction t) {
    // Transaction has final fields — caller handles
  }

  static void _touchProduction(Production p) {
    p.lastModified = _now();
    p.version++;
  }

  static void _touchGeneticInfo(GeneticInfo g) {
    // GeneticInfo has final fields — caller handles
  }

  // ─── ANIMAUX ──────────────────────────────────────────────────────
  static Future<void> ajouterAnimal(Animal animal) async {
    animal.lastModified = _now();
    await animalBox.put(animal.id, animal);
    GoogleDriveService.autoSync();
  }

  static Future<void> modifierAnimal(Animal animal) async {
    _touchAnimal(animal);
    await animalBox.put(animal.id, animal);
    GoogleDriveService.autoSync();
  }

  /// Soft-delete an animal and all its related records
  static Future<void> supprimerAnimal(String id) async {
    final animal = animalBox.get(id);
    if (animal != null) {
      animal.deleted = true;
      _touchAnimal(animal);
      await animalBox.put(id, animal);
    }

    // Cascade soft-delete related records
    for (var a in alimentationBox.values.where((a) => a.animalId == id)) {
      a.deleted = true;
      _touchAlimentation(a);
      await alimentationBox.put(a.id, a);
    }
    for (var s in santeBox.values.where((s) => s.animalId == id)) {
      s.deleted = true;
      _touchSante(s);
      await santeBox.put(s.id, s);
    }
    for (var c in croissanceBox.values.where((c) => c.animalId == id)) {
      c.deleted = true;
      _touchCroissance(c);
      await croissanceBox.put(c.id, c);
    }
    for (var r in rappelBox.values.where((r) => r.animalId == id)) {
      r.deleted = true;
      _touchRappel(r);
      await rappelBox.put(r.id, r);
    }
    for (var r in reproductionBox.values.where((r) => r.animalId == id)) {
      final updated = Reproduction(
        id: r.id, animalId: r.animalId, dateEvenement: r.dateEvenement,
        typeEvenement: r.typeEvenement, notes: r.notes,
        datePrevueMiseBas: r.datePrevueMiseBas, partenaireId: r.partenaireId,
        succes: r.succes, version: r.version + 1, lastModified: _now(),
        deleted: true,
      );
      await reproductionBox.put(r.id, updated);
    }
    for (var t in transactionBox.values.where((t) => t.animalId == id)) {
      final updated = Transaction(
        id: t.id, type: t.type, montant: t.montant, date: t.date,
        categorie: t.categorie, animalId: t.animalId, description: t.description,
        version: t.version + 1, lastModified: _now(), deleted: true,
      );
      await transactionBox.put(t.id, updated);
    }
    final gInfo = geneticInfoBox.get(id);
    if (gInfo != null) {
      final updated = GeneticInfo(
        animalId: gInfo.animalId, ebv: gInfo.ebv,
        inbreedingCoefficient: gInfo.inbreedingCoefficient,
        lastCalculatedAt: gInfo.lastCalculatedAt,
        version: gInfo.version + 1, lastModified: _now(), deleted: true,
      );
      await geneticInfoBox.put(id, updated);
    }
    GoogleDriveService.autoSync();
  }

  /// Only return non-deleted animals
  static List<Animal> getTousLesAnimaux() {
    return animalBox.values.where((a) => !a.deleted).toList();
  }

  static Animal? getAnimal(String id) {
    final a = animalBox.get(id);
    return (a != null && !a.deleted) ? a : null;
  }

  // ─── ALIMENTATION ─────────────────────────────────────────────────
  static Future<void> ajouterAlimentation(Alimentation alimentation) async {
    alimentation.lastModified = _now();
    await alimentationBox.put(alimentation.id, alimentation);
    GoogleDriveService.autoSync();
  }

  static Future<void> modifierAlimentation(Alimentation alimentation) async {
    _touchAlimentation(alimentation);
    await alimentationBox.put(alimentation.id, alimentation);
    GoogleDriveService.autoSync();
  }

  static List<Alimentation> getAlimentationsParAnimal(String animalId) {
    return alimentationBox.values
        .where((a) => a.animalId == animalId && !a.deleted)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> supprimerAlimentation(String id) async {
    final alim = alimentationBox.get(id);
    if (alim != null) {
      // Delete linked transaction
      if (alim.transactionId != null) {
        final txn = transactionBox.get(alim.transactionId!);
        if (txn != null) {
          final updated = Transaction(
            id: txn.id, type: txn.type, montant: txn.montant, date: txn.date,
            categorie: txn.categorie, animalId: txn.animalId, description: txn.description,
            version: txn.version + 1, lastModified: _now(), deleted: true,
          );
          await transactionBox.put(txn.id, updated);
        }
      }
      alim.deleted = true;
      _touchAlimentation(alim);
      await alimentationBox.put(id, alim);
    }
    GoogleDriveService.autoSync();
  }

  // ─── SANTE ────────────────────────────────────────────────────────
  static Future<void> ajouterSante(Sante sante) async {
    sante.lastModified = _now();
    await santeBox.put(sante.id, sante);
    GoogleDriveService.autoSync();
  }

  static List<Sante> getSantesParAnimal(String animalId) {
    return santeBox.values
        .where((s) => s.animalId == animalId && !s.deleted)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  static Future<void> supprimerSante(String id) async {
    final s = santeBox.get(id);
    if (s != null) {
      s.deleted = true;
      _touchSante(s);
      await santeBox.put(id, s);
    }
    GoogleDriveService.autoSync();
  }

  // ─── CROISSANCE ───────────────────────────────────────────────────
  static Future<void> ajouterCroissance(Croissance croissance) async {
    croissance.lastModified = _now();
    await croissanceBox.put(croissance.id, croissance);
    GoogleDriveService.autoSync();
  }

  static List<Croissance> getCroissancesParAnimal(String animalId) {
    return croissanceBox.values
        .where((c) => c.animalId == animalId && !c.deleted)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  static Future<void> supprimerCroissance(String id) async {
    final c = croissanceBox.get(id);
    if (c != null) {
      c.deleted = true;
      _touchCroissance(c);
      await croissanceBox.put(id, c);
    }
    GoogleDriveService.autoSync();
  }

  // ─── REPRODUCTION ─────────────────────────────────────────────────
  static Future<void> ajouterReproduction(Reproduction reproduction) async {
    final r = Reproduction(
      id: reproduction.id, animalId: reproduction.animalId,
      dateEvenement: reproduction.dateEvenement,
      typeEvenement: reproduction.typeEvenement, notes: reproduction.notes,
      datePrevueMiseBas: reproduction.datePrevueMiseBas,
      partenaireId: reproduction.partenaireId, succes: reproduction.succes,
      version: reproduction.version, lastModified: _now(),
      deleted: reproduction.deleted,
    );
    await reproductionBox.put(r.id, r);
    GoogleDriveService.autoSync();
  }

  static Future<void> updateReproduction(Reproduction reproduction) async {
    final r = Reproduction(
      id: reproduction.id, animalId: reproduction.animalId,
      dateEvenement: reproduction.dateEvenement,
      typeEvenement: reproduction.typeEvenement, notes: reproduction.notes,
      datePrevueMiseBas: reproduction.datePrevueMiseBas,
      partenaireId: reproduction.partenaireId, succes: reproduction.succes,
      version: reproduction.version + 1, lastModified: _now(),
      deleted: reproduction.deleted,
    );
    await reproductionBox.put(r.id, r);
    GoogleDriveService.autoSync();
  }

  static Future<void> deleteReproduction(String id) async {
    final r = reproductionBox.get(id);
    if (r != null) {
      final updated = Reproduction(
        id: r.id, animalId: r.animalId, dateEvenement: r.dateEvenement,
        typeEvenement: r.typeEvenement, notes: r.notes,
        datePrevueMiseBas: r.datePrevueMiseBas, partenaireId: r.partenaireId,
        succes: r.succes, version: r.version + 1, lastModified: _now(),
        deleted: true,
      );
      await reproductionBox.put(id, updated);
    }
    GoogleDriveService.autoSync();
  }

  static Future<List<Reproduction>> getReproductions() async {
    return reproductionBox.values.where((r) => !r.deleted).toList()
      ..sort((a, b) => b.dateEvenement.compareTo(a.dateEvenement));
  }

  // ─── TRANSACTIONS ─────────────────────────────────────────────────
  static Future<void> ajouterTransaction(Transaction transaction) async {
    final t = Transaction(
      id: transaction.id, type: transaction.type, montant: transaction.montant,
      date: transaction.date, categorie: transaction.categorie,
      animalId: transaction.animalId, description: transaction.description,
      version: transaction.version, lastModified: _now(),
      deleted: transaction.deleted,
    );
    await transactionBox.put(t.id, t);
    GoogleDriveService.autoSync();
  }

  static Future<void> modifierTransaction(Transaction transaction) async {
    final t = Transaction(
      id: transaction.id, type: transaction.type, montant: transaction.montant,
      date: transaction.date, categorie: transaction.categorie,
      animalId: transaction.animalId, description: transaction.description,
      version: transaction.version + 1, lastModified: _now(),
      deleted: transaction.deleted,
    );
    await transactionBox.put(t.id, t);
    GoogleDriveService.autoSync();
  }

  static Future<void> supprimerTransaction(String id) async {
    final t = transactionBox.get(id);
    if (t != null) {
      final updated = Transaction(
        id: t.id, type: t.type, montant: t.montant, date: t.date,
        categorie: t.categorie, animalId: t.animalId, description: t.description,
        version: t.version + 1, lastModified: _now(), deleted: true,
      );
      await transactionBox.put(id, updated);
    }
    GoogleDriveService.autoSync();
  }

  static List<Transaction> getTransactions() {
    return transactionBox.values.where((t) => !t.deleted).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  // ─── RAPPELS ──────────────────────────────────────────────────────
  static Future<void> ajouterRappel(Rappel rappel) async {
    rappel.lastModified = _now();
    await rappelBox.put(rappel.id, rappel);
    GoogleDriveService.autoSync();
  }

  static Future<void> modifierRappel(Rappel rappel) async {
    _touchRappel(rappel);
    await rappelBox.put(rappel.id, rappel);
    GoogleDriveService.autoSync();
  }

  static List<Rappel> getRappelsParAnimal(String animalId) {
    return rappelBox.values
        .where((r) => r.animalId == animalId && !r.deleted)
        .toList()
      ..sort((a, b) => a.dateRappel.compareTo(b.dateRappel));
  }

  static List<Rappel> getTousLesRappels() {
    return rappelBox.values.where((r) => !r.deleted).toList()
      ..sort((a, b) => a.dateRappel.compareTo(b.dateRappel));
  }

  static List<Rappel> getRappelsDuJour() {
    final now = DateTime.now();
    return rappelBox.values.where((r) {
      return !r.estComplete && !r.deleted &&
          r.dateRappel.year == now.year &&
          r.dateRappel.month == now.month &&
          r.dateRappel.day == now.day;
    }).toList();
  }

  static List<Rappel> getRappelsEnRetard() {
    final now = DateTime.now();
    return rappelBox.values.where((r) {
      return !r.estComplete && !r.deleted && r.dateRappel.isBefore(now);
    }).toList();
  }

  static List<Rappel> getRappelsAVenir() {
    final now = DateTime.now();
    final dans7Jours = now.add(const Duration(days: 7));
    return rappelBox.values.where((r) {
      return !r.estComplete && !r.deleted &&
          r.dateRappel.isAfter(now) &&
          r.dateRappel.isBefore(dans7Jours);
    }).toList();
  }

  static Future<void> supprimerRappel(String id) async {
    final r = rappelBox.get(id);
    if (r != null) {
      r.deleted = true;
      _touchRappel(r);
      await rappelBox.put(id, r);
    }
    GoogleDriveService.autoSync();
  }

  static Future<void> marquerRappelComplete(String id) async {
    final rappel = rappelBox.get(id);
    if (rappel != null) {
      rappel.estComplete = true;
      rappel.dateCompletion = DateTime.now();
      _touchRappel(rappel);
      await rappelBox.put(id, rappel);

      // Si récurrent, créer le prochain rappel
      if (rappel.recurrent) {
        DateTime prochaineDateRappel;

        if (rappel.intervalleHeures != null) {
          prochaineDateRappel = rappel.dateRappel.add(Duration(hours: rappel.intervalleHeures!));
        } else if (rappel.intervalleJours != null) {
          prochaineDateRappel = rappel.dateRappel.add(Duration(days: rappel.intervalleJours!));
        } else {
          return;
        }

        if (rappel.dateFin != null && prochaineDateRappel.isAfter(rappel.dateFin!)) {
          return;
        }

        final nouveauRappel = Rappel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          animalId: rappel.animalId,
          titre: rappel.titre,
          description: rappel.description,
          dateRappel: prochaineDateRappel,
          type: rappel.type,
          recurrent: true,
          intervalleJours: rappel.intervalleJours,
          intervalleHeures: rappel.intervalleHeures,
          dateFin: rappel.dateFin,
        );
        await ajouterRappel(nouveauRappel);
      }
      GoogleDriveService.autoSync();
    }
  }

  // ─── EXPORT METHODS (non-deleted only) ────────────────────────────
  static List<Animal> getAllAnimaux() => animalBox.values.where((a) => !a.deleted).toList();
  static List<Alimentation> getAllAlimentations() => alimentationBox.values.where((a) => !a.deleted).toList();
  static List<Sante> getAllSantes() => santeBox.values.where((s) => !s.deleted).toList();
  static List<Croissance> getAllCroissances() => croissanceBox.values.where((c) => !c.deleted).toList();
  static List<Reproduction> getAllReproductions() => reproductionBox.values.where((r) => !r.deleted).toList();
  static List<Transaction> getAllTransactions() => transactionBox.values.where((t) => !t.deleted).toList();
  static List<GeneticInfo> getAllGeneticInfos() => geneticInfoBox.values.where((g) => !g.deleted).toList();

  static Future<void> saveGeneticInfo(GeneticInfo info) async {
    final g = GeneticInfo(
      animalId: info.animalId, ebv: info.ebv,
      inbreedingCoefficient: info.inbreedingCoefficient,
      lastCalculatedAt: info.lastCalculatedAt,
      version: info.version, lastModified: _now(),
      deleted: info.deleted,
    );
    await geneticInfoBox.put(g.animalId, g);
    GoogleDriveService.autoSync();
  }

  static GeneticInfo? getGeneticInfo(String animalId) {
    final g = geneticInfoBox.get(animalId);
    return (g != null && !g.deleted) ? g : null;
  }

  static Future<void> deleteGeneticInfo(String animalId) async {
    final g = geneticInfoBox.get(animalId);
    if (g != null) {
      final updated = GeneticInfo(
        animalId: g.animalId, ebv: g.ebv,
        inbreedingCoefficient: g.inbreedingCoefficient,
        lastCalculatedAt: g.lastCalculatedAt,
        version: g.version + 1, lastModified: _now(), deleted: true,
      );
      await geneticInfoBox.put(animalId, updated);
    }
    GoogleDriveService.autoSync();
  }

  // ─── PRODUCTION ───────────────────────────────────────────────────
  static Future<void> ajouterProduction(Production production) async {
    production.lastModified = _now();
    await productionBox.put(production.id, production);
    GoogleDriveService.autoSync();
  }

  static Future<void> modifierProduction(Production production) async {
    _touchProduction(production);
    await productionBox.put(production.id, production);
    GoogleDriveService.autoSync();
  }

  static Future<void> supprimerProduction(String id) async {
    final prod = productionBox.get(id);
    if (prod != null) {
      if (prod.transactionId != null) {
        final txn = transactionBox.get(prod.transactionId!);
        if (txn != null) {
          final updated = Transaction(
            id: txn.id, type: txn.type, montant: txn.montant, date: txn.date,
            categorie: txn.categorie, animalId: txn.animalId, description: txn.description,
            version: txn.version + 1, lastModified: _now(), deleted: true,
          );
          await transactionBox.put(txn.id, updated);
        }
      }
      prod.deleted = true;
      _touchProduction(prod);
      await productionBox.put(id, prod);
    }
    GoogleDriveService.autoSync();
  }

  static List<Production> getProductionsParAnimal(String animalId) {
    return productionBox.values
        .where((p) => p.animalId == animalId && !p.deleted)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  static List<Production> getAllProductions() => productionBox.values.where((p) => !p.deleted).toList();

  static List<Rappel> getRappelsActifs() {
    return rappelBox.values.where((r) => !r.estComplete && !r.deleted).toList();
  }

  static List<Rappel> getRappelsTermines() {
    return rappelBox.values.where((r) => r.estComplete && !r.deleted).toList()
      ..sort((a, b) {
        final aDate = a.dateCompletion ?? a.dateRappel;
        final bDate = b.dateCompletion ?? b.dateRappel;
        return bDate.compareTo(aDate);
      });
  }

  static Rappel? getRappelById(String id) {
    final r = rappelBox.get(id);
    return (r != null && !r.deleted) ? r : null;
  }

  // ─── SYNC HELPERS ─────────────────────────────────────────────────
  /// Get all non-deleted records from a box (for sync push)
  static List<T> getAllNonDeleted<T extends SyncableModel>(Box<T> box) {
    return box.values.where((e) => !e.deleted).toList();
  }

  /// Get all records (including deleted tombstones) since a timestamp (for sync pull)
  static List<T> getAllSince<T extends SyncableModel>(Box<T> box, DateTime since) {
    return box.values.where((e) => e.lastModified.isAfter(since)).toList();
  }

  /// Upsert records from server into local box (for sync pull)
  static Future<void> upsertFromServer<T extends SyncableModel>(
    Box<T> box,
    List<T> records,
  ) async {
    for (final record in records) {
      final existing = box.get(record.id);
      if (existing == null || record.version > existing.version) {
        await box.put(record.id, record);
      }
    }
  }

  /// Get box for a table name
  static Box getBoxForTable(String table) {
    switch (table) {
      case 'animals': return animalBox;
      case 'alimentations': return alimentationBox;
      case 'santes': return santeBox;
      case 'croissances': return croissanceBox;
      case 'rappels': return rappelBox;
      case 'reproductions': return reproductionBox;
      case 'transactions': return transactionBox;
      case 'productions': return productionBox;
      case 'genetic_infos': return geneticInfoBox;
      case 'chat_messages': return chatMessageBox;
      default: throw ArgumentError('Unknown table: $table');
    }
  }

  // ─── CHAT MESSAGES ─────────────────────────────────────────────────
  static Future<void> addChatMessage(ChatMessage message) async {
    await chatMessageBox.put(message.id, message);
  }

  static Future<void> addChatMessages(List<ChatMessage> messages) async {
    for (final msg in messages) {
      await chatMessageBox.put(msg.id, msg);
    }
  }

  static List<ChatMessage> getChatMessages() {
    return chatMessageBox.values.toList()
      ..sort((a, b) => a.time.compareTo(b.time));
  }

  static Future<void> clearChatMessages() async {
    await chatMessageBox.clear();
  }

  static Future<void> deleteChatMessage(String id) async {
    await chatMessageBox.delete(id);
  }
}
