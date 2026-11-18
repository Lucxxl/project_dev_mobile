/// Module : location_service.dart
///
/// Service de géolocalisation de l'utilisateur (wrapping de geolocator).
///
/// POURQUOI un service séparé ? (oral)
///  - Isoler la logique métier (permission + position) du widget :
///    seul [LocationService] connaît le plugin geolocator. Si on
///    change de librairie GPS, un seul fichier est touché.
///  - En test, on injecte un faux service => aucun GPS réel requis.
///
/// GESTION DES PERMISSIONS (Android/iOS) — point clé de l'oral :
///  1. Le service de localisation du téléphone doit être ACTIVÉ ;
///  2. Android : les permissions `ACCESS_FINE_LOCATION` (GPS précis)
///     et `ACCESS_COARSE_LOCATION` (réseau) sont déclarées dans
///     AndroidManifest.xml, mais la permission FINE est accordée par
///     l'UTILISATEUR au 1er usage (popup système) ;
///  3. iOS : même logique, la clé `NSLocationWhenInUseUsageDescription`
///     doit exister dans Info.plist (sinon crash à la demande).
///  Ici, TOUT refus est toléré : la carte fonctionne sans pastille,
///  l'app n'est jamais bloquée par le GPS.
library;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'constantes.dart';

class LocationService {
  const LocationService();

  /// Renvoie la position actuelle de l'utilisateur, ou `null` si
  /// indisponible (permission refusée, GPS éteint, timeout...).
  ///
  /// `null` n'est PAS une erreur bloquante : l'appelant affiche alors
  /// la carte sans la pastille bleue.
  ///
  /// [delai] : plafond de la lecture GPS. Par défaut [gpsTimeLimite]
  /// (10 s, discret au démarrage automatique) ; le bouton manuel
  /// « Me localiser » passe [gpsTimeLimiteManuel] (30 s) : l'utilisateur
  /// qui CLIQUE sur « localise-moi » accepte implicitement d'attendre
  /// plus longtemps qu'une simple ouverture d'app.
  Future<LatLng?> positionActuelle({Duration? delai}) async {
    try {
      // 1) Le GPS du téléphone est-il allumé ?
      if (!await Geolocator.isLocationServiceEnabled()) {
        debugPrint('LocationService : service de localisation éteint.');
        return null;
      }

      // 2) Quelle permission l'utilisateur a-t-il accordée ?
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // Première demande : popup système (jamais contournable).
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint('LocationService : permission localisation refusée.');
        return null;
      }

      // 3) Lecture de la position, avec délai maximum pour ne pas
      //    attendre éternellement un GPS en extérieur difficile.
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          // Précision moyenne : compromis batterie/précision largement
          // suffisant pour situer un utilisateur dans une ville.
          accuracy: LocationAccuracy.medium,
          timeLimit: delai ?? gpsTimeLimite,
        ),
      );

      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      // Timeout ou panne matériel : on dégrade proprement l'expérience
      // au lieu de faire planter l'application.
      debugPrint('LocationService : échec de géolocalisation ($e).');
      return null;
    }
  }
}
