/// Module : parking_map_marker_widget.dart
///
/// Fabrique des marqueurs de la carte et pastille d'info-bulle.
///
/// Factorisation pédagogique : la liste des `Marker` flutter_map est
/// produite par une FONCTION PURE ([construireMarqueurs]) : pas d'état,
/// pas de réseau, donc testable sans afficher de carte (voir les tests).
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/parking_model.dart';
import '../models/parking_status.dart';

/// Couleur associée à un [NiveauDispo] (code couleur du sujet :
/// vert > 50 %, jaune 20-50 %, rouge < 20 %).
Color couleurNiveauDispo(NiveauDispo niveau) {
  switch (niveau) {
    case NiveauDispo.elevee:
      return Colors.green;
    case NiveauDispo.moyenne:
      return Colors.yellow;
    case NiveauDispo.critique:
      return Colors.red;
  }
}

/// Construit un marqueur flutter_map pour un parking.
///
/// Chaque `Marker` est positionné par ses coordonnées GPS réelles
/// ([LatLng] = latitude/longitude, classe fournie par `latlong2`,
/// dépendance de flutter_map).
///
/// [onTap] est appelé avec le [ParkingModel] quand l'utilisateur
/// touche le marqueur : la page d'accueil l'utilise pour ouvrir la
/// fiche de détail (navigation par objet typé, pas par index fragile).
Marker construireMarqueurParking(
  ParkingModel parking, {
  required void Function(ParkingModel) onTap,
}) {
  final NiveauDispo niveau = niveauDispoDuParking(parking);

  return Marker(
    // Coordonnées GPS du parking sur la carte.
    point: LatLng(parking.latitude, parking.longitude),
    // Taille de la zone interactive (en pixels écran).
    width: 72,
    height: 60,
    // Ancre : la POINTE de l'épingle vise le point GPS, pas son centre.
    alignment: Alignment.topCenter,
    // Clé = identifiant unique : Flutter peut ainsi retrouver/reconstruire
    // un marqueur précis quand les données se rafraîchissent.
    key: ValueKey<String>(parking.id),
    child: _PastilleMarqueur(parking: parking, niveau: niveau, onTap: onTap),
  );
}

/// Construit la liste complète des marqueurs à passer au `MarkerLayer`.
///
/// Fonction pure : mêmes entrées => mêmes marqueurs (à ceci près que
/// [onTap] est un callback). Un test vérifie : 1 parking => 1 marqueur,
/// position exacte, couleur selon le niveau.
List<Marker> construireMarqueurs(
  List<ParkingModel> parkings, {
  required void Function(ParkingModel) onTap,
}) {
  return parkings
      .map((p) => construireMarqueurParking(p, onTap: onTap))
      .toList(growable: false);
}

/// Pastille affichée sur la carte : épingle colorée + compteur de places.
class _PastilleMarqueur extends StatelessWidget {
  final ParkingModel parking;
  final NiveauDispo niveau;
  final void Function(ParkingModel) onTap;

  const _PastilleMarqueur({
    required this.parking,
    required this.niveau,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // GestureDetector : gère le tap tactile (voir cours widgets interactifs).
    return GestureDetector(
      onTap: () => onTap(parking),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Badge chiffre : disponibilité immédiate sans ouvrir la fiche.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: couleurNiveauDispo(niveau),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${parking.placesDisponibles}',
              // Texte noir sur jaune (contraste), blanc sinon.
              style: TextStyle(
                color: niveau == NiveauDispo.moyenne
                    ? Colors.black
                    : Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // Épingle de la même couleur que le badge.
          Icon(
            Icons.place,
            color: couleurNiveauDispo(niveau),
            size: 30,
          ),
        ],
      ),
    );
  }
}
