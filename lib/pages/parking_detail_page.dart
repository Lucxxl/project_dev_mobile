/// Module : parking_detail_page.dart
///
/// Fiche de détail d'un parking (accessible en touchant un marqueur).
///
/// Pattern Navigation (cours) : la page reçoit le [ParkingModel]
/// DIRECTEMENT par le constructeur de la route. Pas d'id à retrouver,
/// pas de state global : la page est autonome et donc testable en
/// isolant (`tester.pumpWidget(ParkingDetailPage(parking: ...))`).
///
/// RÈGLE D'HONNÊTETÉ DE L'ÉTAPE 5 (fil rouge du projet) :
/// le flux Open Data de Nantes Métropole ne communique NI tarif, NI
/// caractère couvert, NI places PMR, NI local vélo. Cette fiche
/// n'invente donc rien :
///  - tarif   -> « non communiqué par l'Open Data » ;
///  - équipements -> une seule ligne « non fournis », plus de fausses
///    puces vertes/rouges qui affirmaient l'absence comme si c'était
///    une information ;
///  - statut  -> libellé officiel (Fermé / Abonnés / Comptage HS...),
///    car un « 210 places libres » sur un parking FERMÉ est un mensonge.
library;

import 'package:flutter/material.dart';

import '../core/constantes.dart';
import '../models/parking_model.dart';
import '../models/parking_status.dart';
import '../utils/parking_formatter.dart';
import '../widgets/parking_map_marker_widget.dart' show couleurDuMarqueur;
import '../widgets/status_indicator_widget.dart';

class ParkingDetailPage extends StatelessWidget {
  /// Le parking affiché (immutabilité oblige, il ne changera pas ici).
  final ParkingModel parking;

  const ParkingDetailPage({super.key, required this.parking});

  @override
  Widget build(BuildContext context) {
    final NiveauDispo niveau = niveauDispoDuParking(parking);
    // Le décompte n'a de valeur que si le parking est OUVERT et que son
    // compteur vit : sinon on affiche le STATUT, pas un chiffre trompeur.
    final bool compteurFiable =
        parking.estOuvert && !parking.estComptageHorsService;
    // Fraîcheur mesurée à MAINTENANT (le calcul est injectable dans le
    // modèle précisément pour pouvoir le tester sans attendre 15 minutes).
    final bool donneePerimee = parking.horodatageDonnee != null &&
        !parking.estDonneeFraiche(auDelaDe: fraicheurDonneeMaximale);

    return Scaffold(
      appBar: AppBar(
        title: Text(parking.nom),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // ------------------------------------------------------------
          // En-tête : statut officiel d'abord (c'est lui qui commande),
          // puis la jauge de disponibilité seulement si elle est honnête.
          // ------------------------------------------------------------
          _ligneStatut(context),

          const SizedBox(height: 16),
          if (compteurFiable)
            StatusIndicatorWidget(
              niveau: niveau,
              placesDisponibles: parking.placesDisponibles,
              totalPlaces: parking.totalPlaces,
            )
          else
            // Cas fermé / abonnés / compteur HS : pas de jauge, mais un
            // encadré qui explique POURQUOI il n'y a pas de chiffre.
            _encadre(
              context,
              icon: Icons.info_outline,
              texte: parking.estComptageHorsService
                  ? "Le compteur de ce parking est hors service : "
                      "aucune disponibilité fiable n'est disponible."
                  : "Ce parking n'est pas ouvert aux clients horaires "
                      "(${parking.libelleStatut.toLowerCase()}) : le "
                      "décompte affiché par les compteurs n'a pas lieu "
                      "d'être pris au sérieux.",
              couleur: Colors.grey,
            ),

          // Fraîcheur de la mesure : « 210 places » à 9 h 05 n'est plus
          // une info temps réel à 9 h 40. On la DATE plutôt que de la
          // cacher (l'honnêteté n'efface pas, elle contextualise).
          if (parking.horodatageDonnee != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _ligneInfo(
                donneePerimee ? Icons.update : Icons.access_time,
                'Dernière mesure',
                donneePerimee
                    ? '${formatteHorodatage(parking.horodatageDonnee)} — '
                        'donnée ancienne (> ${fraicheurDonneeMaximale.inMinutes} min), '
                        'peut ne plus refléter la réalité'
                    : formatteHorodatage(parking.horodatageDonnee),
                alerte: donneePerimee,
              ),
            ),

          const SizedBox(height: 24),
          Text('Informations',
              style: Theme.of(context).textTheme.titleMedium),

          // ------------------------------------------------------------
          // Lignes d'information : factorisées via [_ligneInfo]
          // ------------------------------------------------------------
          _ligneInfo(Icons.location_on, 'Adresse', parking.quartier),
          _ligneInfo(
            Icons.euro,
            'Tarif horaire',
            // Le flux temps réel NE DIT RIEN du tarif. Écrire
            // « Gratuit » (l'ancien comportement quand tarifParHeure
            // valait 0 par défaut) aurait été un FAUX renseignement.
            parking.tarifFourni
                ? parking.tarifParHeure == 0
                    ? 'Gratuit'
                    : '${parking.tarifParHeure.toStringAsFixed(2)} €/h'
                : 'Non communiqué par l\'Open Data',
            alerte: !parking.tarifFourni,
          ),
          _ligneInfo(
            Icons.local_parking,
            'Capacité horaire',
            // Précision du vocabulaire (comprise via les métadonnées) :
            // `grp_exploitation` = places OUVERTES À L'EXPLOITATION, pas
            // la capacité physique (les places abonnés sont retirées).
            '${parking.totalPlaces} places ouvertes à l\'exploitation '
            '(hors abonnés)',
          ),

          const SizedBox(height: 24),
          Text('Équipements',
              style: Theme.of(context).textTheme.titleMedium),

          // L'API n'envoie AUCUNE information d'équipement. Les anciens
          // booléens `estCouvert`/`estHandicape`/`accepteVelo` valaient
          // `false` PAR DÉFAUT, et la fiche les peignait en « Absent » :
          // c'était une affirmation mensongère (confondre « inconnu » et
          // « non »). La fiche ne dit donc plus que la vérité : « on ne
          // sait pas » — et l'utilisateur curieux est orienté vers la
          // fiche officielle du parking.
          _encadre(
            context,
            icon: Icons.help_outline,
            texte: 'Couverture, accès PMR et local vélo : non fournis par '
                'le flux Open Data temps réel. Renseignez-vous sur la '
                'fiche officielle du parking (annuaire des parkings de '
                'la Métropole).',
            couleur: Colors.grey,
          ),

          const SizedBox(height: 24),

          // ------------------------------------------------------------
          // Coordonnées brutes : utiles pour la démo à l'oral
          // (elles prouvent le lien direct API -> marqueur carte).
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
      // avec la couleur du marqueur sur la carte. Mêmes couleurs et
      // mêmes règles qu'elles (fonctions partagées du widget marqueur) :
      // la fiche ne peut pas contredire la carte.
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: couleurDuMarqueur(parking).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _texteBarreBasse(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  /// Message de la barre inférieure : les trois régimes (fermé, complet,
  /// dispo) ont chacun leur phrase — jamais un chiffre seul hors contexte.
  String _texteBarreBasse() {
    if (!parking.estOuvert) return parking.libelleStatut.toUpperCase();
    if (parking.estComptageHorsService) {
      return 'Compteur hors service — disponibilité inconnue';
    }
    if (parking.estComplet) {
      return 'COMPLET pour le moment '
          '(< ${parking.seuilComplet} place(s))';
    }
    return '${parking.placesDisponibles} places libres '
        'sur ${parking.totalPlaces} '
        '(${niveauDispoDuParking(parking).libelle})';
  }

  // -------------------------------------------------------------------
  // Sous-widgets factorisés (pas de copier-coller de ListTile)
  // -------------------------------------------------------------------

  /// Bandeau statut (nom du parking + étiquette officielle colorée).
  Widget _ligneStatut(BuildContext context) {
    final Color couleur = couleurDuMarqueur(parking);
    return Row(
      children: <Widget>[
        Icon(Icons.local_parking, color: couleur),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            parking.libelleStatut,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: couleur, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  /// Ligne "icône + titre + valeur" standard de la fiche.
  /// [alerte] = true quand la valeur n'est qu'un aveu d'ignorance :
  /// le texte passe en gris italic pour ne PAS ressembler à une info.
  Widget _ligneInfo(IconData icone, String titre, String valeur,
      {bool alerte = false}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icone, color: alerte ? Colors.grey : null),
      title: Text(titre),
      subtitle: Text(
        valeur,
        style: alerte
            ? const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)
            : null,
      ),
    );
  }

  /// Encadré explicatif (fraîcheur, équipements inconnus...) factorisé :
  /// même forme visuelle pour tous les « nous ne savons pas dire mieux ».
  Widget _encadre(
    BuildContext context, {
    required IconData icon,
    required String texte,
    required Color couleur,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: couleur.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: couleur, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(texte, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
