/// FFIXTURES DES TESTS — flux « Open Data Nantes ».
///
/// POURQUOI DES FIXTURES CAPTURÉES PLUTÔT QU'UN FAUX JSON INVENTÉ ? (oral)
///  Les Map ci-dessous sont la capture VERBATIM de la réponse réelle du
///  flux officiel (27 parkings, capture du 20/11/2026). Le JSON que nos
///  tests valident est donc exactement celui de la Métropole : si un
///  champ changeait de nom côté serveur, ces fixtures, elles, ne
///  bougent pas et le test resterait vert à tort... c'est le risque de
///  tout test avec des données figées. C'est le meilleur compromis :
///  déterminisme (le test ne dépend pas du réseau) + fidélité (la forme
///  est réelle, pas imaginaire).
///
///  Trois profils réels, volontairement différents :
///   - FEYDEAU    : statut 5 (OUVERT), 166/490 places -> cas nominal ;
///   - LES NEFS   : statut 0 (comptage HS), 0/0       -> cas limite ;
///   - MEDIATHEQUE: statut 5 (OUVERT), 237/398 places -> 2e nominal.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';
import 'package:projet_final_devmobile/services/local_db.dart';

/// Enregistrement ODS « FEYDEAU » : capture verbatim de l'API.
const Map<String, dynamic> enregistrementFeydeau = <String, dynamic>{
  'grp_identifiant': 1,
  'grp_nom': 'FEYDEAU',
  'grp_statut': 5,
  'grp_disponible': 166,
  'grp_exploitation': 490,
  'grp_complet': 10,
  'grp_horodatage': '2026-11-20T17:38:41+00:00',
  'adresse': 'Parvis Neptune',
  'location': <String, dynamic>{'lon': -1.552558781065703, 'lat': 47.21407529472319},
};

/// Enregistrement ODS « LES NEFS » : le comptage est hors service
/// (statut 0). Capture verbatim.
const Map<String, dynamic> enregistrementNefsComptageHs = <String, dynamic>{
  'grp_identifiant': 47,
  'grp_nom': 'LES NEFS',
  'grp_statut': 0,
  'grp_disponible': 0,
  'grp_exploitation': 0,
  'grp_complet': 0,
  'grp_horodatage': '2026-11-20T17:38:41+00:00',
  'adresse': '61 Boulevard de la Prairie au Duc',
  'location': <String, dynamic>{
    'lon': -1.5632873817591502,
    'lat': 47.204092541956626,
  },
};

/// Enregistrement ODS « MEDIATHEQUE » : capture verbatim.
const Map<String, dynamic> enregistrementMediatheque = <String, dynamic>{
  'grp_identifiant': 6,
  'grp_nom': 'MEDIATHEQUE',
  'grp_statut': 5,
  'grp_disponible': 237,
  'grp_exploitation': 398,
  'grp_complet': 10,
  'grp_horodatage': '2026-11-20T17:38:41+00:00',
  'adresse': 'Rue Neuve des Capucins',
  'location': <String, dynamic>{
    'lon': -1.5623381737543782,
    'lat': 47.21087082120933,
  },
};

/// Les trois enregistrements valides du flux.
const List<Map<String, dynamic>> enregistrementsOds = <Map<String, dynamic>>[
  enregistrementFeydeau,
  enregistrementNefsComptageHs,
  enregistrementMediatheque,
];

/// Enregistrement sans coordonnées GPS : le serveur envoie parfois des
/// fiches incomplètes. L'app doit les IGNORER (un parking sans position
/// est invisitable sur une carte) sans crasher.
const Map<String, dynamic> enregistrementSansLocation = <String, dynamic>{
  'grp_identifiant': 98,
  'grp_nom': 'SANS GPS',
  'grp_statut': 5,
  'grp_disponible': 5,
  'grp_exploitation': 50,
  'grp_complet': 1,
  'grp_horodatage': '2026-11-20T17:38:41+00:00',
  'adresse': 'Nulle part',
};

/// Enregistrement sans identifiant : même traitement (jeté).
const Map<String, dynamic> enregistrementSansIdentifiant = <String, dynamic>{
  'grp_nom': 'SANS ID',
  'grp_statut': 5,
  'grp_disponible': 5,
  'grp_exploitation': 50,
  'grp_complet': 1,
  'grp_horodatage': '2026-11-20T17:38:41+00:00',
  'location': <String, dynamic>{'lon': -1.55, 'lat': 47.21},
};

// ---------------------------------------------------------------------------
// Réponses HTTP prêtes à l'emploi (MockClient)
// ---------------------------------------------------------------------------

/// Enveloppe ODS Explore v2.1 authentique : `{ total_count, results }`.
String reponseOds(List<Map<String, dynamic>> resultats) {
  return jsonEncode(<String, dynamic>{
    'total_count': resultats.length,
    'results': resultats,
  });
}

/// Réponse standard du flux : les trois captures réelles.
http.Response reponseOdsStandard() =>
    http.Response(reponseOds(enregistrementsOds), 200);

/// MockClient « câble débranché » : reproduit la panne réseau exacte
/// vécue au téléphone en mode avion (`ClientException`, pas de réponse).
MockClient clientPanneReseau() {
  return MockClient((_) async => throw http.ClientException('Câble débranché (test)'));
}

/// MockClient qui ne répond JAMAIS : simule un serveur qui met plus de
/// temps que le timeout (8 s) de [ApiService].
MockClient clientSansReponse() {
  return MockClient((_) async => Completer<http.Response>().future);
}

/// MockClient qui répond [code] avec [corps] (à chaque appel).
MockClient clientRepondant(int code, {String corps = ''}) {
  return MockClient((_) async => http.Response(corps, code));
}

// ---------------------------------------------------------------------------
// Modèles de test
// ---------------------------------------------------------------------------

/// Horodatage des captures ODS ci-dessus.
final DateTime horodatageCaptures =
    DateTime.utc(2026, 11, 20, 17, 38, 41);

/// Fabrique un modèle local (mêmes noms de champs que la base SQLite).
/// Les valeurs par défaut décrivent un parking OUVERT et récent.
ParkingModel parkingDeTest({
  String id = 'T1',
  String nom = 'Parking de test',
  double latitude = 47.21,
  double longitude = -1.55,
  int placesDisponibles = 50,
  int totalPlaces = 100,
  int codeStatut = ParkingModel.statutOuvert,
  int seuilComplet = 0,
  DateTime? horodatageDonnee,
  String quartier = 'Test',
}) {
  return ParkingModel(
    id: id,
    nom: nom,
    latitude: latitude,
    longitude: longitude,
    placesDisponibles: placesDisponibles,
    totalPlaces: totalPlaces,
    codeStatut: codeStatut,
    seuilComplet: seuilComplet,
    horodatageDonnee: horodatageDonnee ?? DateTime.now(),
    quartier: quartier,
  );
}

/// Trois modèles prêts : un par profil du flux réel.
List<ParkingModel> modelesDuFlux() => const <ParkingModel>[
      ParkingModel(
        id: '1',
        nom: 'FEYDEAU',
        latitude: 47.21407529472319,
        longitude: -1.552558781065703,
        placesDisponibles: 166,
        totalPlaces: 490,
        codeStatut: ParkingModel.statutOuvert,
        seuilComplet: 10,
        horodatageDonnee: null,
        quartier: 'Parvis Neptune',
      ),
      ParkingModel(
        id: '47',
        nom: 'LES NEFS',
        latitude: 47.204092541956626,
        longitude: -1.5632873817591502,
        placesDisponibles: 0,
        totalPlaces: 0,
        codeStatut: ParkingModel.statutComptageHorsService,
        seuilComplet: 0,
        horodatageDonnee: null,
        quartier: '61 Boulevard de la Prairie au Duc',
      ),
      ParkingModel(
        id: '6',
        nom: 'MEDIATHEQUE',
        latitude: 47.21087082120933,
        longitude: -1.5623381737543782,
        placesDisponibles: 237,
        totalPlaces: 398,
        codeStatut: ParkingModel.statutOuvert,
        seuilComplet: 10,
        horodatageDonnee: null,
        quartier: 'Rue Neuve des Capucins',
      ),
    ];

// ---------------------------------------------------------------------------
// Cache local factice (test double du CacheLocal SQLite)
// ---------------------------------------------------------------------------

/// Cache factice pour les tests du provider : remplace SQLite par une
/// simple variable en mémoire, avec des COMMANDEURS pour observer qui
/// lit et qui écrit (exigence de test : « prouver » une interaction,
/// pas seulement vérifier un résultat).
///
/// C'est un « test double » du contrat [CacheLocal] — le vrai (LocalDb)
/// a ses propres tests dans test/local_db_test.dart.
class CacheDeTest implements CacheLocal {
  CacheDeTest({
    List<ParkingModel>? contenu,
    this.erreurEnLecture,
    this.erreurEnEcriture,
    this.dateSauvegarde,
  }) : contenu = contenu ?? <ParkingModel>[];

  /// Ce que contient la « base » : liste vide = cache jamais écrit
  /// (même contrat que l'interface [CacheLocal] côté SQLite).
  List<ParkingModel> contenu;

  /// Si non nulle, [getCache] lève cette erreur (base corrompue...).
  final Object? erreurEnLecture;

  /// Si non nulle, [saveParkings] lève cette erreur (disque plein...).
  final Object? erreurEnEcriture;

  /// Ce que répondra [dernierEnregistrement] (null : jamais écrit).
  DateTime? dateSauvegarde;

  /// Nombre de lectures et écritures : les assertions « combien de fois »
  /// prouvent par exemple que le provider ne relit pas le cache à vide.
  int lectures = 0;
  int sauvegardes = 0;

  @override
  Future<List<ParkingModel>> getCache() async {
    lectures++;
    if (erreurEnLecture != null) throw erreurEnLecture!;
    return contenu;
  }

  @override
  Future<void> saveParkings(List<ParkingModel> parkings) async {
    sauvegardes++;
    if (erreurEnEcriture != null) throw erreurEnEcriture!;
    contenu = List<ParkingModel>.unmodifiable(parkings);
    dateSauvegarde = DateTime.now();
  }

  @override
  Future<DateTime?> dernierEnregistrement() async => dateSauvegarde;
}
