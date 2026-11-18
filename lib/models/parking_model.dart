/// Définition du modèle de données [ParkingModel].
///
/// Ce modèle représente UN parking d'Angers tel qu'il sera renvoyé par
/// l'API officielle (data.angers.fr) ou stocké dans la base locale (SQLite).
///
/// Permet de structurer comment sera renvoyé les informations des parkings par l'API (ou mock) & dans la BDD
///
/// Concepts Dart du cours appliqués ici :
///  - Une `class` avec des champs `final` : le modèle est IMMUABLE.
///    Une fois un parking créé, on ne peut pas le modifier ; on recrée
///    une nouvelle instance (sécurité dans un contexte Flutter où le
///    même objet peut être lu par plusieurs widgets en parallèle).
///  - Constructeur principal + constructeur nommé `fromJson` :
///    la désérialisation est isolée dans une factory dédiée.
///  - Propriété calculée (`placesRestantes`) : valeur dérivée,
///    jamais stockée, donc jamais désynchronisée.
library;

class ParkingModel {
  // ---------------------------------------------------------------------
  // Champs (tous `final` => immuabilité (inchangeable), cf. introduction de classe)
  // ---------------------------------------------------------------------

  /// Identifiant unique du parking (clé côté API / base locale).
  final String id;

  /// Nom commercial du parking, ex : "Parc des Expositions".
  final String nom;

  /// Coordonnées GPS (système WGS84, utilisé par OSM et OSRM).
  final double latitude;
  final double longitude;

  /// Nombre de places actuellement libres selon l'API.
  final int placesDisponibles;

  /// Capacité totale du parking.
  final int totalPlaces;

  /// Parking en ouvrage (vrai) ou de surface (faux).
  final bool estCouvert;

  /// Présence de places réservées PMR (Personne à Mobilité Réduite).
  final bool estHandicape;

  /// Présence d'un local ou d'arceaux vélos.
  final bool accepteVelo;

  /// Tarif horaire en euros (peut valoir 0.0 si gratuité).
  final double tarifParHeure;

  /// Quartier administratif ou usuel d'Angers, ex : "Centre-Ville".
  final String quartier;

  // ---------------------------------------------------------------------
  // Constructeurs
  // ---------------------------------------------------------------------

  /// Constructeur principal (complet).
  ///
  /// `required` oblige l'appelant à fournir toutes les valeurs :
  /// impossible d'oublier un champ à la compilation (plus sûr qu'un
  /// `assert` évalué seulement à l'exécution).
  const ParkingModel({
    required this.id,
    required this.nom,
    required this.latitude,
    required this.longitude,
    required this.placesDisponibles,
    required this.totalPlaces,
    required this.estCouvert,
    required this.estHandicape,
    required this.accepteVelo,
    required this.tarifParHeure,
    required this.quartier,
  });

  /// Constructeur nommé de désérialisation JSON.
  ///
  /// Utilisé par :
  ///  - la réponse de l'API (après `jsonDecode`) ;
  ///  - la base locale [LocalDb] qui stocke des Maps/String.
  ///
  /// `factory` car on ne peut pas garantir le type exact des valeurs
  /// issues d'JSON (ex : un int reçu comme String "35").
  /// Les helpers statiques [_parseInt] / [_toDouble] / [_parseBool]
  /// factorisent cette tolérance (pas de copier-coller).
  factory ParkingModel.fromJson(Map<String, dynamic> json) {
    return ParkingModel(
      id: json['id']?.toString() ?? '',
      nom: json['nom']?.toString() ?? 'Parking inconnu',
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      placesDisponibles: _parseInt(json['placesDisponibles']),
      totalPlaces: _parseInt(json['totalPlaces']),
      estCouvert: _parseBool(json['estCouvert']),
      estHandicape: _parseBool(json['estHandicap']),
      accepteVelo: _parseBool(json['accepteVelo']),
      tarifParHeure: _toDouble(json['tarifParHeure']),
      quartier: json['quartier']?.toString() ?? '',
    );
  }

  // ---------------------------------------------------------------------
  // Propriétés calculées
  // ---------------------------------------------------------------------

  /// Places encore libres au sens métier strict :
  /// `totalPlaces - placesDisponibles` représente en réalité la
  /// fréquentation ; on suit ici la consigne du sujet à la lettre.
  ///
  /// Propriété calculée : aucun champ intermédiaire à maintenir,
  /// donc aucun risque de valeur obsolète (cf. cours POO).
  int get placesRestantes => totalPlaces - placesDisponibles;

  /// Taux d'occupation entre 0.0 et 1.0 (pratique pour les jauges UI).
  /// On protège la division par zéro : un parking de capacité 0 est
  /// considéré comme vide plutôt que de lever une exception.
  double get tauxOccupation {
    if (totalPlaces <= 0) return 0.0;
    final double occupe = placesRestantes.clamp(0, totalPlaces).toDouble();
    return occupe / totalPlaces;
  }

  /// Vrai si le parking est complet (utile pour filtrer la carte).
  bool get estComplet => placesDisponibles <= 0;

  // ---------------------------------------------------------------------
  // Sérialisation
  // ---------------------------------------------------------------------

  /// Sérialise le modèle en Map.
  ///
  /// Symétrique de [fromJson] : `ParkingModel.fromJson(m.toJson())`
  /// doit redonner un modèle identique (c'est vérifié dans les tests).
  /// Sert au stockage [LocalDb] et à l'envoi vers une API d'écriture.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nom': nom,
      'latitude': latitude,
      'longitude': longitude,
      'placesDisponibles': placesDisponibles,
      'totalPlaces': totalPlaces,
      'estCouvert': estCouvert,
      'estHandicap': estHandicape,
      'accepteVelo': accepteVelo,
      'tarifParHeure': tarifParHeure,
      'quartier': quartier,
    };
  }

  // ---------------------------------------------------------------------
  // Helpers de parsing tolérant (factorisation, voir cours "DRY")
  // ---------------------------------------------------------------------

  /// Convertit une valeur JSON en [int] avec une valeur de secours 0.
  /// L'API peut envoyer un int, un double, ou même un String "35".
  static int _parseInt(dynamic valeur) {
    if (valeur is int) return valeur;
    if (valeur is double) return valeur.round();
    if (valeur is String) return int.tryParse(valeur) ?? 0;
    return 0;
  }

  /// Identique à [_parseInt] mais pour les [double] (GPS, tarifs).
  static double _toDouble(dynamic valeur) {
    if (valeur is double) return valeur;
    if (valeur is int) return valeur.toDouble();
    if (valeur is String) return double.tryParse(valeur) ?? 0.0;
    return 0.0;
  }

  /// Convertit une valeur JSON en [bool].
  /// L'OSM data encode parfois les booléens en String ("true"/"yes").
  static bool _parseBool(dynamic valeur) {
    if (valeur is bool) return valeur;
    if (valeur is String) return valeur.toLowerCase() == 'true';
    if (valeur is num) return valeur != 0;
    return false;
  }

  // ---------------------------------------------------------------------
  // Égalité & affichage
  // ---------------------------------------------------------------------

  /// Deux parkings sont égaux s'ils ont les mêmes caractéristiques.
  /// Indispensable pour comparer des listes dans les tests unitaires
  /// (une liste de modèles sans `==` compare les références mémoire).
  @override
  bool operator ==(Object autre) {
    if (identical(this, autre)) return true;
    return autre is ParkingModel &&
        autre.id == id &&
        autre.nom == nom &&
        autre.latitude == latitude &&
        autre.longitude == longitude &&
        autre.placesDisponibles == placesDisponibles &&
        autre.totalPlaces == totalPlaces &&
        autre.estCouvert == estCouvert &&
        autre.estHandicape == estHandicape &&
        autre.accepteVelo == accepteVelo &&
        autre.tarifParHeure == tarifParHeure &&
        autre.quartier == quartier;
  }

  /// hashCode cohérent avec `==` (obligation Dart : deux objets
  /// égaux doivent avoir le même hashCode, sinon les Set/Map bugs).
  @override
  int get hashCode => Object.hash(
        id,
        nom,
        latitude,
        longitude,
        placesDisponibles,
        totalPlaces,
        estCouvert,
        estHandicape,
        accepteVelo,
        tarifParHeure,
        quartier,
      );

  /// Représentation lisible pour le débogage (`print`, logs).
  @override
  String toString() =>
      'ParkingModel($nom, $placesDisponibles/$totalPlaces places, $quartier)';
}
