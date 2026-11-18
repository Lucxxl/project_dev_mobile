/// Gestion d'état (State Management) de la liste des parkings.
///
/// Rôle du Provider (pattern vu en cours) :
///  - C'est la SOURCE DE VÉRITÉ des parkings affichés à l'écran.
///  - Les widgets ne parlent jamais aux services directement : ils
///    lisent l'état ici et écoutent les changements.
///  - [ChangeNotifier] fournit `notifyListeners()` : quand les données
///    changent, Flutter reconstruit les widgets abonnés (comme
///    `setState`, mais partagé entre toute l'application).
///
/// Gestion asynchrone (réf. cours The_Future.pdf) :
///  - [refreshParkings] renvoie un `Future<void>` : l'appelant peut
///    `await`er sans jamais bloquer le thread UI.
///  - Depuis l'étape 3, le faux `Future.delayed` a été REMPLACÉ par
///    un vrai appel réseau via [ApiService.fetchParkings]. La
///    signature du Future n'a pas changé : c'était l'engagement pris
///    à l'étape 1 (« remplacer le mock par du réseau ne touchera
///    aucun autre fichier ») — seule la ligne d'appel a bougé.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/service_api.dart';
import '../core/mock_parkings.dart';
import '../models/parking_model.dart';

class ParkingProvider extends ChangeNotifier {
  // -------------------------------------------------------------------
  // État interne
  // -------------------------------------------------------------------

  /// Liste privée : personne ne peut la modifier de l'extérieur
  /// (encapsulation, cf. cours POO). Le `_parkings` est `final` :
  /// on ne réassigne jamais la liste, on la MODIFIE sur place
  /// (clear + addAll) pour garder une identité stable.
  final List<ParkingModel> _parkings = generateMockParkings();

  /// Indicateur de chargement : la page d'accueil peut afficher une
  /// barre de progression pendant ce délai.
  bool _isLoading = false;

  /// Message d'erreur du dernier rafraîchissement (null = tout va bien).
  String? _erreur;

  /// Générateur pseudo-aléatoire RENDU INJECTABLE : en test unitaire
  /// on passe `Random(42)` pour des résultats reproductibles, en
  /// production on laisse le constructeur par défaut.
  final Random _random;

  /// Service réseau injecté (dépendance, pas d'`new` enfoui) :
  ///  - en production : [ApiService] par défaut (vrai appel HTTP +
  ///    repli mock si l'API d'Angers est en 404) ;
  ///  - en test : un ApiService avec un `MockClient` qui fabrique des
  ///    réponses 200/404 SANS réseau => tests rapides et reproductibles.
  final ApiService _api;

  /// Constructeur. [random] et [apiService] ne sont utilisés QUE par
  /// les tests (injection de dépendances, cf. cours POO).
  ParkingProvider({Random? random, ApiService? apiService})
      : _random = random ?? Random(),
        _api = apiService ?? ApiService();

  // -------------------------------------------------------------------
  // Getters publics (lecture seule pour les widgets)
  // -------------------------------------------------------------------

  /// Accès en lecture à la liste complète des parkings.
  List<ParkingModel> get parkings => List.unmodifiable(_parkings);

  /// Vrai pendant le (faux) appel réseau.
  bool get isLoading => _isLoading;

  /// Message d'erreur courante, ou null si aucune erreur.
  String? get erreur => _erreur;

  /// Vrai si les données affichées viennent du REPLI simulé (API d'Angers
  /// injoignable). L'UI s'en sert pour avertir l'utilisateur avec
  /// honnêteté : « les chiffres affichés sont des estimations » plutôt
  /// que de faire semblant que tout va bien.
  bool get utiliseDonneesSimulees => _api.dernierAppelEtaitRepli;

  /// Nombre de parkings ayant au moins une place libre.
  int get nbParkingsDisponibles =>
      _parkings.where((p) => !p.estComplet).length;

  /// Retourne un parking par son identifiant (null si inconnu).
  /// Utilisé par la page de détail via `ModalRoute` arguments.
  ParkingModel? findById(String id) {
    for (final ParkingModel parking in _parkings) {
      if (parking.id == id) return parking;
    }
    return null;
  }

  // -------------------------------------------------------------------
  // Méthodes asynchrones
  // -------------------------------------------------------------------

  /// Rafraîchit la liste des parkings (appel réseau RÉEL).
  ///
  /// Déroulé (à raconter à l'oral) :
  ///  1. On passe en mode chargement et on notifie l'UI ;
  ///  2. On `await` le Future de [ApiService.fetchParkings] : le
  ///     thread UI n'est jamais bloqué (cours The_Future.pdf) ;
  ///  3. L'API officielle répond-elle ? On prend ses données telles
  ///     quelles. Est-elle en panne (404/timeout/câble coupé) ?
  ///     ApiService a DÉJÀ renvoyé les mocks : cette méthode est
  ///     donc « blindée » contre les erreurs réseau. Le try/catch
  ///     est conservé par DÉFENSE en PROFONDEUR : si un jour la
  ///     promesse du service change, l'app ne plantera malgré tout
  ///     jamais (le `finally` éteint toujours le spinner) ;
  ///  4. En mode dégradé uniquement, on simule une légère variation
  ///     des disponibilités pour animer la démo (graine injectable
  ///     => reproductible en test).
  Future<void> refreshParkings() async {
    _isLoading = true;
    _erreur = null;
    notifyListeners();

    try {
      // Appel réseau asynchrone (remplace le faux Future.delayed de
      // l'étape 1 — la signature `Future<List<ParkingModel>>` avait
      // été pensée pour que CE CHANGELEMENT SOIT LA SEULE LIGNE
      // MODIFIÉE, preuve de la bonne séparation des couches).
      final List<ParkingModel> recus = await _api.fetchParkings();

      final List<ParkingModel> rafraichis = _api.dernierAppelEtaitRepli
          // Mode dégradé : les mocks portent des valeurs fixes ; on
          // les fait légèrement bouger pour illustrer le temps réel.
          ? recus.map(_simulerNouvelleDispo).toList(growable: false)
          // Données officielles : on ne réécrit JAMAIS une info
          // produite par la ville d'Angers.
          : recus;

      // On modifie la liste sur place (voir commentaire du champ) :
      // les widgets abonnés conservent la même référence, seules
      // les données changent.
      _parkings
        ..clear()
        ..addAll(rafraichis);
    } catch (e) {
      // Ce catch ne devrait JAMAIS se déclencher (le service garantit
      // le repli). On le garde comme ceinture + bretelles : il
      // transforme l'imprévu en message d'affichage, jamais en crash.
      _erreur = 'Impossible de rafraîchir les parkings : $e';
      debugPrint(_erreur);
    } finally {
      // `finally` garantit que la spinner s'arrête MÊME en cas
      // d'exception (sinon l'écran resterait bloqué "en chargement").
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Simule une légère variation des places disponibles pour un parking.
  ///
  /// Les bornes sont calculées avec la capacité totale pour rester
  /// cohérent (jamais plus de `totalPlaces`, jamais négatif).
  ParkingModel _simulerNouvelleDispo(ParkingModel p) {
    final int delta = _random.nextInt(11) - 5; // entre -5 et +5 places
    final int nouvelleDispo =
        (p.placesDisponibles + delta).clamp(0, p.totalPlaces);

    // Le modèle étant immutable, on recrée une copie modifiée
    // (pattern "copy" classique en Dart, voir cours POO).
    return ParkingModel(
      id: p.id,
      nom: p.nom,
      latitude: p.latitude,
      longitude: p.longitude,
      placesDisponibles: nouvelleDispo,
      totalPlaces: p.totalPlaces,
      estCouvert: p.estCouvert,
      estHandicape: p.estHandicape,
      accepteVelo: p.accepteVelo,
      tarifParHeure: p.tarifParHeure,
      quartier: p.quartier,
    );
  }
}
