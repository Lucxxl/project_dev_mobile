/// Tests widgets des marqueurs de la carte [parking_map_marker_widget].
///
/// Remplace l'ancien test du "compteur" du template Flutter : ici on
/// teste le VRAI comportement de l'app :
///  - la fabrique [construireMarqueurs] produit 1 marqueur par parking
///    avec la bonne position GPS et la bonne clé ;
///  - la pastille affichée montre le bon chiffre (test widget classique).
///
/// On ne pompe PAS FlutterMap entier : les tuiles OSM exigent un vrai
/// réseau, et un test unitaire ne doit JAMAIS dépendre d'internet
/// (lenteur + résultats non reproductibles). On teste donc la fabrique
/// pure et le widget enfant, isolés de la carte.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/core/mock_parkings.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';
import 'package:projet_final_devmobile/models/parking_status.dart';
import 'package:projet_final_devmobile/widgets/parking_map_marker_widget.dart';

void main() {
  // Un tap qui ne fait rien : on vérifie la CONSTRUCTION, pas la navigation.
  void onTapVide(ParkingModel _) {}

  group('construireMarqueurs (fabrique pure)', () {
    test('1 parking en entrée = 1 marqueur en sortie', () {
      final List<ParkingModel> parkings = generateMockParkings();
      final marqueurs = construireMarqueurs(parkings, onTap: onTapVide);

      expect(marqueurs.length, parkings.length);
    });

    test('chaque marqueur porte la position GPS et la clé de son parking',
        () {
      final List<ParkingModel> parkings = generateMockParkings();
      final marqueurs = construireMarqueurs(parkings, onTap: onTapVide);

      for (int i = 0; i < parkings.length; i++) {
        expect(marqueurs[i].point.latitude, parkings[i].latitude);
        expect(marqueurs[i].point.longitude, parkings[i].longitude);
        expect(marqueurs[i].key, ValueKey<String>(parkings[i].id));
      }
    });

    test('couleurNiveauDispo respecte le code couleur du sujet', () {
      // Les couleurs Material sont les mêmes instances => comparaison directe.
      expect(couleurNiveauDispo(NiveauDispo.elevee), Colors.green);
      expect(couleurNiveauDispo(NiveauDispo.moyenne), Colors.yellow);
      expect(couleurNiveauDispo(NiveauDispo.critique), Colors.red);
    });
  });

  group('Pastille du marqueur (widget)', () {
    testWidgets('affiche le nombre de places disponibles', (tester) async {
      final ParkingModel parking = generateMockParkings().first; // 152 places
      final marqueur = construireMarqueurParking(parking, onTap: onTapVide);

      // On pompe UNIQUEMENT l'enfant du marqueur (Contexte Material requis).
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: Center(child: marqueur.child))),
      );

      expect(find.text('${parking.placesDisponibles}'), findsOneWidget);
      expect(find.byIcon(Icons.place), findsOneWidget);
    });

    testWidgets('un tap sur la pastille déclenche le callback',
        (tester) async {
      final ParkingModel parking = generateMockParkings().first;
      ParkingModel? parkingTouche;

      final marqueur = construireMarqueurParking(
        parking,
        onTap: (p) => parkingTouche = p,
      );

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: Center(child: marqueur.child))),
      );
      await tester.tap(find.byIcon(Icons.place));

      expect(parkingTouche, parking,
          reason: 'Le callback doit recevoir LE parking touché, '
              'pas un autre (navigation vers la bonne fiche).');
    });
  });
}
