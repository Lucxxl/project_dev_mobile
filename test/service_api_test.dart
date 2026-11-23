/// Tests unitaires de [ApiService] — version ÉTAPE 5 (vraie API).
///
/// CE QUI A CHANGÉ DEPUIS L'ÉTAPE 3 (à expliquer à l'oral) :
///  Avant, le service « excusait » la panne en inventant des données :
///  les tests vérifiaient donc des MOCKS. Maintenant que l'app consomme
///  le VRAI flux Open Data Nantes, le contrat du service est :
///    - 200 + JSON valide   -> la liste parsée, rien d'inventé ;
///    - flux inexploitable   -> FormatException (panne BRUYANTE) ;
///    - 4xx / 5xx            -> Exception parlante ;
///    - panne réseau         -> Exception parlante ;
///    - serveur trop lent    -> TimeoutException.
///  Et c'est le PROVIDER (pas le service) qui décide du plan B (cache).
///
/// COMMENT TESTER DU RÉSEAU SANS INTERNET ? (rappel, point clé de l'oral)
///  `MockClient` de package:http/testing : on fabrique à la demande les
///  réponses 200, 404, 500, un serveur muet (timeout) ou un câble
///  débranché. Rapide, déterministe, et on force des pannes qu'on ne
///  provoquerait jamais sur un vrai serveur.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:projet_final_devmobile/core/constantes.dart';
import 'package:projet_final_devmobile/core/service_api.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';

import 'fixtures/flux_nantes.dart';

void main() {
  // Le JSON d'aujourd'hui (ODS v2.1) est une Map enveloppe, PAS une
  // liste brute : on vérifie que le parsing lit bien `results`.
  group('ApiService - contrat avec le vrai flux ODS Explore v2.1', () {
    test('200 ODS => liste parsée (et rien d\'inventé à côté)', () async {
      final ApiService service =
          ApiService(client: clientRepondant(200, corps: reponseOds(enregistrementsOds)));

      final List<ParkingModel> parkings = await service.fetchParkings();

      // 3 enregistrements envoyés => 3 modèles, ni plus ni moins.
      expect(parkings, hasLength(3));
      expect(parkings.every((ParkingModel p) => p.id.isNotEmpty), isTrue);
    });

    test('le mapping grp_* -> modèle est exact (capture réelle)', () async {
      final ApiService service =
          ApiService(client: clientRepondant(200, corps: reponseOds(enregistrementsOds)));

      final List<ParkingModel> parkings = await service.fetchParkings();
      final ParkingModel feydeau = parkings.first;

      expect(feydeau.id, '1');
      expect(feydeau.nom, 'FEYDEAU');
      expect(feydeau.quartier, 'Parvis Neptune');
      expect(feydeau.latitude, closeTo(47.21407, 0.001));
      expect(feydeau.longitude, closeTo(-1.55255, 0.001));
      expect(feydeau.placesDisponibles, 166);
      expect(feydeau.totalPlaces, 490);
      expect(feydeau.codeStatut, 5);
      expect(feydeau.seuilComplet, 10);
      // L'API ne fournit PAS le tarif : le modèle ne doit rien inventer.
      expect(feydeau.tarifFourni, isFalse);
      // Horodatage : même instant, y compris si le serveur l'envoie en UTC.
      expect(feydeau.horodatageDonnee?.toUtc(), horodatageCaptures.toUtc());
    });

    test('statut 0 (comptage HS) traverse le parsing sans être défiguré',
        () async {
      final ApiService service =
          ApiService(client: clientRepondant(200, corps: reponseOds(enregistrementsOds)));

      final List<ParkingModel> parkings = await service.fetchParkings();
      final ParkingModel nef =
          parkings.firstWhere((ParkingModel p) => p.id == '47');

      expect(nef.codeStatut, ParkingModel.statutComptageHorsService);
      expect(nef.estComptageHorsService, isTrue);
    });

    test('enregistrements invalides (sans id ou GPS) sautés, jamais crash',
        () async {
      // Un serveur réel envoie parfois des fiches incomplètes : l'app
      // les IGNORE silencieusement et garde les autres.
      final ApiService service = ApiService(
        client: clientRepondant(
          200,
          corps: reponseOds(<Map<String, dynamic>>[
            enregistrementFeydeau,
            enregistrementSansLocation,
            enregistrementSansIdentifiant,
          ]),
        ),
      );

      final List<ParkingModel> parkings = await service.fetchParkings();

      expect(parkings, hasLength(1));
      expect(parkings.first.nom, 'FEYDEAU');
    });

    test('demande correctement URL officielle et en-tête Accept', () async {
      // MockClient donne accès à la Requête envoyée : on peut donc
      // vérifier l'URL et les en-têtes, pas seulement la réponse.
      late http.Request recue;
      final ApiService service = ApiService(
        client: MockClient((http.Request requete) async {
          recue = requete;
          return http.Response(reponseOds(enregistrementsOds), 200);
        }),
      );

      await service.fetchParkings();

      expect(recue.url.toString(), nantesApiUrl);
      // Sans cet en-tête, l'API renverrait du XML au lieu du JSON attendu.
      expect(recue.headers['Accept'], 'application/json');
    });
  });

  group('ApiService - flux inexploitable : panne bruyante', () {
    // « results » vide = contrat violé : on préfère lever plutôt que
    // d'afficher une carte vide qui aurait l'air d'un vrai résultat.
    test('results vide => FormatException', () async {
      final ApiService service =
          ApiService(client: clientRepondant(200, corps: reponseOds(const <Map<String, dynamic>>[])));

      expect(service.fetchParkings(), throwsA(isA<FormatException>()));
    });

    test('corps illisible (pas de JSON) => FormatException', () async {
      final ApiService service =
          ApiService(client: clientRepondant(200, corps: '<html>Erreur</html>'));

      expect(service.fetchParkings(), throwsA(isA<FormatException>()));
    });

    test('enveloppe sans la clé results => FormatException', () async {
      final ApiService service = ApiService(
          client: clientRepondant(200, corps: jsonEncode(<String, dynamic>{
        'total_count': 0,
      })));

      expect(service.fetchParkings(), throwsA(isA<FormatException>()));
    });
  });

  group('ApiService - pannes serveur et réseau : exceptions typées', () {
    // Le provider fera le tri entre ces types pour choisir son plan B.
    test('404 => Exception (l\'app n\'affiche jamais une erreur 404)', () async {
      final ApiService service = ApiService(client: clientRepondant(404));

      expect(service.fetchParkings(), throwsA(isA<Exception>()));
    });

    test('500 => Exception', () async {
      final ApiService service = ApiService(client: clientRepondant(500));

      expect(service.fetchParkings(), throwsA(isA<Exception>()));
    });

    test('câble débranché (mode avion) => Exception parlante', () async {
      // Sous flutter test, le vrai réseau est bloqué : ce mock reproduit
      // exactement la ClientException du téléphone en mode avion.
      final ApiService service = ApiService(client: clientPanneReseau());

      expect(
        service.fetchParkings(),
        throwsA(
          isA<Exception>().having(
            (Exception e) => e.toString(),
            'message',
            contains('Connexion impossible au serveur Open Data'),
          ),
        ),
      );
    });

    test('serveur muet => TimeoutException (jamais d\'attente infinie)',
        () async {
      // Le timeout étant INJECTABLE dans le constructeur (dependence
      // injection, rappel du cours), on le règle à 100 ms en test :
      // on prouve la MÊME règle qu'au téléphone (8 s) sans attendre
      // 8 secondes réelles à chaque exécution de la suite.
      final ApiService service = ApiService(
        client: clientSansReponse(),
        timeout: const Duration(milliseconds: 100),
      );

      expect(service.fetchParkings(), throwsA(isA<TimeoutException>()));
    });
  });
}
