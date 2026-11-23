/// Tests unitaires de [ParkingProvider] — version ÉTAPE 5 (cache-first).
///
/// CE QUE CES TESTS PROUVENT (le cœur de l'oral) :
///  1. CACHE-FIRST : au démarrage, l'écran reçoit le cache SQLite AVANT
///     même que l'API ait répondu. On le Prouve avec une `Completer` :
///     la réponse réseau reste volontairement « en suspens », et on
///     vérifie que les parkings sont déjà là. C'est LA preuve que
///     l'appli s'affiche instantanément, même en 4G lente.
///  2. MODE HORS CONNEXION : API morte + cache présent -> anciennes
///     données affichées, datées, avec bandeau ; AUCUN plantage.
///  3. HONNETETÉ : API morte + cache vide -> message explicite, jamais
///     de données inventées (les mocks de l'étape 3 sont morts).
///  4. LE CACHE JAMAIS EN TRAVERS : une écriture disque qui échoue
///     (disque plein) ne doit JAMAIS empêcher l'affichage des données.
///
/// Technique : le [CacheDeTest] (test double du contrat CacheLocal)
/// remplace SQLite par une variable en mémoire avec des COMPTEURS :
/// un bon test d'interaction vérifie aussi « qui a appelé quoi, et
/// combien de fois » (par ex. le provider ne doit pas relire le cache
/// trois fois au démarrage).
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:projet_final_devmobile/core/service_api.dart';
import 'package:projet_final_devmobile/providers/parking_provider.dart';

import 'fixtures/flux_nantes.dart';

void main() {
  group('Chargement au démarrage : stratégie cache-first', () {
    test('le cache s\'affiche AVANT la réponse réseau (prouvé par Completer)',
        () async {
      // La réponse API est volontairement « suspendue » : seul le cache
      // peut expliquer que l'écran ne soit pas vide à ce stade.
      final Completer<http.Response> reponseSuspendue =
          Completer<http.Response>();
      final CacheDeTest cache = CacheDeTest(
        contenu: modelesDuFlux(),
        dateSauvegarde: DateTime(2026, 11, 20, 17, 40),
      );
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(client: MockClient((_) => reponseSuspendue.future)),
        cache: cache,
      );

      final Future<void> demarrage = provider.chargerAuDemarrage();
      // Un tour de boucle d'événements : le temps que le cache (mémoire)
      // réponde, alors que l'API est toujours « en vol ».
      await Future<void>.delayed(Duration.zero);

      expect(provider.parkings, hasLength(3),
          reason: 'Le cache doit être affiché sans attendre le réseau.');
      expect(provider.afficheDepuisLeCache, isTrue);
      expect(provider.isLoading, isTrue,
          reason: 'Le rafraîchissement réseau est encore en cours.');

      // L'API répond enfin (une seule donnée) : l'écran doit s'écraser.
      reponseSuspendue.complete(http.Response(reponseOds(const <Map<String, dynamic>>[enregistrementFeydeau]), 200));
      await demarrage;

      expect(provider.parkings, hasLength(1));
      expect(provider.parkings.first.nom, 'FEYDEAU');
      expect(provider.afficheDepuisLeCache, isFalse);
      expect(provider.isLoading, isFalse);
      expect(cache.sauvegardes, 1,
          reason: 'Une réponse réussie doit être mise en cache pour la prochaine panne.');
      expect(provider.donneesSauvegardeesLe, isNotNull);
    });

    test('mode avion + cache non vide : données datées, aucun crash', () async {
      // clientPanneReseau = la ClientException exacte du téléphone sans
      // réseau. Le cache, lui, répond normalement.
      final CacheDeTest cache = CacheDeTest(
        contenu: modelesDuFlux(),
        dateSauvegarde: DateTime(2026, 11, 20, 17, 40),
      );
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(client: clientPanneReseau()),
        cache: cache,
      );

      await provider.chargerAuDemarrage();

      expect(provider.parkings, hasLength(3),
          reason: 'Le mode avion ne doit JAMAIS vider l\'écran.');
      expect(provider.afficheDepuisLeCache, isTrue);
      expect(provider.erreur, contains('API injoignable'));
      expect(provider.isLoading, isFalse);
      expect(cache.lectures, 1,
          reason: 'L\'écran ayant déjà des données, une seule lecture suffit.');
    });

    test('mode avion + cache vide : message honnête, zéro donnée inventée',
        () async {
      // Premier lancement hors connexion : rien à afficher. La seule
      // réponse HONNÊTE est un message explicite — jamais des chiffres
      // fabriqués (les anciens mocks).
      final CacheDeTest cache = CacheDeTest();
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(client: clientPanneReseau()),
        cache: cache,
      );

      await provider.chargerAuDemarrage();

      expect(provider.parkings, isEmpty);
      expect(provider.erreur, contains('aucun cache'));
      expect(cache.lectures, 2,
          reason: 'Écran vide après échec réseau : le provider tente '
                  'une seconde lecture du cache avant de renoncer.');
      expect(provider.isLoading, isFalse);
    });

    test('cache illisible (base corrompue) ne bloque pas le démarrage', () async {
      // Une panne du cache n'est PAS une panne de l'app : si l'API
      // répond, tout doit fonctionner comme si de rien n'était.
      final CacheDeTest cache = CacheDeTest(
        erreurEnLecture: StateError('fichier de base corrompu (test)'),
      );
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(
          client: clientRepondant(200, corps: reponseOds(enregistrementsOds)),
        ),
        cache: cache,
      );

      await provider.chargerAuDemarrage();

      expect(provider.parkings, hasLength(3));
      expect(provider.erreur, isNull);
    });

    test('double appel de démarrage : une seule requête API (garde anti-réshième)',
        () async {
      // HomePage peut se reconstruire (rotation d'écran) : le provider
      // ne doit pas doubler le trafic réseau.
      int appelsApi = 0;
      final MockClient clientCompteur = MockClient((_) async {
        appelsApi++;
        return http.Response(reponseOds(enregistrementsOds), 200);
      });
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(client: clientCompteur),
        cache: CacheDeTest(),
      );

      await Future.wait<void>(<Future<void>>[
        provider.chargerAuDemarrage(),
        provider.chargerAuDemarrage(),
      ]);

      expect(appelsApi, 1);
      expect(provider.parkings, hasLength(3));
    });

    test('API en échec puis succès : l\'écran repasse en données fraîche',
        () async {
      // Le scénario réel : lancement en mode avion (cache affiché), puis
      // retour de réseau et simple « pull to refresh ».
      final CacheDeTest cache = CacheDeTest(
        contenu: modelesDuFlux(),
        dateSauvegarde: DateTime(2026, 11, 20, 17, 40),
      );
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(client: clientPanneReseau()),
        cache: cache,
      );
      await provider.chargerAuDemarrage();
      expect(provider.afficheDepuisLeCache, isTrue);

      // « Réseau revenu » : nouvelle API, cette fois en succès.
      final ParkingProvider providerReconnexion = ParkingProvider(
        apiService: ApiService(
          client: clientRepondant(200, corps: reponseOds(enregistrementsOds)),
        ),
        cache: cache,
      );
      await providerReconnexion.refreshParkings();

      expect(providerReconnexion.afficheDepuisLeCache, isFalse);
      expect(providerReconnexion.erreur, isNull);
      expect(providerReconnexion.parkings, hasLength(3));
    });
  });

  group('Robustesse : l\'UI et le disque ne doivent jamais bloquer le cœur',
      () {
    test('sauvegarde qui échoue (disque plein) n\'empêche pas l\'affichage',
        () async {
      // Le cache est un CONFORT, pas une condition de survie : une
      // erreur d'écriture se contente d'un log, les données s'affichent.
      final CacheDeTest cache = CacheDeTest(
        erreurEnEcriture: StateError('disque plein (test)'),
      );
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(
          client: clientRepondant(200, corps: reponseOds(enregistrementsOds)),
        ),
        cache: cache,
      );

      await provider.refreshParkings();

      expect(provider.parkings, hasLength(3));
      expect(provider.erreur, isNull,
          reason: 'Une panne de disque n\'est pas une panne pour l\'utilisateur.');
    });

    test('dispose pendant une requête en vol : aucun crash (setState tardif)',
        () async {
      // Le pire crash Flutter du développeur mobile : notifyListeners
      // APRÈS dispose(). Ici la réponse arrive après la fermeture de
      // l'écran ; le provider doit l'ignorer silencieusement.
      final Completer<http.Response> reponseTardive =
          Completer<http.Response>();
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(client: MockClient((_) => reponseTardive.future)),
        cache: CacheDeTest(),
      );

      final Future<void> chargementEnCours = provider.refreshParkings();
      provider.dispose(); // l'écran se ferme avant la réponse
      reponseTardive.complete(http.Response(reponseOds(enregistrementsOds), 200));

      expect(chargementEnCours, completes);
    });

    test('le provider notifie l\'UI exactement quand l\'état change', () async {
      // Contrat ChangeNotifier : sans notification, l'écran reste figé.
      // Avec une notification de trop, gaspillage de rebuilds (perf).
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(
          client: clientRepondant(200, corps: reponseOds(enregistrementsOds)),
        ),
        cache: CacheDeTest(),
      );
      int notifications = 0;
      provider.addListener(() => notifications++);

      await provider.chargerAuDemarrage();

      // Deux notifications, jamais plus :
      //  1. début du rafraîchissement (isLoading = true -> spinner) ;
      //  2. état final (données affichées, spinner éteint).
      // Cache vide : la lecture locale ne NOTIFIE pas (rien à afficher,
      // prévenir l'UI pour rien serait un rebuild gaspillé). Une
      // notification de TROP signalerait un setState dans le vide.
      expect(notifications, 2);
    });
  });

  group('Index local', () {
    test('findById retrouve l\'id officiel (String) et null si inconnu',
        () async {
      final ParkingProvider provider = ParkingProvider(
        apiService: ApiService(
          client: clientRepondant(200, corps: reponseOds(enregistrementsOds)),
        ),
        cache: CacheDeTest(),
      );
      await provider.refreshParkings();

      expect(provider.findById('1')?.nom, 'FEYDEAU');
      expect(provider.findById('999'), isNull);
    });
  });
}
