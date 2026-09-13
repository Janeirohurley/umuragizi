import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'auth_exception.dart';
import 'database_service.dart';

/// Table names matching the server schema
const List<String> syncTables = [
  'animals', 'alimentations', 'santes', 'croissances',
  'rappels', 'reproductions', 'transactions', 'productions', 'genetic_infos',
];

class SyncStatus {
  final DateTime? lastSyncAt;
  final Map<String, int> counts;

  SyncStatus({this.lastSyncAt, this.counts = const {}});
}

class SyncService {
  static const String _keyLastSync = 'sync_last_sync_at';

  // ─── AUTH HELPERS (same as AIService) ─────────────────────────────
  static String _signData(String data, String privateKeyPem) {
    final privateKey = CryptoUtils.rsaPrivateKeyFromPem(privateKeyPem);
    final dataBytes = Uint8List.fromList(utf8.encode(data));
    final signature = CryptoUtils.rsaSign(privateKey, dataBytes);
    return base64Encode(signature);
  }

  static String _randomHex(int length) {
    final random = Random.secure();
    return List.generate(length, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  static Map<String, String> _authHeaders({
    required String accessToken,
    required String deviceId,
    required String privateKeyPem,
  }) {
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final nonce = 'nonce_${_randomHex(16)}';
    final dataToSign = '$deviceId|$timestamp|$nonce';
    final signature = _signData(dataToSign, privateKeyPem);

    return {
      'Content-Type': 'application/json',
      'x-access-token': accessToken,
      'x-device-id': deviceId,
      'x-timestamp': timestamp,
      'x-nonce': nonce,
      'x-signature': signature,
    };
  }

  // ─── LAST SYNC TIME ───────────────────────────────────────────────
  static Future<DateTime?> getLastSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyLastSync);
    return str != null ? DateTime.tryParse(str) : null;
  }

  static Future<void> _setLastSyncTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLastSync, time.toIso8601String());
  }

  // ─── PUSH: SEND LOCAL CHANGES TO SERVER ───────────────────────────
  static Future<Map<String, dynamic>> push({
    required String serverUrl,
    required String accessToken,
    required String deviceId,
    required String privateKeyPem,
  }) async {
    final headers = _authHeaders(
      accessToken: accessToken,
      deviceId: deviceId,
      privateKeyPem: privateKeyPem,
    );

    // Collect all records with version/lastModified/deleted
    final tablesPayload = <String, List<Map<String, dynamic>>>{};

    // Animals
    final animals = DatabaseService.getAllNonDeleted(DatabaseService.animalBox);
    // Also include deleted tombstones for sync
    final allAnimals = DatabaseService.animalBox.values.toList();
    if (allAnimals.isNotEmpty) {
      tablesPayload['animals'] = allAnimals.map(_animalToRow).toList();
    }

    // Alimentations
    final allAlim = DatabaseService.alimentationBox.values.toList();
    if (allAlim.isNotEmpty) {
      tablesPayload['alimentations'] = allAlim.map(_alimentationToRow).toList();
    }

    // Santes
    final allSante = DatabaseService.santeBox.values.toList();
    if (allSante.isNotEmpty) {
      tablesPayload['santes'] = allSante.map(_santeToRow).toList();
    }

    // Croissances
    final allCroiss = DatabaseService.croissanceBox.values.toList();
    if (allCroiss.isNotEmpty) {
      tablesPayload['croissances'] = allCroiss.map(_croissanceToRow).toList();
    }

    // Rappels
    final allRappels = DatabaseService.rappelBox.values.toList();
    if (allRappels.isNotEmpty) {
      tablesPayload['rappels'] = allRappels.map(_rappelToRow).toList();
    }

    // Reproductions
    final allRepro = DatabaseService.reproductionBox.values.toList();
    if (allRepro.isNotEmpty) {
      tablesPayload['reproductions'] = allRepro.map(_reproductionToRow).toList();
    }

    // Transactions
    final allTxn = DatabaseService.transactionBox.values.toList();
    if (allTxn.isNotEmpty) {
      tablesPayload['transactions'] = allTxn.map(_transactionToRow).toList();
    }

    // Productions
    final allProd = DatabaseService.productionBox.values.toList();
    if (allProd.isNotEmpty) {
      tablesPayload['productions'] = allProd.map(_productionToRow).toList();
    }

    // GeneticInfos
    final allGen = DatabaseService.geneticInfoBox.values.toList();
    if (allGen.isNotEmpty) {
      tablesPayload['genetic_infos'] = allGen.map(_geneticInfoToRow).toList();
    }

    if (tablesPayload.isEmpty) {
      return {'status': 'nothing_to_push'};
    }

    final response = await http.post(
      Uri.parse('$serverUrl/api/sync/push'),
      headers: headers,
      body: jsonEncode({'tables': tablesPayload}),
    );

    if (response.statusCode == 200) {
      await _setLastSyncTime(DateTime.now().toUtc());
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      throw AuthException('Session expirée. Veuillez réactiver l\'assistant dans les paramètres.');
    } else {
      throw Exception('Push failed (${response.statusCode}): ${response.body}');
    }
  }

  // ─── PULL: GET SERVER CHANGES ─────────────────────────────────────
  static Future<void> pull({
    required String serverUrl,
    required String accessToken,
    required String deviceId,
    required String privateKeyPem,
  }) async {
    final headers = _authHeaders(
      accessToken: accessToken,
      deviceId: deviceId,
      privateKeyPem: privateKeyPem,
    );

    final lastSync = await getLastSyncTime();
    final body = <String, dynamic>{};
    if (lastSync != null) {
      body['since'] = lastSync.toIso8601String();
    }

    final response = await http.post(
      Uri.parse('$serverUrl/api/sync/pull'),
      headers: headers,
      body: jsonEncode(body),
    );

    if (response.statusCode != 200) {
      if (response.statusCode == 401) {
        throw AuthException('Session expirée. Veuillez réactiver l\'assistant dans les paramètres.');
      }
      throw Exception('Pull failed (${response.statusCode}): ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final tables = data['tables'] as Map<String, dynamic>? ?? {};

    // Merge each table
    for (final tableName in syncTables) {
      final records = tables[tableName];
      if (records == null || records is! List) continue;

      await _mergeTable(tableName, records);
    }

    await _setLastSyncTime(DateTime.now().toUtc());
  }

  // ─── MERGE SERVER RECORDS INTO LOCAL ──────────────────────────────
  static Future<void> _mergeTable(String tableName, List<dynamic> records) async {
    for (final row in records) {
      final r = row as Map<String, dynamic>;
      final id = r['id'] as String;
      final version = r['version'] as int? ?? 1;
      final deleted = r['deleted'] as bool? ?? false;

      switch (tableName) {
        case 'animals':
          final existing = DatabaseService.animalBox.get(id);
          if (existing == null || version > existing.version) {
            final animal = _rowToAnimal(r);
            if (deleted) {
              // Server says deleted — remove locally
              await DatabaseService.animalBox.delete(id);
            } else {
              await DatabaseService.animalBox.put(id, animal);
            }
          }
          break;

        case 'alimentations':
          final existing = DatabaseService.alimentationBox.get(id);
          if (existing == null || version > existing.version) {
            final alim = _rowToAlimentation(r);
            if (deleted) {
              await DatabaseService.alimentationBox.delete(id);
            } else {
              await DatabaseService.alimentationBox.put(id, alim);
            }
          }
          break;

        case 'santes':
          final existing = DatabaseService.santeBox.get(id);
          if (existing == null || version > existing.version) {
            final s = _rowToSante(r);
            if (deleted) {
              await DatabaseService.santeBox.delete(id);
            } else {
              await DatabaseService.santeBox.put(id, s);
            }
          }
          break;

        case 'croissances':
          final existing = DatabaseService.croissanceBox.get(id);
          if (existing == null || version > existing.version) {
            final c = _rowToCroissance(r);
            if (deleted) {
              await DatabaseService.croissanceBox.delete(id);
            } else {
              await DatabaseService.croissanceBox.put(id, c);
            }
          }
          break;

        case 'rappels':
          final existing = DatabaseService.rappelBox.get(id);
          if (existing == null || version > existing.version) {
            final r2 = _rowToRappel(r);
            if (deleted) {
              await DatabaseService.rappelBox.delete(id);
            } else {
              await DatabaseService.rappelBox.put(id, r2);
            }
          }
          break;

        case 'reproductions':
          final existing = DatabaseService.reproductionBox.get(id);
          if (existing == null || version > existing.version) {
            final rep = _rowToReproduction(r);
            if (deleted) {
              await DatabaseService.reproductionBox.delete(id);
            } else {
              await DatabaseService.reproductionBox.put(id, rep);
            }
          }
          break;

        case 'transactions':
          final existing = DatabaseService.transactionBox.get(id);
          if (existing == null || version > existing.version) {
            final t = _rowToTransaction(r);
            if (deleted) {
              await DatabaseService.transactionBox.delete(id);
            } else {
              await DatabaseService.transactionBox.put(id, t);
            }
          }
          break;

        case 'productions':
          final existing = DatabaseService.productionBox.get(id);
          if (existing == null || version > existing.version) {
            final p = _rowToProduction(r);
            if (deleted) {
              await DatabaseService.productionBox.delete(id);
            } else {
              await DatabaseService.productionBox.put(id, p);
            }
          }
          break;

        case 'genetic_infos':
          // genetic_infos uses animal_id as primary key
          final animalId = r['animal_id'] as String;
          final existing = DatabaseService.geneticInfoBox.get(animalId);
          if (existing == null || version > existing.version) {
            final g = _rowToGeneticInfo(r);
            if (deleted) {
              await DatabaseService.geneticInfoBox.delete(animalId);
            } else {
              await DatabaseService.geneticInfoBox.put(animalId, g);
            }
          }
          break;
          break;
      }
    }
  }

  // ─── STATUS ───────────────────────────────────────────────────────
  static Future<SyncStatus> getStatus({
    required String serverUrl,
    required String accessToken,
    required String deviceId,
    required String privateKeyPem,
  }) async {
    final headers = _authHeaders(
      accessToken: accessToken,
      deviceId: deviceId,
      privateKeyPem: privateKeyPem,
    );

    final response = await http.get(
      Uri.parse('$serverUrl/api/sync/status'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return SyncStatus(
        lastSyncAt: data['lastSyncAt'] != null ? DateTime.parse(data['lastSyncAt']) : null,
        counts: Map<String, int>.from(data['counts'] ?? {}),
      );
    }
    if (response.statusCode == 401) {
      throw AuthException('Session expirée. Veuillez réactiver l\'assistant dans les paramètres.');
    }
    throw Exception('Status failed (${response.statusCode}): ${response.body}');
  }

  // ─── FULL SYNC (push + pull) ──────────────────────────────────────
  static Future<void> fullSync({
    required String serverUrl,
    required String accessToken,
    required String deviceId,
    required String privateKeyPem,
  }) async {
    await push(
      serverUrl: serverUrl, accessToken: accessToken,
      deviceId: deviceId, privateKeyPem: privateKeyPem,
    );
    await pull(
      serverUrl: serverUrl, accessToken: accessToken,
      deviceId: deviceId, privateKeyPem: privateKeyPem,
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // ROW CONVERSION: Model → JSON (for push)
  // ═══════════════════════════════════════════════════════════════════

  static Map<String, dynamic> _animalToRow(Animal a) => {
    'id': a.id, 'nom': a.nom, 'espece': a.espece, 'race': a.race,
    'sexe': a.sexe, 'date_naissance': _dateStr(a.dateNaissance),
    'photo_path': a.photoPath, 'photo_base64': a.photoBase64,
    'identifiant': a.identifiant, 'date_ajout': a.dateAjout.toIso8601String(),
    'notes': a.notes, 'mere_id': a.mereId, 'pere_id': a.pereId,
    'prix_achat': a.prixAchat, 'statut': a.statut,
    'version': a.version, 'last_modified': a.lastModified.toIso8601String(),
    'deleted': a.deleted,
  };

  static Map<String, dynamic> _alimentationToRow(Alimentation a) => {
    'id': a.id, 'animal_id': a.animalId, 'date': _dateStr(a.date),
    'type_aliment': a.typeAliment, 'quantite': a.quantite, 'unite': a.unite,
    'notes': a.notes, 'prix_unitaire': a.prixUnitaire, 'transaction_id': a.transactionId,
    'version': a.version, 'last_modified': a.lastModified.toIso8601String(),
    'deleted': a.deleted,
  };

  static Map<String, dynamic> _santeToRow(Sante s) => {
    'id': s.id, 'animal_id': s.animalId, 'date': _dateStr(s.date),
    'type': s.type, 'description': s.description, 'medicament': s.medicament,
    'veterinaire': s.veterinaire, 'notes': s.notes, 'cout': s.cout,
    'est_paye': s.estPaye ? 1 : 0,
    'version': s.version, 'last_modified': s.lastModified.toIso8601String(),
    'deleted': s.deleted,
  };

  static Map<String, dynamic> _croissanceToRow(Croissance c) => {
    'id': c.id, 'animal_id': c.animalId, 'date': _dateStr(c.date),
    'poids': c.poids, 'taille': c.taille, 'etat_physique': c.etatPhysique,
    'notes': c.notes,
    'version': c.version, 'last_modified': c.lastModified.toIso8601String(),
    'deleted': c.deleted,
  };

  static Map<String, dynamic> _rappelToRow(Rappel r) => {
    'id': r.id, 'animal_id': r.animalId, 'titre': r.titre,
    'description': r.description, 'date_rappel': _dateStr(r.dateRappel),
    'type': r.type, 'est_complete': r.estComplete ? 1 : 0,
    'date_completion': r.dateCompletion != null ? _dateStr(r.dateCompletion!) : null,
    'recurrent': r.recurrent ? 1 : 0, 'intervalle_jours': r.intervalleJours,
    'intervalle_heures': r.intervalleHeures,
    'date_fin': r.dateFin != null ? _dateStr(r.dateFin!) : null,
    'version': r.version, 'last_modified': r.lastModified.toIso8601String(),
    'deleted': r.deleted,
  };

  static Map<String, dynamic> _reproductionToRow(Reproduction r) => {
    'id': r.id, 'animal_id': r.animalId, 'date_evenement': _dateStr(r.dateEvenement),
    'type_evenement': r.typeEvenement, 'notes': r.notes,
    'date_prevue_mise_bas': r.datePrevueMiseBas != null ? _dateStr(r.datePrevueMiseBas!) : null,
    'partenaire_id': r.partenaireId, 'succes': r.succes ? 1 : 0,
    'version': r.version, 'last_modified': r.lastModified.toIso8601String(),
    'deleted': r.deleted,
  };

  static Map<String, dynamic> _transactionToRow(Transaction t) => {
    'id': t.id, 'type': t.type, 'montant': t.montant, 'date': _dateStr(t.date),
    'categorie': t.categorie, 'animal_id': t.animalId, 'description': t.description,
    'version': t.version, 'last_modified': t.lastModified.toIso8601String(),
    'deleted': t.deleted,
  };

  static Map<String, dynamic> _productionToRow(Production p) => {
    'id': p.id, 'animal_id': p.animalId, 'date': _dateStr(p.date),
    'type': p.type, 'quantite': p.quantite, 'unite': p.unite,
    'prix_unitaire': p.prixUnitaire, 'notes': p.notes, 'transaction_id': p.transactionId,
    'version': p.version, 'last_modified': p.lastModified.toIso8601String(),
    'deleted': p.deleted,
  };

  static Map<String, dynamic> _geneticInfoToRow(GeneticInfo g) => {
    'animal_id': g.animalId, 'ebv': g.ebv,
    'inbreeding_coefficient': g.inbreedingCoefficient,
    'last_calculated_at': g.lastCalculatedAt.toIso8601String(),
    'version': g.version, 'last_modified': g.lastModified.toIso8601String(),
    'deleted': g.deleted,
  };

  // ═══════════════════════════════════════════════════════════════════
  // ROW CONVERSION: JSON → Model (for pull)
  // ═══════════════════════════════════════════════════════════════════

  static Animal _rowToAnimal(Map<String, dynamic> r) => Animal(
    id: r['id'], nom: r['nom'], espece: r['espece'], race: r['race'],
    sexe: r['sexe'], dateNaissance: _parseDate(r['date_naissance']),
    photoPath: r['photo_path'], photoBase64: r['photo_base64'],
    identifiant: r['identifiant'],
    dateAjout: DateTime.tryParse(r['date_ajout'] ?? '') ?? DateTime.now(),
    notes: r['notes'], mereId: r['mere_id'], pereId: r['pere_id'],
    prixAchat: (r['prix_achat'] as num?)?.toDouble(),
    statut: r['statut'] ?? 'Actif',
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Alimentation _rowToAlimentation(Map<String, dynamic> r) => Alimentation(
    id: r['id'], animalId: r['animal_id'], date: _parseDate(r['date']),
    typeAliment: r['type_aliment'], quantite: (r['quantite'] as num).toDouble(),
    unite: r['unite'], notes: r['notes'],
    prixUnitaire: (r['prix_unitaire'] as num?)?.toDouble(),
    transactionId: r['transaction_id'],
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Sante _rowToSante(Map<String, dynamic> r) => Sante(
    id: r['id'], animalId: r['animal_id'], date: _parseDate(r['date']),
    type: r['type'], description: r['description'],
    medicament: r['medicament'], veterinaire: r['veterinaire'],
    notes: r['notes'], cout: (r['cout'] as num?)?.toDouble(),
    estPaye: (r['est_paye'] ?? 1) == 1,
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Croissance _rowToCroissance(Map<String, dynamic> r) => Croissance(
    id: r['id'], animalId: r['animal_id'], date: _parseDate(r['date']),
    poids: (r['poids'] as num).toDouble(),
    taille: (r['taille'] as num?)?.toDouble(),
    etatPhysique: r['etat_physique'], notes: r['notes'],
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Rappel _rowToRappel(Map<String, dynamic> r) => Rappel(
    id: r['id'], animalId: r['animal_id'], titre: r['titre'],
    description: r['description'], dateRappel: _parseDate(r['date_rappel']),
    type: r['type'], estComplete: (r['est_complete'] ?? 0) == 1,
    dateCompletion: r['date_completion'] != null ? _parseDate(r['date_completion']) : null,
    recurrent: (r['recurrent'] ?? 0) == 1,
    intervalleJours: r['intervalle_jours'],
    intervalleHeures: r['intervalle_heures'],
    dateFin: r['date_fin'] != null ? _parseDate(r['date_fin']) : null,
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Reproduction _rowToReproduction(Map<String, dynamic> r) => Reproduction(
    id: r['id'], animalId: r['animal_id'],
    dateEvenement: _parseDate(r['date_evenement']),
    typeEvenement: r['type_evenement'], notes: r['notes'],
    datePrevueMiseBas: r['date_prevue_mise_bas'] != null ? _parseDate(r['date_prevue_mise_bas']) : null,
    partenaireId: r['partenaire_id'], succes: (r['succes'] ?? 1) == 1,
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Transaction _rowToTransaction(Map<String, dynamic> r) => Transaction(
    id: r['id'], type: r['type'], montant: (r['montant'] as num).toDouble(),
    date: _parseDate(r['date']), categorie: r['categorie'],
    animalId: r['animal_id'], description: r['description'],
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static Production _rowToProduction(Map<String, dynamic> r) => Production(
    id: r['id'], animalId: r['animal_id'], date: _parseDate(r['date']),
    type: r['type'], quantite: (r['quantite'] as num).toDouble(),
    unite: r['unite'], prixUnitaire: (r['prix_unitaire'] as num?)?.toDouble(),
    notes: r['notes'], transactionId: r['transaction_id'],
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  static GeneticInfo _rowToGeneticInfo(Map<String, dynamic> r) => GeneticInfo(
    animalId: r['animal_id'], ebv: (r['ebv'] as num).toDouble(),
    inbreedingCoefficient: (r['inbreeding_coefficient'] as num).toDouble(),
    lastCalculatedAt: _parseDate(r['last_calculated_at']),
    version: r['version'] ?? 1,
    lastModified: DateTime.tryParse(r['last_modified'] ?? '') ?? DateTime.now(),
    deleted: r['deleted'] ?? false,
  );

  // ─── DATE HELPERS ─────────────────────────────────────────────────
  /// Server stores dates as TEXT (YYYY-MM-DD) or ISO strings
  static DateTime _parseDate(dynamic value) {
    if (value == null) return DateTime.now();
    if (value is DateTime) return value;
    final str = value.toString();
    return DateTime.tryParse(str) ?? DateTime.now();
  }

  /// Format DateTime to YYYY-MM-DD for server TEXT columns
  static String _dateStr(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  // ─── AUTO-SYNC: Trigger full sync from any provider mutation ───────────
  /// Reads settings from SharedPreferences and performs a full sync if configured.
  /// Fire-and-forget — does not throw, logs errors silently.
  static Future<void> autoSync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverUrl = prefs.getString('agent_server_url') ?? '';
      final deviceId = prefs.getString('agent_device_id');
      final accessToken = prefs.getString('agent_access_token');
      final privateKey = prefs.getString('agent_private_key');

      if (serverUrl.isEmpty || deviceId == null || accessToken == null || privateKey == null) {
        // Not configured — skip silently
        return;
      }

      await fullSync(
        serverUrl: serverUrl,
        accessToken: accessToken,
        deviceId: deviceId,
        privateKeyPem: privateKey,
      );
    } catch (e) {
      // Silently ignore — auto-sync failures shouldn't break the UI
      debugPrint('[AutoSync] Error: $e');
    }
  }
}
