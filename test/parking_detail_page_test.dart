/// Tests widgets de la fiche de détail [ParkingDetailPage].
///
/// La fiche est le lieu où le modèle [ParkingModel] « parle » à
/// l'utilisateur. On y vérifie l'HONNÊTETÉ DE L'AFFICHAGE, point central
/// de l'étape 5 :
///  - un comptage hors service n'affiche AUCUNE jauge ni faux chiffre ;
///  - un parking fermé n'affiche pas son chiffre « disponible » ;
///  - un parking ouvert affiche le vrai chiffre du flux réel ;
///  - l'API ne fournit pas de tarif : mention explicite, jamais un
///    tarif inventé ;
///  - une donnée trop vieille est signalée (« donnée ancienne »).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/models/parking_model.dart';
import 'package:projet_final_devmobile/pages/parking_detail_page.dart';

import 'fixtures/flux_nantes.dart';

void main() {
  Future<void> pomperFiche(WidgetTester tester, ParkingModel parking) {
    return tester.pumpWidget(
      MaterialApp(home: ParkingDetailPage(parking: parking)),
    );
  }

  group('Fiche de détail : ce que le flux sait, ce qu\'il ne sait pas', () {
    testWidgets('comptage HS : aucune jauge mensongère, statut clair',
        (WidgetTester tester) async {
      // « LES NEFS » (statut 0) : son 0 n'est pas un parking plein,
      // c'est un compteur muet. La fiche doit refuser de choisir à la
      // place des données.
      await pomperFiche(tester, modelesDuFlux()[1]);

      expect(find.text('LES NEFS'), findsWidgets);
      expect(find.textContaining('places libres'), findsNothing,
          reason: 'Aucun chiffre n\'est disponible : aucun ne doit s\'afficher.');
    });

    testWidgets('parking fermé : le chiffre du compteur ne s\'affiche pas',
        (WidgetTester tester) async {
      // Grille baissée : « 250 places libres » serait une incitation à
      // un déplacement inutile — la fiche s'arrête au statut.
      await pomperFiche(
        tester,
        parkingDeTest(
          nom: 'JEANNE DARC',
          codeStatut: ParkingModel.statutFerme,
          placesDisponibles: 250,
          totalPlaces: 400,
        ),
      );

      expect(find.text('JEANNE DARC'), findsWidgets);
      expect(find.textContaining('places libres'), findsNothing);
    });

    testWidgets('parking ouvert : le vrai chiffre du flux, sans inventer',
        (WidgetTester tester) async {
      // FEYDEAU : 166 places pour 490 — chiffres issus de la capture
      // du flux officiel (aucun nombre de test inventé).
      await pomperFiche(tester, modelesDuFlux().first);

      expect(find.textContaining('166 places libres'), findsWidgets);
    });

    testWidgets('tarif : mention « non communiqué », jamais inventé',
        (WidgetTester tester) async {
      // L'Open Data Nantes ne fournit PAS le tarif. Plutôt que de
      // recopier un tarif de blog ou d'inventer, la fiche l'avoue.
      await pomperFiche(tester, modelesDuFlux().first);

      expect(find.textContaining('Non communiqué'), findsWidgets);
    });

    testWidgets('donnée trop vieille : la fiche le dit (dater, pas cacher)',
        (WidgetTester tester) async {
      // Le flux est censé se rafraîchir toutes les ~2 minutes ; au-delà
      // de 15 minutes (seuil de constantes.dart), méfiance légitime.
      await pomperFiche(
        tester,
        parkingDeTest(
          horodatageDonnee:
              DateTime.now().subtract(const Duration(minutes: 40)),
        ),
      );

      expect(find.textContaining('donnée ancienne'), findsWidgets);
    });

    testWidgets('donnée fraîche : aucun avertissement de vieillissement',
        (WidgetTester tester) async {
      await pomperFiche(
        tester,
        parkingDeTest(horodatageDonnee: DateTime.now()),
      );

      expect(find.textContaining('donnée ancienne'), findsNothing);
    });
  });
}
