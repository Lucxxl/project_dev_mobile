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
/// ---------------------------------------------------------------------
/// LE FALLBACK EST ICI, PAS DANS LE SERVICE (décision d'architecture)
///
/// À l'étape 3, le service réseau masquait la panne en inventant des
/// données. À l'étape 5, le service [ApiService] est devenu honnête :
/// il RENVOIE les vraies données ou LÈVE l'exception. Et pour cause :
/// « que faire d'une panne ? » est une question PRODUIT, pas technique.
/// La réponse produit est : afficher le dernier CACHE SQLite en
/// l'assumant à l'écran (date visible). Lui seul le sait, lui seul en
/// assume donc la décision — le service réseau, lui, n'a plus qu'un IR
/// (interface de recherche... de données).
///
///   ┌─ API OK ──> écran + cache réécrit + bandeau discret
///   │
///   └─ API KO ──> on GARDE le cache déjà affiché (ou on le charge s'il
///                 était encore sous le coude) + message d'erreur honnête
///
/// Gestion asynchrone (réf. cours The_Future.pdf) :
///  - [refreshParkings] renvoie un `Future<void>` : l'appelant peut
///    `await`er sans jamais bloquer le thread UI ;
///  - chaque `await` est suivi d'une garde [_estDetruit] : si l'écran a
///    été fermé pendant l'attente réseau, on ne touche plus à rien
///    (sinon : crash « notifyListeners after dispose » aléatoire, le
///    genre de bug qui ne se reproduit jamais en démo... mais toujours
///    au mauvais moment). Le handoff suggérait `!mounted` : invalide
///    ici, un ChangeNotifier n'a PAS de `mounted` (c'est un State qui
///    en a un) — d'où la garde équivalente posée à la main.
library;

import 'package:flutter/foundation.dart';

import '../core/service_api.dart';
import '../models/parking_model.dart';
import '../services/local_db.dart';

class ParkingProvider extends ChangeNotifier {
  // -------------------------------------------------------------------
  // Dépendances injectées (jamais de `new` enfoui : cf. cours POO)
  // -------------------------------------------------------------------

  /// Service réseau : vrai en prod, `MockClient` en test.
  final ApiService _api;

  /// Cache local : vrai SQLite en prod, faux vide en test.
  /// Il peut léguer une erreur : TOUS ses appels sont donc sous try/catch.
  final CacheLocal _cache;

  // -------------------------------------------------------------------
  // État interne
  // -------------------------------------------------------------------

  /// Liste privée : personne ne peut la modifier de l'extérieur
  /// (encapsulation, cf. cours POO). On la MODIFIE sur place
  /// (clear + addAll) pour garder une identité stable.
  final List<ParkingModel> _parkings = <ParkingModel>[];

  /// Indicateur de chargement : la page d'accueil affiche une barre
  /// de progression pendant ce délai.
  bool _isLoading = false;

  /// Message d'erreur du dernier rafraîchissement (null = tout va bien).
  String? _erreur;

  /// Vrai quand l'écran affiche des données issues du CACHE (API en
  /// panne ou pas encore répondue) plutôt qu'un résultat frais du serveur.
  bool _sourceEstCache = false;

  /// Horodatage affiché aux côtés du badge cache : date de sauvegarde
  /// si connu, sinon date de la remise en mémoire du cache.
  DateTime? _donneesSauvegardeesLe;

  /// Le provider a-t-il déjà servi un premier chargement ? (évite le
  /// double-démarrage si l'arbre widget est reconstruit, p. ex. hot
  /// reload pendant le debug).
  bool _demarre = false;

  /// Ce provider est-il mort (widget parent détruit) ? Toutes les
  /// suites de `await` vérifient ce drapeau AVANT de notifier, voir
  /// commentaire d'en-tête.
  bool _estDetruit = false;

  /// Constructeur. [apiService] et [cache] ne sont utilisés QUE par
  /// les tests (injection de dépendances) ; la production passe par
  /// les valeurs par défaut.
  ParkingProvider({ApiService? apiService, CacheLocal? cache})
      : _api = apiService ?? ApiService(),
        _cache = cache ?? LocalDbService();

  // -------------------------------------------------------------------
  // Getters publics (lecture seule pour les widgets)
  // -------------------------------------------------------------------

  /// Accès en lecture à la liste complète des parkings.
  List<ParkingModel> get parkings => List.unmodifiable(_parkings);

  /// Vrai pendant l'appel réseau.
  bool get isLoading => _isLoading;

  /// Message d'erreur courante, ou null si aucune erreur.
  String? get erreur => _erreur;

  /// Vrai quand l'écran montre le CACHE (et non une réponse fraîche de
  /// l'API). L'UI s'en sert pour le bandeau « hors connexion » : le
  /// remplacement assumé des anciens « données simulées ».
  bool get afficheDepuisLeCache => _sourceEstCache;

  /// Datation des données affichées (dernière sauvegarde connue),
  /// ou null si aucune (première installation sans réseau).
  DateTime? get donneesSauvegardeesLe => _donneesSauvegardeesLe;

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

  /// Séquence de démarrage (appelée une seule fois par [initState]) :
  ///
  ///  1. CACHE D'ABORD : relire SQLite et l'afficher immédiatement.
  ///     Coût : quelques millisecondes disque. Résultat : l'utilisateur
  ///     voit sa carte pleine dès la première frame utile, QUOI QU'IL
  ///     ARRIVE ENSUITE (mode avion, serveur mort, timeout...). C'est
  ///     la promesse « écran jamais vide » ;
  ///  2. RÉSEAU ENSUITE : [refreshParkings] écrase silencieusement si
  ///     l'API répond, ou confirme le bandeau cache si elle ne répond
  ///     pas. Le rechargement reste visible (spinner discret) :
  ///     préférence pour la transparence plutôt que la magie.
  ///
  /// POURQUOI ne pas simplement faire `await refreshParkings()` ? Parce
  /// qu'un appel réseau peut durer 8 secondes (timeout) : démarrer par
  /// le cache, c'est faire de ces 8 secondes un AFFICHAGE utile plutôt
  /// qu'un écran blanc.
  Future<void> chargerAuDemarrage() async {
    if (_demarre) return;
    _demarre = true;

    try {
      final List<ParkingModel> sauvegarde = await _cache.getCache();
      if (_estDetruit) return;
      if (sauvegarde.isNotEmpty) {
        _parkings
          ..clear()
          ..addAll(sauvegarde);
        _sourceEstCache = true;
        // La date de la sauvegarde vient de la base elle-même (colonne
        // technique) : on ne fait pas confiance à l'horloge du moment,
        // qui ne dit pas QUAND les données ont été levées.
        _donneesSauvegardeesLe = await _cache.dernierEnregistrement();
        notifyListeners();
      }
    } catch (e) {
      // Un cache illisible (base corrompue, disque plein) ne doit JAMAIS
      // empêcher le démarrage : on journalise et on laisse la suite
      // (l'API) tenter de sauver l'affichage.
      debugPrint('Provider : cache local illisible ($e), reprise réseau seule.');
    }

    await refreshParkings();
  }

  /// Rafraîchit la liste des parkings (appel réseau RÉEL + cache).
  ///
  /// Déroulé (à raconter à l'oral) :
  ///  1. On passe en mode chargement et on notifie l'UI ;
  ///  2. On `await` le Future de [ApiService.fetchParkings] ;
  ///  3. Succès : les données de la Métropole écrasent l'écran ET sont
  ///     réécrivant le cache pour la prochaine panne (but du jeu :
  ///     la panne de DEMAIN se prépare PENDANT que tout va bien) ;
  ///  4. Échec : on NE TOUCHE PAS à l'écran (le cache affiché reste,
  ///     jamais effacé par une panne) et on publie le message d'erreur.
  ///     Le cache est restauré si l'écran était encore vide.
  Future<void> refreshParkings() async {
    _isLoading = true;
    _erreur = null;
    _notifier();

    try {
      final List<ParkingModel> recus = await _api.fetchParkings();
      if (_estDetruit) return;

      _parkings
        ..clear()
        ..addAll(recus);
      _sourceEstCache = false;

      // Le cache est une COPIE de confort : son écriture ne doit jamais
      // faire échouer un rafraîchissement réseau réussi. D'où le try/catch
      // local (le handoff prof l'ignore, ici il est écrit noir sur blanc).
      try {
        await _cache.saveParkings(recus);
        if (!_estDetruit) _donneesSauvegardeesLe = DateTime.now();
      } catch (e) {
        debugPrint('Provider : sauvegarde du cache impossible ($e), '
            'données quand même affichées.');
      }
    } catch (e) {
      // API en panne : PAS DE DONNÉES INVENTÉES. On garde ce que l'on a
      // (cache de l'étape « démarrage » ou rafraîchissement précédent).
      debugPrint('Provider : API injoignable, repli sur le cache ($e).');
      if (_parkings.isEmpty) {
        // Cas de la première installation hors connexion : ni réseau,
        // ni cache. L'honnêteté veut qu'on le DISE plutôt qu'on
        // simule : message explicite, carte vide assumée.
        await _retenterLeCache();
      }
      if (!_estDetruit) {
        _erreur = _parkings.isEmpty
            ? 'API injoignable et aucun cache : '
                'vérifiez la connexion puis rafraîchissez.'
            : 'API injoignable — données en cache affichées.';
      }
    } finally {
      // `finally` garantit que le spinner s'arrête MÊME en cas
      // d'exception (sinon l'écran resterait bloqué « en chargement »).
      if (!_estDetruit) {
        _isLoading = false;
        _notifier();
      }
    }
  }

  /// Seconde tentative de lecture du cache, après un échec réseau sur
  /// écran vide (le cache peut avoir été écrit par une session passée
  /// alors que la première lecture, elle, avait échoué).
  Future<void> _retenterLeCache() async {
    try {
      final List<ParkingModel> sauvegarde = await _cache.getCache();
      if (_estDetruit || sauvegarde.isEmpty || _parkings.isNotEmpty) return;
      _parkings
        ..clear()
        ..addAll(sauvegarde);
      _sourceEstCache = true;
      _donneesSauvegardeesLe = await _cache.dernierEnregistrement();
    } catch (e) {
      debugPrint('Provider : deuxième lecture du cache impossible ($e).');
    }
  }

  /// Notifie l'UI UNIQUEMENT si le provider est vivant : `dispose()`
  /// a lieu quand l'écran meurt ; un Future qui notifie après ce moment
  /// déclenche une assertion (ou un crash en profile/release).
  void _notifier() {
    if (!_estDetruit) notifyListeners();
  }

  @override
  void dispose() {
    // Drapeau posé AVANT super.dispose() : les callbacks déjà programmés
    // (fin d'await réseau en cours) le verront et resteront sages.
    _estDetruit = true;
    super.dispose();
  }
}
