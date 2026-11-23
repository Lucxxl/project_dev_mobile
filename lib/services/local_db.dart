/// Module : local_db.dart
///
/// Cache LOCAL des parkings, en SQLite (base de données embarquée,
/// zéro serveur : le fichier vit sur le téléphone).
///
/// ---------------------------------------------------------------------
/// POURQUOI UNE BASE LOCALE, ALORS QU'ON A UNE VRAIE API ? (oral)
///
/// L'API des parkings est excellente... quand elle répond. Or un
/// téléphone vit en mobilité : parking souterrain sans réseau, mode
/// avion, serveur de la Métropole en maintenance. Sans cache, l'app
/// afficherait alors un écran vide ou une erreur — inacceptable pour
/// une appli utilitaire.
///
/// La stratégie (pattern « cache-first, network-refresh ») :
///   1. au démarrage, on affiche TOUT DE SUITE la dernière sauvegarde
///      SQLite (l'écran n'est jamais vide, même en mode avion) ;
///   2. en parallèle, on retente l'API ; si elle répond, on écrase
///      l'écran et on réécrit la sauvegarde pour la prochaine panne.
///
/// C'est ce qu'on appelle la RÉSILIENCE : la panne réseau devient un
/// ralentissement (des données un peu vieilles, clairement affichées
/// comme telles) et non une crash. Honnête envers l'utilisateur parce
/// que la DATE de sauvegarde est visible à l'écran.
///
/// ---------------------------------------------------------------------
/// POURQUOI UN [CacheLocal] ABSTRAIT, ALORS QU'UNE CLASSE SUFFIRAIT ?
///
/// Les tests unitaires tournent sur ordinateur, sans plugin Flutter :
/// y injecter la « vraie » classe SQLite obligerait à mocker les
/// canaux de plugin. Avec une interface, le test du provider injecte
/// un faux cache en mémoire (3 lignes de Dart), tandis que le test
/// d'intégration de [LocalDbService], lui, tape dans une vraie base
/// SQLite en mémoire (`sqflite_common_ffi`). Chacun teste sa couche.
library;

import 'package:path/path.dart' show join;
import 'package:sqflite/sqflite.dart';

import '../models/parking_model.dart';

/// Contrat minimal dont le provider a besoin pour survivre sans réseau.
abstract class CacheLocal {
  /// Derniers parkings sauvegardés (liste vide si jamais on n'a rien
  /// enregistré — par exemple première installation hors connexion).
  Future<List<ParkingModel>> getCache();

  /// Remplace la sauvegarde entière par [parkings] (opération atomique :
  /// soit tout est écrit, soit rien — on ne laisse jamais une moitié de
  /// liste « neuve » mélangée avec une moitié « vieille »).
  Future<void> saveParkings(List<ParkingModel> parkings);

  /// Date de la dernière sauvegarde réussie (null si cache jamais écrit).
  /// Sert au bandeau « données du 20/11 à 18:03 ».
  Future<DateTime?> dernierEnregistrement();
}

/// Implémentation SQLite du [CacheLocal], prête pour l'oral :
/// une seule table, toutes les écritures dans une transaction.
///
/// DÉPENDANCES INJECTABLES (comme [ApiService]) :
///  - [fabrique] : la fabrique de base de données. Par défaut celle du
///    plugin sqflite (SQLite natif sur Android) ; en test on passe
///    `databaseFactoryFfi` pour une vraie SQLite... en mémoire.
///  - [chemin] : chemin du fichier. Par défaut dans le répertoire privé
///    de l'app ; en test, `inMemoryDatabasePath` (rien n'est écrit sur
///    le disque, les tests sont donc isolés et rapides).
class LocalDbService implements CacheLocal {
  // -------------------------------------------------------------------
  // Schéma de la base (le DDL, « Data Definition Language »)
  // -------------------------------------------------------------------

  /// Nom du fichier SQLite, dans le dossier privé de l'app.
  static const String _nomFichier = 'parkings_nantes.db';

  /// Version du schéma. Passée à 2 le jour où on ajoutera une colonne :
  /// SQLite exécutera alors [onUpgrade] au lieu d'écraser la base.
  static const int _version = 1;

  /// Nom de l'unique table (on ne fait pas de relation ici : un seul
  /// type d'entité => une seule table, la simplicité est une qualité).
  static const String _table = 'parkings';

  /// Colonne technique AJOUTÉE À CHAQUE LIGNE : horodatage (en
  /// millisecondes UTC) de la sauvegarde. Elle n'existe PAS dans le
  /// modèle métier, car elle décrit la LIGNE, pas le PARKING.
  static const String _colonneSauvegarde = 'sauvegarde';

  static const String _creationTable = '''
    CREATE TABLE $_table (
      id                 TEXT    PRIMARY KEY,
      nom                TEXT    NOT NULL,
      latitude           REAL    NOT NULL,
      longitude          REAL    NOT NULL,
      placesDisponibles  INTEGER NOT NULL,
      totalPlaces        INTEGER NOT NULL,
      quartier           TEXT    NOT NULL,
      estCouvert         INTEGER NOT NULL,
      estHandicap        INTEGER NOT NULL,
      accepteVelo        INTEGER NOT NULL,
      tarifParHeure      REAL    NOT NULL,
      tarifFourni        INTEGER NOT NULL,
      codeStatut         INTEGER NOT NULL,
      seuilComplet       INTEGER NOT NULL,
      horodatageDonnee   TEXT,
      $_colonneSauvegarde INTEGER NOT NULL
    )
  ''';

  // -------------------------------------------------------------------
  // Dépendances et état d'ouverture
  // -------------------------------------------------------------------

  /// Fabrique de bases injectée (null = celle du plugin sqflite).
  /// Publique car c'est UN paramètre de configuration, pas un état
  /// interne : le constructeur nomme ce qu'il reçoit (`this.` direct),
  /// ce qui évite le lint `prefer_initializing_formals`.
  final DatabaseFactory? fabrique;

  /// Chemin du fichier (null = dossier privé de l'app). Publique et
  /// documenté pour les mêmes raisons que [fabrique].
  final String? chemin;

  /// Ouverture PIGNY (lazy) et MÉMOISÉE : les premiers appels
  /// [getCache]/[saveParkings] déclenchent TOUS LA MÊME ouverture
  /// unique, sans qu'on ait besoin d'un `main()` qui « prépare » la
  /// base en tâche de fond (et sans jamais ouvrir deux handles sur le
  /// même fichier, ce qui est la recette des deadlocks SQLite).
  Future<Database>? _ouverture;

  /// Constructeur. Sans argument en production ; testable tel quel.
  LocalDbService({this.fabrique, this.chemin});

  // -------------------------------------------------------------------
  // Implémentation du contrat CacheLocal
  // -------------------------------------------------------------------

  @override
  Future<List<ParkingModel>> getCache() async {
    final Database db = await _base();
    final List<Map<String, Object?>> lignes = await db.query(_table);

    // Pas de conversion manuelle champ par champ : les colonnes portent
    // EXACTEMENT les clés de ParkingModel.toJson (même orthographe, voir
    // le DDL), donc fromJson sait relire une ligne telle quelle. C'est
    // la symétrie sérialisation/désérialisation qui rend ça possible.
    return lignes
        .map((ligne) => ParkingModel.fromJson(ligne))
        .toList(growable: false);
  }

  @override
  Future<void> saveParkings(List<ParkingModel> parkings) async {
    if (parkings.isEmpty) return; // garde-fou : on n'écrase pas un bon
    // cache avec une réponse vide (le vide n'est jamais une info utile).

    final Database db = await _base();
    final int maintenant = DateTime.now().toUtc().millisecondsSinceEpoch;

    // BATCH = requêtes groupées envoyées en UNE transaction unique.
    // Pourquoi c'est important ici :
    //  1. ATOMICITÉ : delete + insert réussissent ensemble ou échouent
    //     ensemble. Un crash au milieu laisse l'ANCIEN cache intact ;
    //  2. RAPIDITÉ : une transaction = un seul sync disque. Faire 27
    //     INSERT séparés serait ~50 fois plus lent (et usant en flash).
    final Batch batch = db.batch();
    batch.delete(_table);
    for (final ParkingModel parking in parkings) {
      batch.insert(_table, _versLigne(parking, maintenant));
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<DateTime?> dernierEnregistrement() async {
    final Database db = await _base();
    // MAX() en SQL plutôt que `dart collect` : SQLite parcourt la table
    // une fois, nous renvoie UN scalaire. Simple et optimal.
    final List<Map<String, Object?>> res = await db.rawQuery(
      'SELECT MAX($_colonneSauvegarde) AS ms FROM $_table',
    );
    final Object? millisecondes = res.isEmpty ? null : res.first['ms'];
    if (millisecondes is! int) return null; // table vide => jamais écrit
    return DateTime.fromMillisecondsSinceEpoch(millisecondes, isUtc: true)
        .toLocal();
  }

  /// Ferme la base (utile en test, et propre en fin de vie de l'app).
  Future<void> fermer() async {
    final Future<Database>? enCours = _ouverture;
    _ouverture = null;
    if (enCours != null) {
      final Database db = await enCours;
      await db.close();
    }
  }

  // -------------------------------------------------------------------
  // Interne
  // -------------------------------------------------------------------

  /// Retourne la base, en l'ouvrant à la première demande (voir champ).
  Future<Database> _base() => _ouverture ??= _ouvrir();

  Future<Database> _ouvrir() async {
    final String cheminBase = chemin ??
        // getDatabasesPath() = dossier privé de l'app : aucune autre
        // appli n'y a accès (conformité RGPD : nos caches ne traînent
        // pas sur la carte SD partagée).
        join(await getDatabasesPath(), _nomFichier);

    // Deux chemins, un seul schéma : la fabrique injectée (tests,
    // desktop) ou celle du plugin sqflite (Android/iOS, par défaut).
    final OpenDatabaseOptions options = OpenDatabaseOptions(
      version: _version,
      // `onCreate` ne s'exécute QUE si la base n'existe pas encore :
      // à la deuxième ouverture de l'app, rien n'est recréé, le cache
      // précédemment sauvegardé est retrouvé tel quel. C'est LA
      // persistance que l'utilisateur vérifiera en mode avion.
      onCreate: (db, version) => db.execute(_creationTable),
    );

    final DatabaseFactory? fabriqueBase = fabrique;
    if (fabriqueBase != null) {
      return fabriqueBase.openDatabase(cheminBase, options: options);
    }
    // Fabrique globale du plugin sqflite (enregistrée par Flutter).
    return databaseFactory.openDatabase(cheminBase, options: options);
  }

  /// Aplanit un modèle en « ligne » SQLite : une `Map<String, Object?>`
  /// dont les valeurs sont uniquement TEXT / INTEGER / REAL / NULL, les
  /// quatre types natifs de SQLite.
  ///
  /// Deux conversions, expliquées à l'oral :
  ///  - booléen -> 0/1 : SQLite n'a PAS de type BOOLEAN, seulement des
  ///    INTEGER (c'est historique, voir la doc « datatype determination»
  ///    de SQLite). On le fait NOUS-MÊMES pour que le dictionnaire de
  ///    correspondance reste écrit en clair dans le code ;
  ///  - DateTime -> déjà géré en amont : [ParkingModel.toJson] écrit
  ///    l'ISO 8601 en String, format triable et relisible sans ambiguïté.
  Map<String, Object?> _versLigne(ParkingModel parking, int sauvegardeMs) {
    final Map<String, dynamic> json = parking.toJson();
    return <String, Object?>{
      for (final MapEntry<String, dynamic> entree in json.entries)
        entree.key: entree.value is bool
            ? (entree.value as bool ? 1 : 0)
            : entree.value,
      _colonneSauvegarde: sauvegardeMs,
    };
  }
}
