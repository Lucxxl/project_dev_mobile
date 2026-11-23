/// Tests widgets des marqueurs de la carte [parking_map_marker_widget].
///
/// Ce qui est testé à l'étape 5 (le regard « honnêteté des données ») :
///  - la règle DE COULEUR complète : gris pour FERMÉ et pour comptage
///    hors service (statut 0) — sinon on prétendrait une disponibilité
///    inconnue ; vert/jaune/rouge sinon (seuils du sujet) ;
///  - le TEXTE du badge : un chiffre n'est honnête que si le compteur
///    marche et que le parking est ouvert ; « ? » et « Fermé » sinon ;
///  - la fabrique [construireMarqueurs] : position GPS + clés (les clés
///    `ValueKey` stabilisent les marqueurs pendant les animations).
///
/// On ne pompe PAS FlutterMap entier : les tuiles OSM exigent un réseau
/// (interdit en test) ; on teste la fabrique pure et la pastille isolée.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show Marker;
import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';
import 'package:projet_final_devmobile/widgets/parking_map_marker_widget.dart';

import 'fixtures/flux_nantes.dart';

void main() {
  group('couleurDuMarqueur : la règle honnête', () {
    test('gris pour un parking fermé (statut 1)', () {
      expect(
        couleurDuMarqueur(parkingDeTest(codeStatut: ParkingModel.statutFerme)),
        couleurMarqueurIndisponible,
      );
    });

    test('gris aussi pour le comptage hors service (statut 0)', () {
      // Le cas « LES NEFS » du flux réel : sans cette règle, il
      // afficherait une couleur comme s'il savait des choses.
      expect(
        couleurDuMarqueur(modelesDuFlux()[1]), // LES NEFS
        couleurMarqueurIndisponible,
      );
    });

    test('vert au-dessus de 50 % de places libres', () {
      expect(
        couleurDuMarqueur(parkingDeTest(placesDisponibles: 90, totalPlaces: 100)),
        Colors.green,
      );
    });

    test('jaune entre 20 et 50 %', () {
      expect(
        couleurDuMarqueur(parkingDeTest(placesDisponibles: 40, totalPlaces: 100)),
        Colors.yellow,
      );
    });

    test('rouge sous 20 % ; et le FEYDEAU réel (166/490 ≈ 34 %) est jaune',
        () {
      // Les seuils sont ceux du sujet de TP ; le cas réel du flux est
      // vérifié au passage pour prouver que nos fixtures collent à la
      // carte telle qu'elle s'affiche.
      expect(
        couleurDuMarqueur(parkingDeTest(placesDisponibles: 10, totalPlaces: 100)),
        Colors.red,
      );
      expect(couleurDuMarqueur(modelesDuFlux().first), Colors.yellow);
    });
  });

  group('Fabrique de marqueurs (fonction pure)', () {
    test('un marqueur par parking, avec la bonne position et la clé id', () {
      // position ET clé sont importantes : la position place l'épingle
      // sur la carte, la clé (ValueKey) évite que Flutter « mélange »
      // les badges quand la liste se rafraîchit (animations).
      final List<Marker> marqueurs =
          construireMarqueurs(modelesDuFlux(), onTap: (_) {});

      expect(marqueurs, hasLength(3));
      expect(marqueurs.first.key, isA<ValueKey<String>>());
      expect((marqueurs.first.key! as ValueKey<String>).value, '1');
      expect(marqueurs.first.point.latitude, closeTo(47.214075, 0.0001));
      expect(marqueurs.first.point.longitude, closeTo(-1.552559, 0.0001));
    });
  });

  group('Pastille du marqueur (widget)', () {
    // On pompe la PASTILLE seule (le `child` du Marker), pas la carte :
    // un Marker flutter_map n'est pas un Widget mais une position + un
    // enfant ; c'est l'enfant (la vignette) qui s'affiche et se teste.
    Future<void> pomperPastille(
      WidgetTester tester,
      ParkingModel parking, {
      required void Function(ParkingModel) onTap,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: construireMarqueurParking(parking, onTap: onTap).child,
            ),
          ),
        ),
      );
    }

    testWidgets('parking ouvert : le badge affiche le VRAI nombre',
        (WidgetTester tester) async {
      await pomperPastille(
        tester,
        modelesDuFlux().first, // FEYDEAU : 166 places
        onTap: (_) {},
      );

      expect(find.text('166'), findsOneWidget);
    });

    testWidgets('comptage HS (statut 0) : badge « ? », jamais de chiffre',
        (WidgetTester tester) async {
      // « 0 » sur un compteur muet laisserait croire au plein : le
      // point d'interrogation est la seule réponse honnête.
      await pomperPastille(tester, modelesDuFlux()[1], onTap: (_) {});

      expect(find.text('?'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('parking fermé : badge « Fermé », places ignorées',
        (WidgetTester tester) async {
      // Cas tordu mais réel : grille baissée ET compteur qui tourne.
      // Afficher le chiffre inciterait à se déplacer pour rien.
      await pomperPastille(
        tester,
        parkingDeTest(
            codeStatut: ParkingModel.statutFerme, placesDisponibles: 250),
        onTap: (_) {},
      );

      expect(find.text('Fermé'), findsOneWidget);
      expect(find.text('250'), findsNothing);
    });

    testWidgets('un tap sur la pastille transmet le BON parking',
        (WidgetTester tester) async {
      // C'est le callback `onTap` du widget -> la navigation réelle
      // (testée de bout en bout dans home_page_test.dart).
      ParkingModel? touche;
      await pomperPastille(
        tester,
        modelesDuFlux().first,
        onTap: (ParkingModel p) => touche = p,
      );

      // On tape sur le BADGE (le chiffre) : le GestureDetector englobe
      // toute la pastille, mais son centre géométrique tombe dans le
      // trou entre le badge et l'épingle — le tap « au centre » ne
      // rencontrerait rien. Le hit-test Flutter (le tap remonte des
      // enfants vers l'ancêtre GestureDetector) est ici l'objet même
      // du test : taper l'enfant DOIT déclencher le parent.
      await tester.tap(find.text('166'));
      expect(touche?.id, '1');
    });
  });
}
