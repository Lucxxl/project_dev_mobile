/// Tests unitaires de [ParkingProvider].
///
/// Points clés du cours illustrés ici :
///  - On teste un Future SANS vrai réseau : on injecte un
///    `ApiService` dont le `MockClient` fabrique des réponses 404
///    (le cas actuel d'Angers) ou 200. Aucun test ne dépend
///    d'internet : rapides, déterministes, reproductibles.
///  - `notifyListeners` est vérifié via un compteur d'appels abonnés :
///    c'est LE contrat d'un ChangeNotifier envers l'UI.
///  - L'injection de `Random(42)` rend les résultats aléatoires
///    reproductibles (pas de test "flaky" qui passe ou échoue
///    selon le hasard !).
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:projet_final_devmobile/core/mock_parkings.dart';
import 'package:projet_final_devmobile/core/service_api.dart';
import 'package:projet_final_devmobile/providers/parking_provider.dart';

/// Provider de test branché sur une API qui répond 404 (le cas réel
/// d'Angers) : tout rafraîchissement retombe donc sur les mocks.
ParkingProvider providerAvecApi404() {
  return ParkingProvider(
    random: Random(42),
    apiService: ApiService(
      client: MockClient((_) async => http.Response('Not Found', 404)),
    ),
  );
}

void main() {
  group('ParkingProvider - état initial', () {
    test('démarre avec les 18 parkings du mock, sans erreur', () {
      final ParkingProvider provider = providerAvecApi404();

      expect(provider.parkings, hasLength(18));
      expect(provider.isLoading, isFalse);
      expect(provider.erreur, isNull);
    });

    test('la liste exposée est en lecture seule', () {
      // Un widget mal intentionné ne doit pas pouvoir vider l'état.
      final ParkingProvider provider = providerAvecApi404();

      expect(
        () => provider.parkings.clear(),
        throwsUnsupportedError,
      );
    });

    test('findById retrouve un parking connu et renvoie null sinon', () {
      final ParkingProvider provider = providerAvecApi404();

      expect(provider.findById('ANG-001')?.nom, 'Parc des Expositions');
      expect(provider.findById('INCONNU'), isNull);
    });
  });

  group('ParkingProvider.refreshParkings', () {
    test('notifie les abonnés avant et après le chargement', () async {
      final ParkingProvider provider = providerAvecApi404();

      int notifications = 0;
      provider.addListener(() => notifications++);

      await provider.refreshParkings();

      // 1 notification au début (isLoading = true)
      // + 1 à la fin (données + isLoading = false).
      expect(notifications, 2);
    });

    test('se termine toujours sans erreur ni chargement bloquant', () async {
      // API en panne (404) : grâce au fallback du service, AUCUNE
      // exception ne remonte jusqu'au provider.
      final ParkingProvider provider = providerAvecApi404();

      await provider.refreshParkings();

      expect(provider.erreur, isNull);
      // `finally` dans le provider garantit ce retour au calme.
      expect(provider.isLoading, isFalse);
    });

    test('la liste reste complète après rafraîchissement', () async {
      final ParkingProvider provider = providerAvecApi404();

      await provider.refreshParkings();

      expect(provider.parkings, hasLength(18));
      // Cohérence métier conservée par le clamp() du provider :
      for (final p in provider.parkings) {
        expect(p.placesDisponibles, inInclusiveRange(0, p.totalPlaces));
      }
    });

    test('avec une même graine aléatoire, le résultat est reproductible',
        () async {
      final ParkingProvider a = providerAvecApi404();
      final ParkingProvider b = providerAvecApi404();

      await a.refreshParkings();
      await b.refreshParkings();

      expect(a.parkings, b.parkings);
    });

    test('API en échec : le repli charge les 18 mocks, sans erreur UI',
        () async {
      // C'est LE scénario de résilience du sujet : API morte =>
      // l'utilisateur voit malgré tout la liste complète.
      final ParkingProvider provider = providerAvecApi404();

      await provider.refreshParkings();

      expect(provider.erreur, isNull);
      expect(provider.parkings, hasLength(18));
      // En mode dégradé, les IDs sont ceux des mocks (mêmes IDs que
      // la future API, contrat validé dans api_service_test.dart).
      expect(provider.parkings.map((p) => p.id),
          generateMockParkings().map((p) => p.id));
    });

    test('API vivante (200) : les données officielles sont utilisées '
        'telles quelles, sans simulation', () async {
      // Preuve que le provider ne RÉÉCRIT pas une réponse officielle :
      // le JSON reçu contient un parking inédit ; s'il apparaît avec
      // sa valeur exacte, aucune simulation ne s'y est glissée.
      const Map<String, dynamic> parkingOfficiel = <String, dynamic>{
        'id': 'ANG-999',
        'nom': 'Parking Officiel Test',
        'latitude': 47.47,
        'longitude': -0.55,
        'placesDisponibles': 77,
        'totalPlaces': 100,
        'estCouvert': true,
        'estHandicap': false,
        'accepteVelo': true,
        'tarifParHeure': 2.0,
        'quartier': 'Centre',
      };

      final ParkingProvider provider = ParkingProvider(
        random: Random(42),
        apiService: ApiService(
          client: MockClient((_) async =>
              http.Response(json.encode(<Map<String, dynamic>>[
                parkingOfficiel,
              ]), 200)),
        ),
      );

      await provider.refreshParkings();

      expect(provider.parkings, hasLength(1));
      expect(provider.findById('ANG-999')?.placesDisponibles, 77,
          reason: 'Une donnée officielle ne doit JAMAIS être simulée.');
    });
  });
}
