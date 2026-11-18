/// Module : status_indicator_widget.dart
///
/// Indicateur visuel de disponibilité : jauge + chiffres + libellé.
///
/// Réutilisable (fiche détail, futures cartes de liste) : c'est un
/// widget "présentationnel" qui ne reçoit que des données brutes
/// via son constructeur (pas d'accès direct au provider).
library;

import 'package:flutter/material.dart';

import '../models/parking_status.dart';

class StatusIndicatorWidget extends StatelessWidget {
  /// Niveau calculé en amont ([niveauDispoDuParking]) : le widget
  /// N'INVENTE aucune logique métier, il dessine uniquement.
  final NiveauDispo niveau;
  final int placesDisponibles;
  final int totalPlaces;

  const StatusIndicatorWidget({
    super.key,
    required this.niveau,
    required this.placesDisponibles,
    required this.totalPlaces,
  });

  /// Couleur associée au niveau (code couleur du sujet).
  Color get _couleur {
    switch (niveau) {
      case NiveauDispo.elevee:
        return Colors.green;
      case NiveauDispo.moyenne:
        return Colors.orange;
      case NiveauDispo.critique:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ratio occupé (jamais divisé par zéro : capacité <= 0 => 0).
    final double ratio = totalPlaces <= 0
        ? 0.0
        : (1 - placesDisponibles / totalPlaces).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '$placesDisponibles places libres',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: _couleur, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        // Jauge d'occupation (partie pleine = places prises).
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 12,
            color: _couleur,
            backgroundColor: Colors.grey.shade300,
          ),
        ),
        const SizedBox(height: 4),
        Text('${niveau.libelle} — $totalPlaces places au total',
            style: const TextStyle(color: Colors.grey)),
      ],
    );
  }
}
