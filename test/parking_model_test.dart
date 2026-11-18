/// Tests unitaires de [ParkingModel].
///
/// Rappel cours : un test unitaire teste UNE classe, sans réseau ni
/// widget. Ici on valide la désérialisation, la sérialisation et les
/// propriétés calculées.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';

void main() {
  // Map JSON type telle que renvoyée par l'API (ou la base locale).
  // Définie une seule fois (factorisation) et réutilisée par les tests.
  final Map<String, dynamic> jsonValide = <String, dynamic>{
    'id': 'ANG-003',
    'nom': 'Centre Saint-Michel',
    'latitude': 47.4720,
    'longitude': -0.5536,
    'placesDisponibles': 12,
    'totalPlaces': 280,
    'estCouvert': true,
    'estHandicap': true,
    'accepteVelo': false,
    'tarifParHeure': 1.8,
    'quartier': 'Centre-Ville',
  };

  group('ParkingModel.fromJson', () {
    test('construit un modèle complet depuis une Map valide', () {
      final ParkingModel parking = ParkingModel.fromJson(jsonValide);

      expect(parking.id, 'ANG-003');
      expect(parking.nom, 'Centre Saint-Michel');
      expect(parking.latitude, 47.4720);
      expect(parking.longitude, -0.5536);
      expect(parking.placesDisponibles, 12);
      expect(parking.totalPlaces, 280);
      expect(parking.estCouvert, isTrue);
      expect(parking.estHandicape, isTrue);
      expect(parking.accepteVelo, isFalse);
      expect(parking.tarifParHeure, 1.8);
      expect(parking.quartier, 'Centre-Ville');
    });

    test('tolère les nombres envoyés sous forme de String', () {
      // Certaines APIs (surtout OSM) envoient "35" au lieu de 35.
      final Map<String, dynamic> jsonTexte = <String, dynamic>{
        ...jsonValide,
        'placesDisponibles': '42',
        'tarifParHeure': '2.5',
        'latitude': '47.47',
      };

      final ParkingModel parking = ParkingModel.fromJson(jsonTexte);

      expect(parking.placesDisponibles, 42);
      expect(parking.tarifParHeure, 2.5);
      expect(parking.latitude, 47.47);
    });

    test('applique des valeurs par défaut si le JSON est incomplet', () {
      // On ne doit JAMAIS crasher sur une clé manquante : des défauts
      // sûrs (0, '') sont appliqués.
      final ParkingModel parking =
          ParkingModel.fromJson(<String, dynamic>{});

      expect(parking.id, '');
      expect(parking.nom, 'Parking inconnu');
      expect(parking.totalPlaces, 0);
      expect(parking.latitude, 0.0);
    });
  });

  group('ParkingModel.toJson', () {
    test('toJson puis fromJson redonne un modèle identique (aller-retour)',
        () {
      final ParkingModel original = ParkingModel.fromJson(jsonValide);
      final ParkingModel reconstruit =
          ParkingModel.fromJson(original.toJson());

      // Sans surcharge de `==`, cette comparaison échouerait :
      // c'est pour cela qu'elle est implémentée dans le modèle.
      expect(reconstruit, original);
    });
  });

  group('Propriétés calculées', () {
    test('placesRestantes = totalPlaces - placesDisponibles', () {
      final ParkingModel parking = ParkingModel.fromJson(jsonValide);
      // 280 - 12 = 268
      expect(parking.placesRestantes, 268);
    });

    test("tauxOccupation n'excède jamais 1.0 et gère capacité = 0", () {
      final ParkingModel plein = ParkingModel.fromJson(
          <String, dynamic>{...jsonValide, 'placesDisponibles': 0});
      expect(plein.tauxOccupation, 1.0);
      expect(plein.estComplet, isTrue);

      final ParkingModel vide = ParkingModel.fromJson(
          <String, dynamic>{...jsonValide, 'totalPlaces': 0});
      expect(vide.tauxOccupation, 0.0); // pas de division par zéro
    });
  });
}
