/// Module : parking_status.dart
///
/// Logique de classement des parkings selon leur disponibilité.
///
/// Volontairement écrit en pur Dart (zéro import Flutter) :
/// cette logique est ainsi testable sans framework UI, et réutilisable
/// côté serveur ou dans un autre projet. Les COULEURS correspondantes
/// vivent dans `parking_map_marker_widget.dart` (seule la vue connaît
/// Material) ; le formatage textuel, lui, est dans `parking_formatter.dart`.
///
/// ATTENTION (étape 5) : ce classement ne porte que sur le RATIO de
/// places. Un parking FERMÉ (statut 1/2) ou au compteur HS (statut 0)
/// est dessiné en GRIS par [couleurDuMarqueur], quelle que soit la
/// valeur renvoyée ici : le gris « situation » prime sur la couleur
/// « saturation ».
library;

import '../models/parking_model.dart';

/// Niveau de disponibilité d'un parking (code couleur du sujet).
enum NiveauDispo {
  /// Plus de 50 % des places libres.
  elevee,

  /// Entre 20 % et 50 % des places libres.
  moyenne,

  /// Moins de 20 % des places libres (voire complet).
  critique,
}

/// Extension : ajoute des comportements à l'enum sans le modifier.
extension NiveauDispoDetails on NiveauDispo {
  /// Libellé lisible pour l'interface.
  String get libelle {
    switch (this) {
      case NiveauDispo.elevee:
        return 'Places disponibles';
      case NiveauDispo.moyenne:
        return 'Se remplit';
      case NiveauDispo.critique:
        return 'Bientôt complet';
    }
  }
}

/// Détermine le [NiveauDispo] d'un parking à partir du ratio
/// `placesDisponibles / totalPlaces`.
///
/// Les seuils (> 0.5 et >= 0.2) sont ceux imposés par le sujet.
/// Un parking de capacité inconnue (0) est classé `critique` :
/// mieux vaut être prudent qu'afficher un faux vert rassurant.
NiveauDispo niveauDispoDuParking(ParkingModel parking) {
  if (parking.totalPlaces <= 0) return NiveauDispo.critique;
  final double ratio = parking.placesDisponibles / parking.totalPlaces;
  if (ratio > 0.5) return NiveauDispo.elevee;
  if (ratio >= 0.2) return NiveauDispo.moyenne;
  return NiveauDispo.critique;
}
