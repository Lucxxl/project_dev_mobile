/// Test de fumée ("smoke test") de la page d'accueil complète.
///
/// OBJECTIF : prouver que l'assemblage final fonctionne :
///   main (ChangeNotifierProvider) -> HomePage (FlutterMap) ->
///   18 marqueurs issus de ParkingProvider.
///
/// Points pédagogiques :
///  - AUCUN réseau requis : sous `flutter test`, les requêtes HTTP
///    sont automatiquement bloquées (réponses 400). flutter_map gère
///    cet échec en affichant des tuiles vides : le test valide la
///    STRUCTURE de l'écran, pas les tuiles elles-mêmes.
///  - Le GPS (plugin geolocator) est absent en environnement de test :
///    MissingPluginException est levée, CAPTURÉE par LocationService,
///    qui renvoie null. Le test prouve donc aussi la dégradation
///    gracieuse prévue (carte sans pastille bleue, sans crash).
///  - On utilise `tester.pump(...)` avec des durées explicites plutôt
///    que `pumpAndSettle` : le provider simule 1 s de réseau, on
///    avance l'horloge de test plutôt que d'attendre en réel.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet_final_devmobile/main.dart';
import 'package:projet_final_devmobile/providers/parking_provider.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('l\'app démarre et affiche les 18 épingles de parking',
      (tester) async {
    // On reconstruit la même arborescence que main() (logique testable
    // séparée du main pour cette raison, cf. commentaires main.dart).
    await tester.pumpWidget(
      ChangeNotifierProvider<ParkingProvider>(
        create: (_) => ParkingProvider(),
        child: const ParkingAngersApp(),
      ),
    );

    // Premier rendu : le titre de l'AppBar est présent.
    expect(find.text('Parking Angers'), findsOneWidget);

    // Les 18 parkings du mock sont immédiatement disponibles
    // (l'état initial du provider est déjà peuplé).
    expect(find.byIcon(Icons.place), findsNWidgets(18));

    // Le rafraîchissement (vrai appel HTTP, BLOQUÉ par l'environnement
    // de test => réponse 400 immédiate) doit déclencher le FALLBACK :
    // le bandeau d'honnêteté apparaît, les 18 marqueurs restent là,
    // et AUCUN crash n'est provoqué par le réseau absent.
    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.place), findsNWidgets(18));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('API indisponible : données simulées'), findsOneWidget,
        reason: 'API injoignable en test : le mode dégradé doit être '
            'signalé à l\'écran (résilience démontrée, pas cachée).');
  });

  testWidgets('un tap sur une épingle ouvre la fiche de détail',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<ParkingProvider>(
        create: (_) => ParkingProvider(),
        child: const ParkingAngersApp(),
      ),
    );

    // On laisse d'abord finir le rafraîchissement simulé (sinon un
    // timer resterait en attente à la fin du test => erreur Flutter).
    await tester.pump(const Duration(seconds: 2));

    // On touche la première épingle de la carte.
    await tester.tap(find.byIcon(Icons.place).first);
    await tester.pumpAndSettle();

    // La fiche détail du parking doit être affichée avec son titre
    // (le nom vient directement du ParkingModel touché).
    expect(find.text('Parc des Expositions'), findsOneWidget);
  });
}
