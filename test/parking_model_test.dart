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

  // -------------------------------------------------------------------------
  // SÉMANTIQUE OFFICIELLE DU FLUX NANTAIS (ajoutée à l'étape 5).
  // Les codes statut 0/1/2/5 et la règle « COMPLET » viennent des
  // MÉTADONNÉES du jeu de données (API Explore), pas d'intuitions :
  // les voici figées en tests pour que personne ne les « améliore »
  // par erreur plus tard.
  // -------------------------------------------------------------------------
  group('Statuts officiels de l\'éditeur (grp_statut)', () {
    ParkingModel avecStatut(int code) => ParkingModel(
          id: 'S$code',
          nom: 'Test',
          latitude: 47.21,
          longitude: -1.55,
          placesDisponibles: 10,
          totalPlaces: 100,
          codeStatut: code,
          estCouvert: true,
          estHandicape: false,
          accepteVelo: false,
          tarifParHeure: 0,
          quartier: 'Test',
        );

    test('5 = OUVERT : seul statut où le décompte a un sens', () {
      final ParkingModel ouvert = avecStatut(ParkingModel.statutOuvert);
      expect(ouvert.estOuvert, isTrue);
      expect(ouvert.libelleStatut, 'Ouvert');
    });

    test('0 = comptage HS : ni ouvert, ni fermé, chiffre à jeter', () {
      final ParkingModel hs =
          avecStatut(ParkingModel.statutComptageHorsService);
      expect(hs.estComptageHorsService, isTrue);
      expect(hs.estOuvert, isFalse);
      expect(hs.libelleStatut, 'Comptage indisponible');
      // Un comptage HS ne doit JAMAIS être présenté comme « complet » :
      // son 0 est un mutisme, pas une information.
      expect(hs.estComplet, isFalse);
    });

    test('1 = FERMÉ et 2 = ABONNÉS : pas des parkings « vides »', () {
      expect(avecStatut(ParkingModel.statutFerme).libelleStatut, 'Fermé');
      expect(avecStatut(ParkingModel.statutAbonnes).libelleStatut,
          'Ouvert aux abonnés uniquement');
      // Fermé != complet : deux messages utilisateurs distincts.
      expect(avecStatut(ParkingModel.statutFerme).estComplet, isFalse);
    });

    test('code inconnu : affiché brut, jamais transformé en mensonge', () {
      // L\'éditeur peut ajouter des statuts demain : on reste honnête.
      expect(avecStatut(42).libelleStatut, 'Statut inconnu (code 42)');
    });
  });

  group('Règle COMPLET de l\'éditeur (grp_complet)', () {
    ParkingModel avecDispo({required int dispo, required int seuil}) {
      return ParkingModel(
        id: 'C$dispo',
        nom: 'Test',
        latitude: 47.21,
        longitude: -1.55,
        placesDisponibles: dispo,
        totalPlaces: 490,
        codeStatut: ParkingModel.statutOuvert,
        seuilComplet: seuil,
        estCouvert: true,
        estHandicape: false,
        accepteVelo: false,
        tarifParHeure: 0,
        quartier: 'Test',
      );
    }

    test('sous le seuil officiel de 10 places => COMPLET', () {
      // Cas réel du FEYDEAU (grp_complet = 10) : 8 places = complet.
      expect(avecDispo(dispo: 8, seuil: 10).estComplet, isTrue);
    });

    test('au-dessus du seuil => pas complet (11 places, seuil 10)', () {
      expect(avecDispo(dispo: 11, seuil: 10).estComplet, isFalse);
    });
  });

  group('Fraîcheur de la donnée (capteur qui se fige)', () {
    ParkingModel horodate(DateTime? quand) => ParkingModel(
          id: 'F1',
          nom: 'Test',
          latitude: 47.21,
          longitude: -1.55,
          placesDisponibles: 10,
          totalPlaces: 100,
          codeStatut: ParkingModel.statutOuvert,
          seuilComplet: 0,
          horodatageDonnee: quand,
          estCouvert: true,
          estHandicape: false,
          accepteVelo: false,
          tarifParHeure: 0,
          quartier: 'Test',
        );

    // Le paramètre `maintenant` du modèle estInjectable : c'est CE qui
    // permet de tester la règle des 15 minutes sans attendre 15 minutes.
    test('donnée de maintenant : fraîche', () {
      final DateTime maintenant = DateTime(2026, 11, 20, 18);
      expect(
        horodate(maintenant).estDonneeFraiche(maintenant: maintenant),
        isTrue,
      );
    });

    test('frontière exacte des 15 minutes : encore fraîche (<=)', () {
      final DateTime maintenant = DateTime(2026, 11, 20, 18);
      final DateTime moinsQuinze =
          maintenant.subtract(const Duration(minutes: 15));
      expect(
        horodate(moinsQuinze).estDonneeFraiche(maintenant: maintenant),
        isTrue,
        reason: 'La borne est incluse : 15 min pile, c\'est la limite.',
      );
    });

    test('16 minutes : donnée périmée, l\'UI devra la dater', () {
      final DateTime maintenant = DateTime(2026, 11, 20, 18);
      final DateTime moinsSeize =
          maintenant.subtract(const Duration(minutes: 16));
      expect(
        horodate(moinsSeize).estDonneeFraiche(maintenant: maintenant),
        isFalse,
      );
    });

    test('horodatage inconnu : neutre, jamais une fausse alerte', () {
      expect(horodate(null).estDonneeFraiche(), isTrue,
          reason: 'Sans preuve de vieillissement, pas de fausse alarme.');
    });
  });

  group('Honnêteté du tarif', () {
    test('sans tarif fourni par l\'API, tarifFourni reste false', () {
      // Le flux nantais NE DONNE PAS le tarif : un modèle construit
      // depuis lui ne doit jamais prétendre en connaître un.
      const ParkingModel modeleSansTarif = ParkingModel(
        id: 'NT1',
        nom: 'FEYDEAU',
        latitude: 47.214,
        longitude: -1.5526,
        placesDisponibles: 166,
        totalPlaces: 490,
        codeStatut: ParkingModel.statutOuvert,
        seuilComplet: 10,
        estCouvert: true,
        estHandicape: false,
        accepteVelo: false,
        tarifParHeure: 0,
        quartier: 'Parvis Neptune',
      );
      expect(modeleSansTarif.tarifFourni, isFalse);
    });

    test('aller-retour toJson/fromJson préserve statut, seuil et horodatage',
        () {
      // Étape 5 : la sérialisation doit rester SYMÉTRIQUE alors que le
      // modèle a grandi (codeStatut, seuilComplet, horodatageDonnee,
      // tarifFourni). C'est ce round-trip qui nourrit le cache SQLite.
      final ParkingModel original = ParkingModel(
        id: '1',
        nom: 'FEYDEAU',
        latitude: 47.21407529472319,
        longitude: -1.552558781065703,
        placesDisponibles: 166,
        totalPlaces: 490,
        codeStatut: ParkingModel.statutOuvert,
        seuilComplet: 10,
        horodatageDonnee: DateTime(2026, 11, 20, 18, 38, 41),
        estCouvert: true,
        estHandicape: false,
        accepteVelo: false,
        tarifParHeure: 0,
        quartier: 'Parvis Neptune',
      );

      final ParkingModel reconstruit =
          ParkingModel.fromJson(original.toJson());

      expect(reconstruit, original);
    });
  });
}
