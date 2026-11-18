/// Module : service_api.dart
///
/// Service réseau : appel de l'API officielle des parkings d'Angers,
/// avec REPLI AUTOMATIQUE (fallback) sur les données simulées.
///
/// ---------------------------------------------------------------------
/// PHILOSOPHIE DU FALLBACK (point central de l'oral) :
///
///   ┌─ http.get(angersApiUrl) ── 200 OK ──> données officielles ─┐
///   │                                                            v
///   └─ 404 / 500 / timeout / câble coupé ──> generateMockParkings()
///
///  L'utilisateur ne voit JAMAIS une app vide ou plantée : soit il a
///  la vraie donnée, soit une donnée simulée vraisemblable. C'est la
///  RÉSILIENCE : dégradation gracieuse plutôt qu'exception bloquante.
///  Le drapeau [dernierAppelEtaitRepli] permet à l'UI de prévenir,
///  en toute honnêteté, que les chiffres affichés sont simulés.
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
import 'mock_parkings.dart';

class ApiService {
  // -------------------------------------------------------------------
  // Dépendances injectées (pattern vu en cours : une classe ne
  // construit pas ses propres dépendances, elle les REÇOIT).
  // -------------------------------------------------------------------

  /// Client HTTP : celui de production par défaut, remplaçable en test.
  final http.Client _client;

  /// Délai maximal de réponse (voir commentaires de la constante).
  final Duration _timeout;

  /// Vrai si le DERNIER [fetchParkings] a dû utiliser le repli mock.
  /// L'UI peut s'en servir pour afficher un bandeau
  /// « Données simulées (API indisponible) ».
  bool _dernierAppelEtaitRepli = false;

  ApiService({
    http.Client? client,
    Duration? timeout,
  })  : _client = client ?? http.Client(),
        _timeout = timeout ?? reseauDelaiMaximal;

  /// Indique si la dernière récupération vient des mocks (repli).
  bool get dernierAppelEtaitRepli => _dernierAppelEtaitRepli;

  // -------------------------------------------------------------------
  // Méthode principale
  // -------------------------------------------------------------------

  /// Récupère la liste des parkings.
  ///
  /// Contrat envers l'appelant : renvoie TOUJOURS une liste exploitable
  /// (jamais d'exception qui remonte, jamais `null`) :
  ///  - succès réseau (HTTP 200) => données officielles parsées ;
  ///  - 404 / 5xx / timeout / pas de câble / JSON invalide => les 18
  ///    parkings simulés ([generateMockParkings]).
  Future<List<ParkingModel>> fetchParkings() async {
    try {
      // APPEL RÉSEEL asynchrone : `await` met la méthode en attente
      // SANS bloquer le thread UI (le render et les animations
      // continuent, cf. cours sur les Future).
      //
      // `.timeout(...)` : si aucune réponse n'arrive au-delà du délai,
      // une [TimeoutException] est levée et capturée ci-dessous.
      // Sans ce garde-fou, l'app pourrait rester « en chargement »
      // indéfiniment (serveur mourant, portail captif, etc.).
      final http.Response reponse = await _client
          .get(
            Uri.parse(angersApiUrl),
            headers: <String, String>{
              // Bonne pratique HTTP : déclarer ce qu'on accepte +
              // s'identifier proprement vis-à-vis du serveur.
              'Accept': 'application/json',
            },
          )
          .timeout(_timeout);

      if (reponse.statusCode == 200) {
        final List<ParkingModel> parkings = _parseParkings(reponse.body);
        _dernierAppelEtaitRepli = false;
        return parkings;
      }

      // On transforme délibérément un code d'erreur en EXCEPTION :
      // c'est le chemin normal du catch (plus lisible que des `if`
      // imbriqués). Le 404 d'Angers atterrit exactement ici.
      throw Exception('Erreur API : code ${reponse.statusCode}');
    } on TimeoutException {
      // Cas isolé exprès : c'est l'erreur la plus fréquente en mobilité
      // (tunnel, ascenseur, réseau saturé). On la log proprement puis
      // on tombe dans le repli commun ci-dessous.
      debugPrint('ApiService : timeout après ${_timeout.inSeconds} s, '
          'bascule sur les données simulées.');
      _dernierAppelEtaitRepli = true;
      return generateMockParkings();
    } catch (e) {
      // Repli GÉNÉRAL : erreur 404/500, connexion coupée
      // (ClientException), JSON invalide (FormatException)...
      //
      // POURQUOI un catch « large » ici, alors qu'on enseigne
      // habituellement de capturer fin ? Parce que la promesse faite
      // à l'appelant est absolue : « tu auras toujours des données ».
      // Toute erreur technique doit donc converger vers le même plan B.
      // On ne l'AVALLE pas pour autant : debugPrint garde la trace
      // exacte de la cause dans la console du développeur.
      debugPrint('ApiService : mode dégradé, données simulées chargées '
          '(cause : $e)');
      _dernierAppelEtaitRepli = true;
      return generateMockParkings();
    }
  }

  // -------------------------------------------------------------------
  // Utilitaires de parsing
  // -------------------------------------------------------------------

  /// Convertit le corps JSON de la réponse en modèles typés.
  ///
  /// Tolérance de forme : certaines APIs open data renvoient la liste
  /// BRUTE (`[...]`), d'autres l'emballent dans un objet
  /// (`{ "parkings": [...] }`). On accepte les deux, tout le reste
  /// lève une [FormatException] -> repli mock (voir catch ci-dessus).
  ///
  /// La désérialisation elementaire délègue à [ParkingModel.fromJson]
  /// (Source : Le langage Dart.pdf) : le service réseau ne connaît
  /// AUCUN champ métier, un seul endroit sait lire un parking.
  List<ParkingModel> _parseParkings(String corpsJson) {
    final dynamic decoded = json.decode(corpsJson);

    final List<dynamic> listeJson;
    if (decoded is List<dynamic>) {
      listeJson = decoded;
    } else if (decoded is Map<String, dynamic> &&
        decoded['parkings'] is List<dynamic>) {
      listeJson = decoded['parkings'] as List<dynamic>;
    } else {
      throw const FormatException(
          'Format JSON inattendu : liste de parkings attendue');
    }

    return listeJson
        .map((element) =>
            ParkingModel.fromJson(element as Map<String, dynamic>))
        .toList(growable: false);
  }
}
