/// Tests d'intégration de [LocalDbService] (cache SQLite) avec la base
/// de données en mémoire du dérivé FFI (`sqflite_common_ffi`).
///
/// POURQUOI CES TESTS SONT DES TESTS D'INTÉGRATION (oral) :
///  Un test « unitaire » pur n'aurait pas de SQLite du tout. Ici on
///  teste VRAIMENT le SQL : le schéma, le typage SQLite (TEXT/INTEGER),
///  la transaction du batch. SQLite « en mémoire » (inMemoryDatabasePath)
///  rend le test RAPIDE (zéro disque) mais identique au téléphone.
///  C'est le meilleur compromis : on ne se fie pas à un faux.
///
/// Piège pédagogique sur les DateTime (documenté en test) : l'opérateur
/// `==` de Dart compare l'INSTANT mais auss le DÉCALAGE (un DateTime
/// local n'est JAMAIS == à son double UTC, mêmes nanosecondes !). Or le
/// aller-retour SQLite convertit en UTC puis revient en local : nos
/// modèles de test doivent donc être construits en heure LOCALE, comme
/// ceux du provider, sinon l'assertion « == » échoue pour une raison
/// qui n'a rien à voir avec la base de données.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:projet_final_devmobile/models/parking_model.dart';
import 'package:projet_final_devmobile/services/local_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/flux_nantes.dart';

void main() {
  // initialise le « provider » FFI de sqflite : sans cet appel, les
  // tests échouent sur le téléphone... d'un simulateur Desktop !
  setUpAll(() => sqfliteFfiInit());

  /// Ouvre une base vierge en RAM : identique à celle du téléphone,
  /// sans toucher le disque (le chemin `:memory:` est spécial : il veut
  /// dire « nouvelle base à chaque ouverture »).
  Future<LocalDbService> baseEnMemoire() => Future.value(
        LocalDbService(
          fabrique: databaseFactoryFfi,
          chemin: inMemoryDatabasePath,
        ),
      );

  group('LocalDbService (SQLite FFI, base en mémoire)', () {
    test('base fraîche : getCache liste vide, date de sauvegarde null',
        () async {
      final LocalDbService db = await baseEnMemoire();

      expect(await db.getCache(), isEmpty);
      expect(await db.dernierEnregistrement(), isNull);

      await db.fermer();
    });

    test('aller-retour complet : les modèles ressortent IDENTIQUES', () async {
      // Les 3 captures réelles + un modèle horodaté (DateTime local :
      // voir l'en-tête du fichier pour le piège des fuseaux).
      final ParkingModel recent = parkingDeTest(
        id: '42',
        nom: 'TEST HORODATÉ',
        horodatageDonnee: DateTime(2026, 11, 20, 18, 45, 12),
      );
      final List<ParkingModel> aSauvegarder = <ParkingModel>[
        ...modelesDuFlux(),
        recent,
      ];
      final LocalDbService db = await baseEnMemoire();

      await db.saveParkings(aSauvegarder);
      final List<ParkingModel> relus = await db.getCache();

      // Preuve la plus forte : equality exacte de TOUS les champs, y
      // compris l'horodatage (le piège du fuseau,cf. en-tête de fichier).
      expect(relus, aSauvegarder);
      expect(relus.length, 4);

      await db.fermer();
    });

    test('la deuxième sauvegarde REMPLACE la première (tout ou rien)', () async {
      // Contrat « remplace la sauvegarde entière » : le cache ne doit
      // JAMAIS mélanger deux générations de données (le vieux serait
      // présenté comme du temps réel).
      final LocalDbService db = await baseEnMemoire();

      await db.saveParkings(modelesDuFlux()); // 3 parkings
      await db.saveParkings(<ParkingModel>[parkingDeTest(id: '42')]); // 1 seul

      final List<ParkingModel> relus = await db.getCache();
      expect(relus, hasLength(1));
      expect(relus.first.id, '42');

      await db.fermer();
    });

    test('sauvegarde d\'une liste vide est IGNOREE (protège le cache)',
        () async {
      // Si l'API un jour renvoyait « 0 parking » sans erreur, on
      // écraserait un bon cache avec du vide : la garde-fou l'interdit.
      final LocalDbService db = await baseEnMemoire();
      await db.saveParkings(modelesDuFlux());

      await db.saveParkings(<ParkingModel>[]);

      expect(await db.getCache(), hasLength(3),
          reason: 'Le vide n\'est jamais une information : le cache reste intact.');
      expect(db.dernierEnregistrement(), isNotNull);

      await db.fermer();
    });

    test('dernierEnregistrement date la sauvegarde (bandeau du bandeau)',
        () async {
      // Le bandeau « données du ... » affiche CETTE date : elle doit se
      // situer entre l'avant-sauvegarde et l'après-sauvegarde.
      final LocalDbService db = await baseEnMemoire();
      final DateTime avant = DateTime.now();

      await db.saveParkings(modelesDuFlux());
      final DateTime? date = await db.dernierEnregistrement();
      final DateTime apres = DateTime.now();

      expect(date, isNotNull);
      // La date doit tomber ENTRE l'instant d'avant et celui d'après :
      // c'est l'horloge du test qui borne l'horodatage de la base.
      expect(date!.isAfter(avant), isTrue);
      expect(date.isBefore(apres), isTrue);

      await db.fermer();
    });

    test('persistance réelle : les données survivent à la fermeture', () async {
      // C'est LE test qui prouve l'utilité du cache : on ferme tout
      // (comme une appli tuée), on rouvre une instance NEUVE sur le
      // même fichier, et les données sont toujours là. En mémoire pure
      // (`:memory:`) ce test serait impossible : il écrit un vrai
      // fichier temporaire, supprimé à la fin.
      final String chemin = p.join(
        Directory.systemTemp.createTempSync('parking_test_').path,
        'parkings.db',
      );

      final LocalDbService premiereOuverture = LocalDbService(
        fabrique: databaseFactoryFfi,
        chemin: chemin,
      );
      await premiereOuverture.saveParkings(modelesDuFlux());
      await premiereOuverture.fermer(); // « l'appli est tuée »

      final LocalDbService deuxiemeOuverture = LocalDbService(
        fabrique: databaseFactoryFfi,
        chemin: chemin,
      );
      final List<ParkingModel> relus = await deuxiemeOuverture.getCache();
      await deuxiemeOuverture.fermer();

      expect(relus, hasLength(3),
          reason: 'Le mode avion se joue APRÈS la fermeture : le cache doit survivre.');
      expect(relus.map((ParkingModel parking) => parking.id),
          containsAll(<String>['1', '47', '6']));

      // Nettoyage : le fichier temporaire n'a rien à faire sur le disque.
      File(chemin).parent.deleteSync(recursive: true);
    });
  });
}
