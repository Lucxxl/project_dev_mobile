/// Tests de la logique de statut [niveauDispoDuParking].
///
/// Logique pure Dart, testable sans framework : c'est tout l'intérêt
/// d'avoir séparé le calcul (parking_status.dart) de l'affichage.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';
import 'package:projet_final_devmobile/models/parking_status.dart';

/// Fabrique de test : un parking avec un taux de dispo donné.
/// Factorise la construction des 11 champs dans les cas de tests.
ParkingModel parkingAvecDispo({required int dispo, required int total}) {
  return ParkingModel(
    id: 'TEST',
    nom: 'Parking de test',
    latitude: 47.47,
    longitude: -0.55,
    placesDisponibles: dispo,
    totalPlaces: total,
    estCouvert: true,
    estHandicape: false,
    accepteVelo: false,
    tarifParHeure: 1.0,
    quartier: 'Test',
  );
}

void main() {
  group('niveauDispoDuParking - seuils du sujet', () {
    test('> 50 % de dispo => elevee (vert)', () {
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 51, total: 100)),
        NiveauDispo.elevee,
      );
    });

    test('entre 20 % et 50 % => moyenne (jaune)', () {
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 35, total: 100)),
        NiveauDispo.moyenne,
      );
      // Bornes incluses côté jaune : exactement 50 % et 20 %.
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 50, total: 100)),
        NiveauDispo.moyenne,
      );
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 20, total: 100)),
        NiveauDispo.moyenne,
      );
    });

    test('< 20 % => critique (rouge), y compris complet', () {
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 19, total: 100)),
        NiveauDispo.critique,
      );
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 0, total: 100)),
        NiveauDispo.critique,
      );
    });

    test('capacité inconnue (0 place) => critique, pas de crash', () {
      // Cas limite de division par zéro traité explicitement.
      expect(
        niveauDispoDuParking(parkingAvecDispo(dispo: 0, total: 0)),
        NiveauDispo.critique,
      );
    });
  });

  group('NiveauDispo.libelle', () {
    test('chaque niveau possède un libellé non vide', () {
      for (final NiveauDispo niveau in NiveauDispo.values) {
        expect(niveau.libelle, isNotEmpty);
      }
    });
  });
}
