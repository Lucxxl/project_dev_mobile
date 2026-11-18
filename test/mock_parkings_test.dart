/// Tests unitaires du fichier de Mock Data [generateMockParkings].
///
/// Intérêt pédagogique : même les données simulées sont testées !
/// Elles servent de contrat de forme avec la future vraie API :
/// si un mock est incohérent, tous les écrans de démo le sont aussi.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/core/mock_parkings.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';

void main() {
  // Générée une seule fois pour tout le groupe (factorisation).
  final List<ParkingModel> parkings = generateMockParkings();

  group('generateMockParkings', () {
    test('retourne exactement 18 parkings', () {
      expect(parkings.length, 18);
    });

    test('chaque parking a un identifiant unique et non vide', () {
      final Set<String> ids = parkings.map((p) => p.id).toSet();
      expect(ids.length, 18, reason: 'Deux parkings partagent le même id !');
      expect(ids.any((id) => id.isEmpty), isFalse);
    });

    test('les coordonnées restent dans la région d\'Angers', () {
      // L'arrondi à 2 décimales ≈ 1 km : tous nos parkings doivent
      // se trouver à moins d\'une vingtaine de km du centre-ville.
      for (final ParkingModel p in parkings) {
        expect((p.latitude - centreAngersLatitude).abs() * 100, lessThan(20),
            reason: '${p.nom} : latitude aberrante (${p.latitude})');
        expect((p.longitude - centreAngersLongitude).abs() * 100, lessThan(20),
            reason: '${p.nom} : longitude aberrante (${p.longitude})');
      }
    });

    test('les données métier sont cohérentes', () {
      for (final ParkingModel p in parkings) {
        // Une disponibilité ne peut pas dépasser la capacité,
        // un tarif ne peut pas être négatif.
        expect(p.placesDisponibles, inInclusiveRange(0, p.totalPlaces),
            reason: '${p.nom} : disponibilités incohérentes');
        expect(p.totalPlaces, greaterThan(0));
        expect(p.tarifParHeure, greaterThanOrEqualTo(0.0));
        expect(p.nom, isNotEmpty);
        expect(p.quartier, isNotEmpty);
      }
    });

    test('au moins un parking est complet (cas limite pour l\'UI)', () {
      // On doit pouvoir tester l\'affichage "complet" sans tricher.
      expect(parkings.any((p) => p.estComplet), isTrue);
    });

    test('deux appels renvoient des listes indépendantes', () {
      final List<ParkingModel> seconde = generateMockParkings();
      expect(seconde, hasLength(18));
      expect(identical(seconde, parkings), isFalse,
          reason: 'Le provider modifie sa liste : chaque appel doit '
              'fournir une copie fraîche.');
    });
  });
}
