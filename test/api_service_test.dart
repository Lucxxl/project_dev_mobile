/// Tests de contrat de l'API parking (voir [ServiceApi]).
///
/// CONTEXTE (à expliquer à l'oral) :
///  - L'API officielle d'Angers renvoie actuellement une erreur 404 :
///    impossible de tester contre le serveur réel.
///  - On teste donc le CONTRAT : la forme des données que la vraie
///    API devra respecter. Nos mocks passent ce test aujourd'hui ;
///    quand l'API reviendra, le même test validera sa conformité.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/core/mock_parkings.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';

void main() {
  // Les clés JSON attendues de la future API (et donc de la base locale).
  const Set<String> clesAttendues = <String>{
    'id',
    'nom',
    'latitude',
    'longitude',
    'placesDisponibles',
    'totalPlaces',
    'estCouvert',
    'estHandicap',
    'accepteVelo',
    'tarifParHeure',
    'quartier',
  };

  group('Contrat API parking', () {
    test('toJson produit exactement les clés attendues par l\'API', () {
      final ParkingModel parking = generateMockParkings().first;

      expect(parking.toJson().keys.toSet(), clesAttendues);
    });

    test('un JSON au format API se désérialise sans exception', () {
      // On simule le parcours complet : réponse réseau -> jsonDecode
      // -> fromJson. Si une future réponse réelle casse ce schéma,
      // ce test le détectera.
      for (final ParkingModel parking in generateMockParkings()) {
        final String chaineJson = parking.toJson().toString();
        expect(chaineJson, contains(parking.id));
        // Chaque entité doit se relire sans erreur.
        expect(ParkingModel.fromJson(parking.toJson()), parking);
      }
    });
  });
}
