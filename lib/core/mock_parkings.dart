/// Module : mock_parkings.dart
///
/// Génération de données simulées (Mock Data) pour les parkings d'Angers.
///
/// POURQUOI un mock ? (à expliquer à l'oral)
///  - L'API officielle de la ville d'Angers renvoie actuellement une
///    erreur 404 : on ne peut pas développer ni tester contre elle.
///  - Plutôt que de bloquer le chantier, on simule une réponse réaliste
///    avec la MÊME forme que [ParkingModel.fromJson]. Quand l'API sera
///    rétablie, il suffira de remplacer cet appel par un `http.get`
///    dans [ServiceApi] : aucun autre fichier ne changera.
///
/// Concepts appliqués :
///  - Liste `const` : les valeurs fixes sont évaluées à la compilation
///    (optimisation vue en cours, mot-clé `const`).
///  - Factorisation : le modèle [ParkingModel] sert une seule fois par
///    parking, aucune duplication de structure JSON.
library;

import '../models/parking_model.dart';

/// Coordonnées approximatives du centre-ville d'Angers (place Ralliement).
/// Sert de référence pour vérifier que nos mocks restent plausibles.
const double centreAngersLatitude = 47.4737;
const double centreAngersLongitude = -0.5516;

/// Génère la liste des 18 parkings simulés d'Angers.
///
/// Les coordonnées sont réelles (quartiers connus d'Angers), les
/// disponibilités et tarifs sont vraisemblables mais fictifs.
///
/// Retourne une nouvelle liste à chaque appel : le provider pourra
/// donc la modifier (simuler un rafraîchissement) sans corrompre
/// une source commune.
List<ParkingModel> generateMockParkings() {
  // La source reste `const` (optimisée à la compilation) mais on
  // renvoie une COPIE modifiable : le provider devra la mettre à
  // jour sur place (clear + addAll) lors des rafraîchissements.
  return List<ParkingModel>.of(const <ParkingModel>[
    ParkingModel(
      id: 'ANG-001',
      nom: 'Parc des Expositions',
      latitude: 47.4796,
      longitude: -0.5869,
      placesDisponibles: 152,
      totalPlaces: 600,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 0.0,
      quartier: 'Monplaisir',
    ),
    ParkingModel(
      id: 'ANG-002',
      nom: 'Gare Masterel',
      latitude: 47.4686,
      longitude: -0.5490,
      placesDisponibles: 34,
      totalPlaces: 350,
      estCouvert: true,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 2.5,
      quartier: 'Gare - Maison Bleue',
    ),
    ParkingModel(
      id: 'ANG-003',
      nom: 'Centre Saint-Michel',
      latitude: 47.4720,
      longitude: -0.5536,
      placesDisponibles: 12,
      totalPlaces: 280,
      estCouvert: true,
      estHandicape: true,
      accepteVelo: false,
      tarifParHeure: 1.8,
      quartier: 'Centre-Ville',
    ),
    ParkingModel(
      id: 'ANG-004',
      nom: 'Place du Ralliement',
      latitude: 47.4734,
      longitude: -0.5531,
      placesDisponibles: 0,
      totalPlaces: 190,
      estCouvert: true,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 2.0,
      quartier: 'Centre-Ville',
    ),
    ParkingModel(
      id: 'ANG-005',
      nom: 'Château - Boutrois',
      latitude: 47.4704,
      longitude: -0.5520,
      placesDisponibles: 47,
      totalPlaces: 160,
      estCouvert: false,
      estHandicape: false,
      accepteVelo: true,
      tarifParHeure: 1.2,
      quartier: 'Centre-Ville',
    ),
    ParkingModel(
      id: 'ANG-006',
      nom: 'Place de Lorraine',
      latitude: 47.4717,
      longitude: -0.5447,
      placesDisponibles: 50,
      totalPlaces: 120,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: false,
      tarifParHeure: 1.5,
      quartier: 'Doutre - Bas de Chavry',
    ),
    ParkingModel(
      id: 'ANG-007',
      nom: 'La Fayette',
      latitude: 47.4751,
      longitude: -0.5566,
      placesDisponibles: 8,
      totalPlaces: 430,
      estCouvert: true,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 2.2,
      quartier: 'Centre-Ville',
    ),
    ParkingModel(
      id: 'ANG-008',
      nom: 'Thiers',
      latitude: 47.4763,
      longitude: -0.5527,
      placesDisponibles: 61,
      totalPlaces: 210,
      estCouvert: true,
      estHandicape: false,
      accepteVelo: false,
      tarifParHeure: 1.6,
      quartier: 'Centre-Ville',
    ),
    ParkingModel(
      id: 'ANG-009',
      nom: 'Capucins',
      latitude: 47.4708,
      longitude: -0.5593,
      placesDisponibles: 23,
      totalPlaces: 95,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 1.0,
      quartier: 'Doutre',
    ),
    ParkingModel(
      id: 'ANG-010',
      nom: 'Saint-Serge',
      latitude: 47.4820,
      longitude: -0.5610,
      placesDisponibles: 88,
      totalPlaces: 320,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 0.8,
      quartier: 'Saint-Serge',
    ),
    ParkingModel(
      id: 'ANG-011',
      nom: 'Belle-Beille Campus',
      latitude: 47.4827,
      longitude: -0.5873,
      placesDisponibles: 130,
      totalPlaces: 400,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 0.5,
      quartier: 'Belle-Beille',
    ),
    ParkingModel(
      id: 'ANG-012',
      nom: 'Roseraie - Coiffaire',
      latitude: 47.4642,
      longitude: -0.5272,
      placesDisponibles: 41,
      totalPlaces: 150,
      estCouvert: false,
      estHandicape: false,
      accepteVelo: false,
      tarifParHeure: 0.9,
      quartier: 'Roseraie - Pignerolles',
    ),
    ParkingModel(
      id: 'ANG-013',
      nom: 'Lac de Maine',
      latitude: 47.4954,
      longitude: -0.6178,
      placesDisponibles: 210,
      totalPlaces: 500,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 0.0,
      quartier: 'Lac de Maine',
    ),
    ParkingModel(
      id: 'ANG-014',
      nom: 'CHU - Larrey',
      latitude: 47.4698,
      longitude: -0.5369,
      placesDisponibles: 5,
      totalPlaces: 240,
      estCouvert: true,
      estHandicape: true,
      accepteVelo: false,
      tarifParHeure: 1.4,
      quartier: 'Avril - Sainte-Thérèse',
    ),
    ParkingModel(
      id: 'ANG-015',
      nom: 'Deux Croix - République',
      latitude: 47.4489,
      longitude: -0.5551,
      placesDisponibles: 29,
      totalPlaces: 180,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 1.1,
      quartier: 'Deux Croix - Hearteloüere',
    ),
    ParkingModel(
      id: 'ANG-016',
      nom: 'Saint-Léonard des Esves',
      latitude: 47.4497,
      longitude: -0.5757,
      placesDisponibles: 17,
      totalPlaces: 85,
      estCouvert: false,
      estHandicape: false,
      accepteVelo: false,
      tarifParHeure: 0.7,
      quartier: 'Saint-Léonard - Bouère',
    ),
    ParkingModel(
      id: 'ANG-017',
      nom: 'La Baratte',
      latitude: 47.4534,
      longitude: -0.5633,
      placesDisponibles: 55,
      totalPlaces: 140,
      estCouvert: false,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 0.6,
      quartier: 'Moulin - Baratte',
    ),
    ParkingModel(
      id: 'ANG-018',
      nom: 'Grand Quartier Cinémas',
      latitude: 47.4843,
      longitude: -0.5389,
      placesDisponibles: 76,
      totalPlaces: 260,
      estCouvert: true,
      estHandicape: true,
      accepteVelo: true,
      tarifParHeure: 1.9,
      quartier: 'Haut de Saint-Aubin',
    ),
  ]);
}
