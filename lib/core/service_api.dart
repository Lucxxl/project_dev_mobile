/// Module : service_api.dart
///
/// Service réseau : appel du flux OFFICIEL « Open Data Nantes » des
/// disponibilités temps réel des parkings publics (Nantes Métropole,
/// API ODS Explore v2.1).
///
/// ---------------------------------------------------------------------
/// CE QUI A CHANGÉ À L'ÉTAPE 5 (point central de l'oral) :
///
/// Avant : l'API d'Angers étant en 404, le service inventait des données
/// (mocks) pour que l'app reste jolie.
///
/// Maintenant : le flux nantais est VIVANT (27 parkings, mis à jour
/// toutes les 2 minutes). Un service qui invente des chiffres à côté
/// d'une vraie donnée est un MALHONNÊTE LOGICIEL. Le contrat devient
/// donc :
///
///   ┌─ http.get(nantesApiUrl) ── 200 OK ──> vraies données parsées
///   │
///   └─ 4xx / 5xx / timeout / câble coupé / JSON cassé
///           └──> l'EXCEPTION REMONTE (rethrow)
///
/// et c'est le PROVIDER qui décide du plan B : afficher le cache SQLite
/// local, daté et identifié comme tel, plutôt que des chiffres fabriqués.
/// Pourquoi cette décision AU-DESSUS du service ? Parce que le service
/// réseau ne sait pas ce qu'est un « plan B » (cache ? mocks ? rien ?) :
/// il connaît HTTP, pas le produit. Chaque couche garde UNE seule
/// responsabilité (cf. cours Solidité/Architecture).
///
/// POURQUOI async/await plutôt que des callbacks `.then()` ? (cours
/// The_Future.pdf) : le code asynchrone SE LIT comme du code synchrone
/// (ligne après ligne), le try/catch capture les erreurs de la même
/// façon qu'en code bloquant, et la pile d'appels en cas de bug reste
/// intelligible. Les chaînes de `.then().then()` rendent au contraire
/// la lecture et la maintenance difficiles.
///
/// TESTABILITÉ (décision d'architecture) : le constructeur accepte
/// un [http.Client] EN INJECTION. En production on utilise le client
/// réel par défaut ; dans `test/service_api_test.dart` on injecte un
/// `MockClient` qui fabrique des réponses 200/404/timeout SANS réseau.
/// Un test unitaire ne doit jamais dépendre d'internet (lenteur,
/// résultats non reproductibles).
library;

import 'dart:async';
import 'dart:convert'; // json.decode / json.encode

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/parking_model.dart';
import 'constantes.dart';

class ApiService {
  // -------------------------------------------------------------------
  // Dépendances injectées (pattern vu en cours : une classe ne
  // construit pas ses propres dépendances, elle les REÇOIT).
  // -------------------------------------------------------------------

  /// Client HTTP : celui de production par défaut, remplaçable en test.
  final http.Client _client;

  /// Délai maximal de réponse (voir commentaires de la constante).
  final Duration _timeout;

  ApiService({
    http.Client? client,
    Duration? timeout,
  })  : _client = client ?? http.Client(),
        _timeout = timeout ?? reseauDelaiMaximal;

  // -------------------------------------------------------------------
  // Méthode principale
  // -------------------------------------------------------------------

  /// Récupère la liste des parkings auprès du flux officiel nantais.
  ///
  /// Contrat envers l'appelant : renvoie les données parsées, OU lève
  /// l'exception technique qui les empêche d'arriver (timeout, 404,
  /// câble débranché, JSON inattendu). L'appelant — le provider —
  /// est celui qui sait quoi faire d'une panne : garder le cache.
  Future<List<ParkingModel>> fetchParkings() async {
    // L'appel réseau EST HORS try/catch volontairement : on ne capture
    // que pour TRADUIRE l'erreur en message lisible, puis on la RELANCE
    // (`throw`). Capturer pour masquer aurait recréé le piège des mocks.
    final http.Response reponse;
    try {
      // APPEL RÉSEAU asynchrone : `await` met la méthode en attente
      // SANS bloquer le thread UI (le render et les animations
      // continuent, cf. cours sur les Future).
      //
      // `.timeout(...)` : si aucune réponse n'arrive au-delà du délai,
      // une [TimeoutException] est levée. Sans ce garde-fou, l'app
      // pourrait rester « en chargement » indéfiniment (serveur
      // mourant, portail captif, etc.).
      reponse = await _client
          .get(
            Uri.parse(nantesApiUrl),
            headers: <String, String>{
              // Bonne pratique HTTP : déclarer ce qu'on accepte.
              'Accept': 'application/json',
            },
          )
          .timeout(_timeout);
    } on TimeoutException {
      // Cas isolé exprès : c'est l'erreur la plus fréquente en mobilité
      // (tunnel, ascenseur, réseau saturé). On la journalise puis on la
      // relance telle quelle pour que le provider choisisse le plan B.
      debugPrint('ApiService : pas de réponse au bout de '
          '${_timeout.inSeconds} s, exception relancée.');
      rethrow;
    } on http.ClientException catch (e) {
      // « Câble débranché », DNS injoignable, TLS cassé... : typique
      // du mode avion. On documente la cause dans le message pour que
      // le bandeau d'erreur soit parlant, puis rethrow.
      throw Exception('Connexion impossible au serveur Open Data : $e');
    }

    if (reponse.statusCode != 200) {
      // On transforme délibérément un code d'erreur en EXCEPTION :
      // c'est le chemin normal du catch de l'appelant (plus lisible
      // que des `if` qui remontent toute la chaîne d'appels).
      throw Exception(
        'Réponse inattendue du serveur Open Data : code HTTP '
        '${reponse.statusCode}',
      );
    }

    // Le parsing, lui, n'est PAS protégé : un JSON qui change de forme
    // doit faire du BRUIT (exception visible du provider) plutôt que
    // silencieusement renvoyer une liste vide « has been looking fine ».
    return _parseParkings(reponse.body);
  }

  // -------------------------------------------------------------------
  // Utilitaires de parsing
  // -------------------------------------------------------------------

  /// Convertit le corps JSON du flux ODS Explore v2.1 en modèles typés.
  ///
  /// Forme réelle de la réponse (vérifiée en direct sur le serveur) :
  /// ```json
  /// { "total_count": 27,
  ///   "results": [ { "grp_identifiant": 1, "grp_nom": "FEYDEAU", ... }, ... ] }
  /// ```
  /// Toute autre forme lève une [FormatException] : mieux vaut une panne
  /// bruyante qu'un mal silencieux.
  ///
  /// La désérialisation élémentaire délègue à [_parkingDepuisFluxNantais] :
  /// le service réseau ne connaît qu'UNE traduction, celle de CE flux ;
  /// si un second flux arrive, on ajoutera une fonction, pas un `if`.
  List<ParkingModel> _parseParkings(String corpsJson) {
    final dynamic decoded = json.decode(corpsJson);

    if (decoded is! Map<String, dynamic> ||
        decoded['results'] is! List<dynamic>) {
      throw const FormatException(
        'Format JSON inattendu : objet avec une liste "results" attendue '
        '(API ODS Explore v2.1).',
      );
    }

    final List<dynamic> resultats = decoded['results'] as List<dynamic>;
    final List<ParkingModel> parkings = <ParkingModel>[];

    for (final dynamic element in resultats) {
      final ParkingModel? parking = _parkingDepuisFluxNantais(
        element as Map<String, dynamic>,
      );
      // Un enregistrement sans coordonnées est INDESSINABLE sur une
      // carte : plutôt que de pourrir l'affichage avec un point à
      // (0,0) — le golfe de Guinée ! — on le saute en le journalisant.
      if (parking != null) parkings.add(parking);
    }

    if (parkings.isEmpty) {
      throw const FormatException(
        'Réponse Open Data vide après filtrage : aucune donnée exploitable.',
      );
    }
    return parkings;
  }

  /// Traduit UN enregistrement brut du flux nantais en [ParkingModel].
  ///
  /// Le nom des colonnes vient de l'éditeur (`grp_*`) : cette fonction
  /// est le SEUL endroit du projet qui les connaît. Les noms de champ
  /// internes au projet restent lisibles partout ailleurs.
  ///
  /// Renvoie `null` (et journalise) si l'enregistrement est inutilisable
  /// en tant que point de carte : pas de `location`, ou un identifiant
  /// manquant qui empêcherait tout rafraîchissement propre.
  ParkingModel? _parkingDepuisFluxNantais(Map<String, dynamic> brut) {
    final String id = brut['grp_identifiant']?.toString() ?? '';
    if (id.isEmpty) {
      debugPrint('ApiService : enregistrement sans grp_identifiant, ignoré.');
      return null;
    }

    // `location` est un objet {lat, lon} fourni par l'ODS quand la
    // colonne est géolocalisée. On reste défensif : le schéma du jeu
    // peut évoluer, et un null ici ne doit pas faire planter la carte.
    final dynamic location = brut['location'];
    if (location is! Map) {
      debugPrint('ApiService : parking $id sans coordonnées GPS, ignoré.');
      return null;
    }
    final double? latitude = _toNullableDouble(location['lat']);
    final double? longitude = _toNullableDouble(location['lon']);
    if (latitude == null || longitude == null) {
      debugPrint('ApiService : parking $id avec coordonnées invalides, '
          'ignoré.');
      return null;
    }

    // Horodatage : `null` toléré (inconnu), sinon DateTime en UTC ;
    // `toLocal()` le convertit aussitôt pour que l'affichage et les
    // comparaisons de fraîcheur travaillent dans le fuseau du téléphone.
    final String? brutHorodatage = brut['grp_horodatage']?.toString();

    return ParkingModel(
      id: id,
      nom: brut['grp_nom']?.toString() ?? 'Parking inconnu',
      latitude: latitude,
      longitude: longitude,
      // Places libres pour clients HORAIRES (voir modèle : c'est bien
      // le dénominateur voulu par l'éditeur, pas la capacité physique).
      placesDisponibles: _toInt(brut['grp_disponible']),
      totalPlaces: _toInt(brut['grp_exploitation']),
      // L'adresse sert de « quartier » à afficher : plus utile qu'un
      // arrondi admin, et c'est le seul libellé de position fourni.
      quartier: brut['adresse']?.toString() ?? '',
      codeStatut: brut['grp_statut'] is int
          ? brut['grp_statut'] as int
          : ParkingModel.statutOuvert,
      seuilComplet: _toInt(brut['grp_complet']),
      horodatageDonnee:
          brutHorodatage == null ? null : DateTime.tryParse(brutHorodatage)?.toLocal(),
      // Le flux temps réel NE DIT RIEN du tarif, du caractère couvert,
      // du PMR ni du vélo : on laisse les valeurs par défaut du modèle
      // (fausses mais marquées comme telles, `tarifFourni` restant
      // false) plutôt que d'inventer : l'UI écrira « non communiqué ».
    );
  }

  /// Convertit une valeur JSON en [int] (0 si absente ou bizarre) :
  /// l'ODS renvoie des int, mais un champ optionnel peut être null.
  static int _toInt(dynamic valeur) {
    if (valeur is int) return valeur;
    if (valeur is double) return valeur.round();
    if (valeur is String) return int.tryParse(valeur) ?? 0;
    return 0;
  }

  /// Comme [_toInt] mais renvoie `null` quand la valeur est absente ou
  /// illisible : le NULL est ici une information (coordonnée manquante),
  /// le convertir en 0.0 serait un mensonge géographique.
  static double? _toNullableDouble(dynamic valeur) {
    if (valeur is double) return valeur;
    if (valeur is int) return valeur.toDouble();
    if (valeur is String) return double.tryParse(valeur);
    return null;
  }
}
