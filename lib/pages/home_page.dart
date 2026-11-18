/// Page d'accueil : carte OpenStreetMap + marqueurs des parkings.
///
/// Architecture de l'écran (vue d'ensemble pour l'oral) :
///
///   Scaffold
///   └── Stack                      <- superpose carte + calques UI
///       ├── FlutterMap             <- la carte (Tuiles OSM, Marqueurs, Cercles)
///       ├── bandeau d'erreur       <- si le provider a une erreur
///       └── FloatingActionButton <- rafraîchir / me recentrer (Non Fonctionnel)
///
/// Le STATE de l'app (liste des parkings) vit dans [ParkingProvider] :
/// cette page ne fait que LISTER et DESSINER (séparation des
/// responsabilités, cf. (cours sur le State Management)).
///
/// POURQUOI un StatefulWidget ici ?
///  - Uniquement pour l'état LOCAL de la vue : le contrôleur de carte
///    (recentrer), la position GPS de l'utilisateur, l'affichage du
///    spinner. Les DONNÉES restent dans le provider.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/constantes.dart';
import '../core/location_service.dart';
import '../models/parking_model.dart';
import '../providers/parking_provider.dart';
import '../widgets/parking_map_marker_widget.dart';
import 'parking_detail_page.dart';

class HomePage extends StatefulWidget { ///Ici j'ai mon HomePage que j'avais dans le main.dart
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Contrôleur flutter_map : permet de piloter la carte par programme
  /// (recentrer sur l'utilisateur après lecture du GPS).
  final MapController _controleurCarte = MapController();

  /// Service GPS injecté (constructeur vide => remplaçable en test).
  final LocationService _serviceLocation = const LocationService();

  /// Position de l'utilisateur (null = pas encore connue/refusée).
  LatLng? _positionUtilisateur;

  /// Vrai pendant une lecture GPS en cours : empêche le double-tap
  /// sur le bouton « Me localiser » (deux Future GPS simultanés
  /// n'apportent rien et gaspillent la batterie).
  bool _localisationEnCours = false;

  @override
  void initState() {
    super.initState();
    // Chargement des parkings SIMULÉS (Future de démo, voir provider)
    // + lecture GPS, déclenchés APRÈS le premier build : on ne touche
    // jamais au widget pendant sa construction (règle Flutter).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ParkingProvider>().refreshParkings();
      _chargerPositionUtilisateur();
    });
  }

  /// Lit le GPS, sans jamais bloquer l'UI :
  /// `await` dans une méthode asynchrone, puis mise à jour d'état
  /// conditionnée par `mounted` (le widget a-t-il encore un avenir ?).
  ///
  /// [manuel] = true quand c'est l'utilisateur qui appuie sur
  /// « Me localiser » : en cas d'échec on lui explique pourquoi
  /// (SnackBar) au lieu de rester muet comme au démarrage
  /// automatique. Un échec GPS n'est JAMAIS un crash : c'est un
  /// `null` (voir LocationService).
  Future<void> _chargerPositionUtilisateur({bool manuel = false}) async {
    if (_localisationEnCours) return; // garde anti double-tap
    _localisationEnCours = true;

    // Budget temps adapté au contexte : 10 s si on ouvre juste l'app,
    // 30 s quand l'utilisateur demande explicitement « localise-moi ».
    final LatLng? position = await _serviceLocation.positionActuelle(
      delai: manuel ? gpsTimeLimiteManuel : gpsTimeLimite,
    );
    _localisationEnCours = false;
    if (!mounted) return; // widget tué pendant l'attente (navigation)

    if (position == null) {
      if (manuel) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
            'Position indisponible : le GPS cherche encore (intérieur ?). '
            'Réessayez dehors.',
          ),
          duration: Duration(seconds: 3),
        ));
      }
      return; // refusé ou injoignable : carte sans pastille, pas de crash
    }

    setState(() => _positionUtilisateur = position);
    // On recentre la carte sur l'utilisateur (zoom 15 : quartier immédiat).
    // C'est ce qui fait apparaître La Poissonnière... même hors d'Angers :
    // la position GPS est mondiale, seules les DONNÉES sont angevines.
    _controleurCarte.move(position, 15);
  }

  /// Ouverture de la fiche détail d'un parking (navigation typée :
  /// on passe l'OBJET, pas un index qui peut changer au refresh).
  void _ouvrirDetail(ParkingModel parking) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParkingDetailPage(parking: parking),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Consumer : se reconstruit automatiquement quand le provider
    // appelle notifyListeners() (fin du rafraîchissement, etc.).
    return Consumer<ParkingProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Parking Angers'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight),
              // L'API est-elle en panne ? La légende affiche une pastille
              // d'avertissement : l'utilisateur sait que les chiffres
              // viennent du mode dégradé (honnêteté de l'info).
              child: _LegendeCouleurs(
                simule: provider.utiliseDonneesSimulees,
              ),
            ),
          ),
          body: Stack(
            children: <Widget>[
              // ---------------------------------------------------------
              // CALQUE 1 : la carte interactive
              // ---------------------------------------------------------
              FlutterMap(
                mapController: _controleurCarte,
                options: MapOptions(
                  // Centre et zoom issus des constantes documentées
                  // (pourquoi Angers ? voir constantes.dart).
                  initialCenter: const LatLng(
                    carteCentreLatitude,
                    carteCentreLongitude,
                  ),
                  initialZoom: carteZoomInitial,
                  // Empêche de zoomer si loin que les tuiles manquent.
                  minZoom: 10,
                  maxZoom: 18,
                ),
                children: <Widget>[
                  // TILES : fond de carte OpenStreetMap.
                  // Chaque carré de la carte est une image {z}/{x}/{y}.
                  // Pas de clé API nécessaire (contrairement à Google Maps).
                  TileLayer(
                    urlTemplate: osmTileUrlTemplate,
                    // La politique OSM exige qu'une app s'identifie.
                    userAgentPackageName: osmUserAgent,
                    // Affichage instantané des tuiles (pas d'animation
                    // de fondu : comportement sobre, choix assumé).
                    tileDisplay: const TileDisplay.instantaneous(),
                  ),

                  // CERCLES : pastille bleue "vous êtes ici".
                  // Un Cercle en mètres autour de la position GPS
                  // (rayon 100 m ≈ imprécision urbaine typique).
                  if (_positionUtilisateur != null)
                    CircleLayer(
                      circles: <CircleMarker>[
                        CircleMarker(
                          point: _positionUtilisateur!,
                          radius: 100,
                          useRadiusInMeter: true,
                          color: Colors.blue.withValues(alpha: 0.25),
                          borderColor: Colors.blue,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),

                  // MARQUEURS : une épingle par parking du provider.
                  // La liste est régénérée à chaque notifyListeners :
                  // après refresh, les badges changent de couleur.
                  MarkerLayer(
                    markers: construireMarqueurs(
                      provider.parkings,
                      onTap: _ouvrirDetail,
                    ),
                  ),
                ],
              ),

              // ---------------------------------------------------------
              // CALQUE 2 : bandeau d'erreur du provider (try/catch réseau)
              // ---------------------------------------------------------
              if (provider.erreur != null)
                Positioned(
                  top: 8,
                  left: 16,
                  right: 16,
                  child: Card(
                    color: Colors.red.shade100,
                    child: ListTile(
                      leading: const Icon(Icons.wifi_off),
                      title: Text(provider.erreur!),
                    ),
                  ),
                ),

              // ---------------------------------------------------------
              // CALQUE 3 : spinner de chargement (isLoading du provider)
              // ---------------------------------------------------------
              if (provider.isLoading)
                const Center(
                  child: CircularProgressIndicator(),
                ),
            ],
          ),

          // Deux FAB (boutons flottants) : ME localiser + RAFRAÎCHIR.
          // POURQUOI « Me localiser » ? (appris du test physique) : la
          // lecture GPS échoue souvent au 1er essai (fix satellite lente
          // en intérieur) ; sans bouton, il fallait relancer l'app !
          // L'utilisateur peut maintenant relancer lui-même le Future.
          floatingActionButton: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // FAB secondaire : recentre la carte sur ma position.
              FloatingActionButton(
                heroTag: 'fab-localiser',
                onPressed: _localisationEnCours
                    ? null
                    : () => _chargerPositionUtilisateur(manuel: true),
                tooltip: 'Me localiser',
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                child: const Icon(Icons.my_location),
              ),
              const SizedBox(width: 12),
              // FAB principal : relance le Future du provider
              // (vrai appel HTTP + fallback, voir ApiService).
              FloatingActionButton(
                heroTag: 'fab-rafraichir',
                onPressed: provider.isLoading
                    ? null // bouton grisé pendant un chargement en cours
                    : () => context.read<ParkingProvider>().refreshParkings(),
                tooltip: 'Rafraîchir les disponibilités',
                child: const Icon(Icons.refresh),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Petite légende fixe sous l'AppBar : décode les couleurs des marqueurs
/// ET avertit, le cas échéant, que les données viennent du repli simulé.
class _LegendeCouleurs extends StatelessWidget {
  /// Vrai quand le provider sert les mocks (API d'Angers injoignable).
  final bool simule;

  const _LegendeCouleurs({this.simule = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Row(
        children: <Widget>[
          _puce(Colors.green, '> 50 %'),
          _puce(Colors.yellow, '20-50 %'),
          _puce(Colors.red, '< 20 %'),
          // Pastille d'honnêteté : mode dégradé assumé à l'écran.
          // `Flexible` : si l'écran est étroit, le texte se truncate
          // proprement au lieu de faire déborder le `Row` (les fameux
          // pixels jaunes "RenderFlex overflowed", ennemis n°1 du
          // responsive — cf. cours mise en page).
          if (simule)
            Flexible(
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'API indisponible : données simulées',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Échantillon couleur + libellé (factorisation de la légende).
  Widget _puce(Color couleur, String texte) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: couleur,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(texte, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
