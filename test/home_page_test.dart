/// Test de fumée (« smoke test ») de la page d'accueil complète.
///
/// OBJECTIF (étape 5) : prouver que l'assemblage final fonctionne :
///   ParkingNantesApp -> ChangeNotifierProvider injecté -> HomePage
///   (FlutterMap) -> marqueurs issus du cache SQLite simulé.
///
/// POURQUOI injecter un provider en test plutôt que lancer l'app ?
///  Parce qu'on veut CONTROLER l'état : cache plein + API en panne
///  (bandeau « Hors connexion »), cache vide + API en panne (message
///  d'erreur), ou succès (aucun bandeau). Trois scénages qu'aucun test
///  sur appareil ne reproduirait à la demande.
///
/// Contraintes de l'environnement de test (rappel, cf. étapes 3-4) :
///  - HTTP réel bloqué sous flutter test : on injecte donc des
///    MockClients (panne simulée ou réponse 200 avec capture ODS) ;
///  - le plugin geolocator est absent : MissingPluginException est
///    CAPTURÉE par LocationService -> carte sans pastille bleue, sans
///    crash (dégradation gracieuse, déjà prouvée sur téléphone).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:projet_final_devmobile/core/service_api.dart';
import 'package:projet_final_devmobile/main.dart';
import 'package:projet_final_devmobile/providers/parking_provider.dart';

import 'fixtures/flux_nantes.dart';

void main() {
  /// Pompe l'app entière avec un provider injecté (cache + API fictifs).
  Future<void> pomperApp(
    WidgetTester tester, {
    required CacheDeTest cache,
    required dynamic client,
  }) {
    return tester.pumpWidget(
      ChangeNotifierProvider<ParkingProvider>(
        create: (_) => ParkingProvider(
          apiService: ApiService(client: client),
          cache: cache,
        ),
        child: const ParkingNantesApp(),
      ),
    );
  }

  testWidgets('cache affiché pendant que l\'API est morte : bandeau daté, '
      '3 marqueurs, aucun plantage', (WidgetTester tester) async {
    // Scénario « mode avion » réel : le téléphone avait un cache, il
    // reste utilisable — c'est LA démo de l'oral.
    await pomperApp(
      tester,
      cache: CacheDeTest(
        contenu: modelesDuFlux(),
        dateSauvegarde: DateTime(2026, 11, 20, 17, 40),
      ),
      client: clientPanneReseau(),
    );
    await tester.pumpAndSettle();

    // Les trois épingles du flux sont sur la carte (clé = id officiel).
    expect(find.byKey(const ValueKey<String>('1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('47')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('6')), findsOneWidget);

    // Bandeau honnête : données affichées MAIS identifiées comme cache.
    expect(find.textContaining('Hors connexion'), findsOneWidget);
    expect(find.textContaining('API injoignable'), findsOneWidget);
  });

  testWidgets('cache vide + API morte : message explicite, carte vide '
      '(jamais de faux parkings inventés)', (WidgetTester tester) async {
    // Premier lancement sans réseau : la seule réponse honnête est un
    // aveu. Les anciens mocks de l'étape 3 sont morts et enterrés.
    await pomperApp(tester, cache: CacheDeTest(), client: clientPanneReseau());
    await tester.pumpAndSettle();

    expect(find.textContaining('aucun cache'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('1')), findsNothing);
  });

  testWidgets('API en bonne santé : marqueurs affichés, AUCUN bandeau', (WidgetTester tester) async {
    // Tout va bien : pas de bandeau, rien à signaler à l'utilisateur.
    await pomperApp(
      tester,
      cache: CacheDeTest(),
      client: clientRepondant(200, corps: reponseOds(enregistrementsOds)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('1')), findsOneWidget);
    expect(find.textContaining('Hors connexion'), findsNothing);
    expect(find.textContaining('API injoignable'), findsNothing);
  });

  testWidgets('un tap sur une épingle ouvre la fiche du BON parking',
      (WidgetTester tester) async {
    // Test de navigation : la carte est réelle, les marqueurs aussi ;
    // on clique l'épingle FEYDEAU (id '1') et la fiche doit montrer
    // FEYDEAU — la liaison carte -> détail est vérifiée de bout en bout.
    await pomperApp(
      tester,
      cache: CacheDeTest(
        contenu: modelesDuFlux(),
        dateSauvegarde: DateTime(2026, 11, 20, 17, 40),
      ),
      client: clientPanneReseau(),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('1')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('FEYDEAU'), findsWidgets);
  });
}
