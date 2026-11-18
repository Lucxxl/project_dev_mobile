/// Module : parking_detail_page.dart
///
/// Fiche de détail d'un parking (accessible en touchant un marqueur).
///
/// Pattern Navigation (cours) : la page reçoit le [ParkingModel]
/// DIRECTEMENT par le constructeur de la route. Pas d'id à retrouver,
/// pas de state global : la page est autonome et donc testable en
/// isolant (`tester.pumpWidget(ParkingDetailPage(parking: ...))`).
library;

import 'package:flutter/material.dart';

import '../models/parking_model.dart';
import '../models/parking_status.dart';
import '../widgets/parking_map_marker_widget.dart' show couleurNiveauDispo;
import '../widgets/status_indicator_widget.dart';

class ParkingDetailPage extends StatelessWidget {
  /// Le parking affiché (immutabilité oblige, il ne changera pas ici).
  final ParkingModel parking;

  const ParkingDetailPage({super.key, required this.parking});

  @override
  Widget build(BuildContext context) {
    final NiveauDispo niveau = niveauDispoDuParking(parking);

    return Scaffold(
      appBar: AppBar(
        title: Text(parking.nom),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // ------------------------------------------------------------
          // En-tête : disponibilité visuelle immédiate
          // ------------------------------------------------------------
          StatusIndicatorWidget(
            niveau: niveau,
            placesDisponibles: parking.placesDisponibles,
            totalPlaces: parking.totalPlaces,
          ),

          const SizedBox(height: 24),
          Text('Informations',
              style: Theme.of(context).textTheme.titleMedium),

          // ------------------------------------------------------------
          // Lignes d'information : factorisées via [_ligneInfo]
          // ------------------------------------------------------------
          _ligneInfo(Icons.location_on, 'Quartier', parking.quartier),
          _ligneInfo(
            Icons.timer,
            'Tarif horaire',
            parking.tarifParHeure == 0
                ? 'Gratuit'
                : '${parking.tarifParHeure.toStringAsFixed(2)} €/h',
          ),
          _ligneInfo(
            Icons.local_parking,
            'Capacité totale',
            '${parking.totalPlaces} places',
          ),

          const SizedBox(height: 24),
          Text('Équipements',
              style: Theme.of(context).textTheme.titleMedium),

          // Les booléens deviennent des "chips" visuels (lecture rapide).
          Wrap(
            spacing: 8,
            children: <Widget>[
              _puceEquipement('Couvert', parking.estCouvert),
              _puceEquipement('Accès PMR', parking.estHandicape),
              _puceEquipement('Local vélo', parking.accepteVelo),
            ],
          ),

          const SizedBox(height: 24),

          // ------------------------------------------------------------
          // Coordonnées brutes : utiles pour la démo à l'oral
          // (elles prouvent le lien direct mock -> marqueur carte).
          // ------------------------------------------------------------
          _ligneInfo(
            Icons.gps_fixed,
            'Coordonnées GPS',
            '${parking.latitude.toStringAsFixed(4)}, '
            '${parking.longitude.toStringAsFixed(4)}',
          ),
        ],
      ),

      // Barre d'action colorée selon la dispo : cohérence visuelle
      // avec la couleur du marqueur sur la carte.
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: couleurNiveauDispo(niveau).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            parking.estComplet
                ? 'COMPLET pour le moment'
                : '${parking.placesDisponibles} places libres '
                    'sur ${parking.totalPlaces} (${niveau.libelle})',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------
  // Sous-widgets factorisés (pas de copier-coller de ListTile)
  // -------------------------------------------------------------------

  /// Ligne "icône + titre + valeur" standard de la fiche.
  Widget _ligneInfo(IconData icone, String titre, String valeur) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icone),
      title: Text(titre),
      subtitle: Text(valeur),
    );
  }

  /// Pastille d'équipement : verte si présent, grise sinon.
  Widget _puceEquipement(String nom, bool present) {
    return Chip(
      label: Text(nom),
      avatar: Icon(
        present ? Icons.check_circle : Icons.remove_circle_outline,
        color: present ? Colors.green : Colors.grey,
      ),
    );
  }
}
