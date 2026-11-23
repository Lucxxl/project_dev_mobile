/// Définition du modèle de données [ParkingModel].
///
/// Ce modèle représente UN parking public de Nantes Métropole tel qu'il
/// est renvoyé par l'API « Explore » (data.nantesmetropole.fr) ou stocké
/// dans la base locale SQLite ([LocalDbService]).
///
/// Il sert de COLLE ENTRE LES DEUX MONDES :
///  - côté réseau : le JSON a des noms de champs barbares
///    (`grp_disponible`, `grp_exploitation`...) imposés par l'éditeur ;
///  - côté application : les widgets veulent des noms lisibles
///    (`placesDisponibles`, `totalPlaces`...).
/// Le mapping de l'un vers l'autre vit UNIQUEMENT dans [ApiService] ;
/// le modèle, lui, ne connaît que le vocabulaire métier.
///
/// Concepts Dart du cours appliqués ici :
///  - Une `class` avec des champs `final` : le modèle est IMMUABLE.
///    Une fois un parking créé, on ne peut pas le modifier ; on recrée
///    une nouvelle instance (sécurité dans un contexte Flutter où le
///    même objet peut être lu par plusieurs widgets en parallèle).
///  - Constructeur principal + constructeur nommé `fromJson` :
///    la désérialisation est isolée dans une factory dédiée.
///  - Propriétés calculées (`placesRestantes`, `estComplet`,
///    `estOuvert`) : valeurs dérivées, jamais stockées, donc jamais
///    désynchronisées avec les champs qui les produisent.
library;

class ParkingModel {
  // ---------------------------------------------------------------------
  // Champs (tous `final` => immuabilité (inchangeable), cf. introduction de classe)
  // ---------------------------------------------------------------------

  /// Identifiant unique du parking (clé côté API / base locale).
  final String id;

  /// Nom commercial du parking, ex : "GRASLIN", "GARE SUD 3".
  final String nom;

  /// Coordonnées GPS (système WGS84, utilisé par OSM et OSRM).
  final double latitude;
  final double longitude;

  /// Places actuellement libres POUR LES CLIENTS HORAIRES
  /// (colonne API `grp_disponible`).
  final int placesDisponibles;

  /// Capacité ouverte à l'exploitation horaire
  /// (colonne API `grp_exploitation`).
  ///
  /// ATTENTION au piège de lecture (compris en lisant les métadonnées
  /// officielles du jeu de données) : ce n'est PAS la capacité physique
  /// du parking, mais la capacité TOTALE moins les places réservées aux
  /// ABONNÉS. C'est donc le bon dénominateur pour un pourcentage
  /// destiné à un client horaire : ce sont les seules places qu'il peut
  /// réellement occuper.
  final int totalPlaces;

  /// Parking en ouvrage (vrai) ou de surface (faux).
  ///
  /// DONNÉE NON FOURNIE par le flux temps réel de Nantes Métropole :
  /// valeur par défaut `false`, jamais devinée. Elle ne devient
  /// significative que si une source enrichie la fournit un jour.
  final bool estCouvert;

  /// Présence de places réservées PMR (Personne à Mobilité Réduite).
  ///
  /// Même remarque que [estCouvert] : non fourni par l'API, non deviné.
  final bool estHandicape;

  /// Présence d'un local ou d'arceaux vélos. Non fourni par l'API.
  final bool accepteVelo;

  /// Tarif horaire en euros (peut valoir 0.0 si gratuité).
  ///
  /// Non fourni par le flux temps réel : voir [tarifFourni], qui
  /// permet à l'UI d'écrire « non communiqué » au lieu de prétendre que
  /// le parking est gratuit.
  final double tarifParHeure;

  /// Adresse ou quartier, ex : "Rue Scribe" (colonne API `adresse`).
  final String quartier;

  // ---------------------------------------------------------------------
  // Champs issus du flux temps réel nantais
  // ---------------------------------------------------------------------

  /// Code statut brut renvoyé par la colonne `grp_statut`.
  ///
  /// SÉMANTIQUE OFFICIELLE (métadonnées du jeu de données) :
  ///  - 0 : comptage hors service (donnée invalide) ;
  ///  - 1 : parking FERMÉ à tous les clients ;
  ///  - 2 : fermé aux clients horaires, ouvert aux seuls ABONNÉS ;
  ///  - 5 : OUVERT à tous, `placesDisponibles` exploitable.
  ///
  /// Défaut 5 : un parking sans compteur temps réel (ou un enregistrement
  /// issu d'une autre source) est traité comme « on n'a rien à signaler »,
  /// ce qui évite d'afficher un faux « FERMÉ » rouge sur toute la carte.
  final int codeStatut;

  /// Seuil de places en dessous duquel l'éditeur déclenche lui-même son
  /// panneau « COMPLET » (colonne `grp_complet`, presque toujours petit).
  ///
  /// POURQUOI le conserver au lieu de tester `placesDisponibles <= 0` ?
  /// Parce que « complet » est une règle ÉDITEUR, pas une vérité
  /// arithmétique : l'éditeur annonce la fermeture dès qu'il ne reste
  /// plus assez de places pour garantir une rotation fluide. Reproduire
  /// sa règle, c'est afficher la même chose que les panneaux en ville.
  final int seuilComplet;

  /// Horodatage de la mesure côté serveur (colonne `grp_horodatage`).
  ///
  /// C'est la clé de voûte de l'HONNÊTETÉ DE L'INFORMATION : il permet
  /// de dire à l'utilisateur « ces chiffres datent de 40 minutes » au
  /// lieu de laisser croire qu'ils sont frais (voir [estDonneeFraiche]).
  final DateTime? horodatageDonnee;

  /// Vrai quand [tarifParHeure] provient réellement d'une source.
  /// Par défaut `false` : on ne fait PAS passer une donnée absente pour
  /// une donnée nulle.
  final bool tarifFourni;

  // ---------------------------------------------------------------------
  // Constructeurs
  // ---------------------------------------------------------------------

  /// Constructeur principal (complet).
  ///
  /// `required` oblige l'appelant à fournir les informations
  /// incontournables : impossible d'oublier un champ à la compilation
  /// (plus sûr qu'un `assert` évalué seulement à l'exécution).
  /// Les champs temps réel ont des valeurs par défaut SÛRES, ce qui
  /// laisse le constructeur léger pour les tests et l'affichage.
  const ParkingModel({
    required this.id,
    required this.nom,
    required this.latitude,
    required this.longitude,
    required this.placesDisponibles,
    required this.totalPlaces,
    required this.quartier,
    this.estCouvert = false,
    this.estHandicape = false,
    this.accepteVelo = false,
    this.tarifParHeure = 0.0,
    this.codeStatut = statutOuvert,
    this.seuilComplet = 0,
    this.horodatageDonnee,
    this.tarifFourni = false,
  });

  /// Désérialise un enregistrement au FORMAT DE L'APPLICATION
  /// (et non au format brut de Nantes Métropole).
  ///
  /// Il est donc utilisé par DEUX appelants :
  ///  - la base locale SQLite, qui stocke exactement [toJson] ;
  ///  - les tests, qui fabriquent des JSON lisibles.
  /// Le format de l'API, lui, est traduit dans `service_api.dart` :
  /// deux formats différents => deux lecteurs distincts, et surtout
  /// aucun champ barbare qui s'infiltre dans les widgets.
  ///
  /// `factory` car on ne peut pas garantir le type exact des valeurs
  /// issues de JSON (ex : un int reçu comme String "35"). Les helpers
  /// statiques [_parseInt] / [_toDouble] / [_parseBool] factorisent
  /// cette tolérance (pas de copier-coller).
  factory ParkingModel.fromJson(Map<String, dynamic> json) {
    // Un horodatage absent, nul ou illisible devient `null` : mieux vaut
    // « fraîcheur inconnue » qu'une date inventée qui rassurerait à tort.
    final String? brutHorodatage = json['horodatageDonnee']?.toString();
    return ParkingModel(
      id: json['id']?.toString() ?? '',
      nom: json['nom']?.toString() ?? 'Parking inconnu',
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      placesDisponibles: _parseInt(json['placesDisponibles']),
      totalPlaces: _parseInt(json['totalPlaces']),
      quartier: json['quartier']?.toString() ?? '',
      estCouvert: _parseBool(json['estCouvert']),
      estHandicape: _parseBool(json['estHandicap']),
      accepteVelo: _parseBool(json['accepteVelo']),
      tarifParHeure: _toDouble(json['tarifParHeure']),
      codeStatut: _parseInt(json['codeStatut'], defaut: statutOuvert),
      seuilComplet: _parseInt(json['seuilComplet']),
      horodatageDonnee: brutHorodatage == null
          ? null
          : DateTime.tryParse(brutHorodatage)?.toLocal(),
      tarifFourni: _parseBool(json['tarifFourni']),
    );
  }

  // ---------------------------------------------------------------------
  // Statuts officiels du flux nantais (constantes nommées : pas de
  // nombre « magique » comparé à `codeStatut` dans les widgets)
  // ---------------------------------------------------------------------

  /// Comptage hors service : le nombre affiché n'a aucune valeur.
  static const int statutComptageHorsService = 0;

  /// Parking fermé à tous les clients.
  static const int statutFerme = 1;

  /// Fermé aux horaires, ouvert aux abonnés (nuit, dimanche...).
  static const int statutAbonnes = 2;

  /// Ouvert à tous les clients : la disponibilité est fiable.
  static const int statutOuvert = 5;

  // ---------------------------------------------------------------------
  // Propriétés calculées
  // ---------------------------------------------------------------------

  /// Fréquentation dérivée : `totalPlaces - placesDisponibles`.
  ///
  /// Propriété calculée : aucun champ intermédiaire à maintenir, donc
  /// aucun risque de valeur obsolète (cf. cours POO).
  int get placesRestantes => totalPlaces - placesDisponibles;

  /// Taux d'occupation entre 0.0 et 1.0 (pratique pour les jauges UI).
  /// On protège la division par zéro : un parking de capacité 0 est
  /// considéré comme vide plutôt que de lever une exception.
  double get tauxOccupation {
    if (totalPlaces <= 0) return 0.0;
    final double occupe = placesRestantes.clamp(0, totalPlaces).toDouble();
    return occupe / totalPlaces;
  }

  /// Vrai quand le statut officiel laisse entrer un client horaire
  /// (le code 5 de l'éditeur).
  bool get estOuvert => codeStatut == statutOuvert;

  /// Vrai quand le comptage est muet : le nombre de places libres ne
  /// doit JAMAIS être présenté comme une information fiable.
  bool get estComptageHorsService =>
      codeStatut == statutComptageHorsService;

  /// Libellé du statut selon la grille de lecture officielle de
  /// Nantes Métropole, y compris quand le décompte est indisponible.
  ///
  /// POURQUOI dans le modèle et non dans la page ? Parce que la fiche
  /// détail, la pastille de la carte et les tests doivent afficher
  /// EXACTEMENT le même mot : une règle de vocabulaire => un seul endroit.
  String get libelleStatut {
    switch (codeStatut) {
      case statutFerme:
        return 'Fermé';
      case statutAbonnes:
        return 'Ouvert aux abonnés uniquement';
      case statutComptageHorsService:
        return 'Comptage indisponible';
      case statutOuvert:
        return 'Ouvert';
      default:
        // Code inconnu (l'éditeur peut en ajouter) : on n'invente rien,
        // on affiche le code brut, bien plus utile au débogage qu'un
        // « Ouvert » optimiste ou qu'une exception qui ferait planter
        // la carte pour un parking sur 27.
        return 'Statut inconnu (code $codeStatut)';
    }
  }

  /// Règle « COMPLET » de l'éditeur : le décompte est passé sous son
  /// propre seuil. Sans seuil renseigné, on retombe sur zéro place.
  ///
  /// Un parking FERMÉ n'est pas « COMPLET » : ce sont deux messages
  /// différents pour l'utilisateur (il ne sert à rien d'attendre).
  bool get estComplet =>
      estOuvert && placesDisponibles <= seuilComplet;

  /// Le décompte est-il assez récent pour être présenté comme fiable ?
  ///
  /// POURQUOI ce test (règle issue des métadonnées du jeu de données) ?
  /// Parce qu'un capteur en panne continue souvent d'envoyer sa DERNIÈRE
  /// valeur. Sans contrôle de fraîcheur, l'app afficherait avec le même
  /// aplomb « 250 places » à 10 h qu'à 9 h 05. L'UI doit donc pouvoir
  /// dire « donnée du 20/11 09:05 » : c'est plus honnête, et c'est ce
  /// qu'on attend d'une appli qui affiche des données publiques.
  bool estDonneeFraiche({
    Duration auDelaDe = const Duration(minutes: 15),
    DateTime? maintenant,
  }) {
    final DateTime? horodatage = horodatageDonnee;
    // Fraîcheur inconnue => on ne peut pas jurer qu'elle est fraîche,
    // mais on n'a pas non plus la preuve qu'elle est vieille : le null
    // remonte et c'est à l'UI de rester neutre.
    if (horodatage == null) return true;
    // [maintenant] est injectable pour les tests (on ne peut pas
    // attendre 15 minutes réelles pour prouver qu'une donnée est
    // périmée !) ; en production il vaut simplement DateTime.now().
    final DateTime reference = maintenant ?? DateTime.now();
    return reference.difference(horodatage).abs() <= auDelaDe;
  }

  // ---------------------------------------------------------------------
  // Sérialisation
  // ---------------------------------------------------------------------

  /// Sérialise le modèle en Map.
  ///
  /// Symétrique de [fromJson] : `ParkingModel.fromJson(m.toJson())`
  /// doit redonner un modèle identique (c'est vérifié dans les tests).
  /// Sert au stockage SQLite : chaque clé devient une colonne, chaque
  /// valeur un scalaire (bool et DateTime sont aplatis, voir la
  /// documentation de [LocalDbService]).
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nom': nom,
      'latitude': latitude,
      'longitude': longitude,
      'placesDisponibles': placesDisponibles,
      'totalPlaces': totalPlaces,
      'quartier': quartier,
      'estCouvert': estCouvert,
      'estHandicap': estHandicape,
      'accepteVelo': accepteVelo,
      'tarifParHeure': tarifParHeure,
      'tarifFourni': tarifFourni,
      'codeStatut': codeStatut,
      'seuilComplet': seuilComplet,
      // L'ISO 8601 est le seul format date que JSON et SQLite traversent
      // sans ambiguïté (et sans dépendre d'une locale d'affichage).
      'horodatageDonnee': horodatageDonnee?.toUtc().toIso8601String(),
    };
  }

  // ---------------------------------------------------------------------
  // Helpers de parsing tolérant (factorisation, voir cours "DRY")
  // ---------------------------------------------------------------------

  /// Convertit une valeur JSON en [int] avec une valeur de secours.
  /// L'API peut envoyer un int, un double, ou même un String "35".
  static int _parseInt(dynamic valeur, {int defaut = 0}) {
    if (valeur is int) return valeur;
    if (valeur is double) return valeur.round();
    if (valeur is String) return int.tryParse(valeur) ?? defaut;
    return defaut;
  }

  /// Identique à [_parseInt] mais pour les [double] (GPS, tarifs).
  static double _toDouble(dynamic valeur) {
    if (valeur is double) return valeur;
    if (valeur is int) return valeur.toDouble();
    if (valeur is String) return double.tryParse(valeur) ?? 0.0;
    return 0.0;
  }

  /// Convertit une valeur JSON en [bool].
  /// SQLite stocke les booléens en 0/1, et certaines APIs les encodent
  /// en String ("true"/"yes") : le lecteur accepte les trois formes.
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
  /// C'est aussi ce qui permet de vérifier qu'un aller-retour
  /// SQLite -> mémoire n'a rien perdu ni décalé.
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
        autre.quartier == quartier &&
        autre.estCouvert == estCouvert &&
        autre.estHandicape == estHandicape &&
        autre.accepteVelo == accepteVelo &&
        autre.tarifParHeure == tarifParHeure &&
        autre.tarifFourni == tarifFourni &&
        autre.codeStatut == codeStatut &&
        autre.seuilComplet == seuilComplet &&
        autre.horodatageDonnee == horodatageDonnee;
  }

  /// hashCode cohérent avec `==` (obligation Dart : deux objets
  /// égaux doivent avoir le même hashCode, sinon les Set/Map buguent).
  @override
  int get hashCode => Object.hash(
        id,
        nom,
        latitude,
        longitude,
        placesDisponibles,
        totalPlaces,
        quartier,
        estCouvert,
        estHandicape,
        accepteVelo,
        tarifParHeure,
        tarifFourni,
        codeStatut,
        seuilComplet,
        horodatageDonnee,
      );

  /// Représentation lisible pour le débogage (`print`, logs).
  @override
  String toString() =>
      'ParkingModel($nom, $placesDisponibles/$totalPlaces places, '
      '$libelleStatut, $quartier)';
}
