/// Module : constantes.dart
///
/// Constantes globales de l'application (aucune valeur "magique"
/// enfouie dans les widgets, cf. cours sur la factorisation).
library;

// ---------------------------------------------------------------------------
// Carte OpenStreetMap
// ---------------------------------------------------------------------------

/// Modèle d'URL des tuiles OSM.
///
/// POURQUOI flutter_map / OSM plutôt que Google Maps ? (oral)
///  - Gratuit ET sans clé API : pas de compte Google Cloud, pas de
///    facturation à la requête, rien à secret-iser dans le code.
///  - Données ouvertes (ODbL) : conforme à l'esprit "données ouvertes"
///    du projet (ville d'Angers).
///  - {z}/{x}/{y} : convention universelle des tuiles web
///    (zoom, colonne, ligne).
const String osmTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// User-Agent demandé par la politique d'usage des tuiles OSM :
/// chaque app doit s'identifier (voir https://tile.openstreetmap.org).
const String osmUserAgent = 'projet_final_devmobile/1.0 (cours-dev-mobile)';

/// Centre de la carte : Angers, Maine-et-Loire, France.
///
/// POURQUOI ces coordonnées ? Parce que c'est LE sujet du projet :
/// les parkings mockés sont tous dans la métropole angevine
/// (voir mock_parkings.dart et ses tests de bornage GPS).
/// Ce point (47.4784 N, -0.5632 O) couvre à la fois le centre-ville
/// (Ralliement) et le nord (Saint-Serge / Belle-Beille).
const double carteCentreLatitude = 47.4784;
const double carteCentreLongitude = -0.5632;

/// Niveau de zoom 13 ≈ une ville moyenne visible d'un bord à l'autre.
const double carteZoomInitial = 13.0;

// ---------------------------------------------------------------------------
// API officielle d'Angers (hors service aujourd'hui : erreur 404)
// ---------------------------------------------------------------------------

/// Endpoint officiel des parkings angevins.
///
/// SOURCE UNIQUE : seul [ApiService] l'utilise (cf. service_api.dart).
/// Si la ville change d'URL, ce fichier est le SEUL à modifier
/// (factorisation : une vérité => un endroit).
const String angersApiUrl = 'https://api.angers.fr/api/v1/parkings';

/// Délai maximal à attendre une réponse réseau.
///
/// POURQUOI un timeout ? (oral) Sans lui, un serveur qui répond
/// très lentement (ou une connexion en demi-teinte) laisserait l'app
/// « coincée en chargement » indéfiniment. Au bout de ce délai,
/// l'appel est ANNULÉ et le fallback mock prend le relais :
/// l'utilisateur obtient toujours une réponse, jamais un sablier.
const Duration reseauDelaiMaximal = Duration(seconds: 5);

// ---------------------------------------------------------------------------
// Géolocalisation
// ---------------------------------------------------------------------------

/// Au-delà de ce délai, on considère que le GPS ne répond pas :
/// la carte s'affiche quand même, sans pastille utilisateur.
///
/// VALEUR FIXÉE SUR LE TERRAIN (test physique, Android 16 sans
/// Google Play Services) : sans Google, le positionnement Wi-Fi est
/// indisponible => seul le GPS satellite travaille, et une « première
/// fix » en intérieur dépasse 5 s. 10 s reste poli pour la batterie
/// tout en laissant une vraie chance d'obtenir une position ; l'utilisateur
/// peut en plus relancer manuellement via le bouton « Me localiser ».
const Duration gpsTimeLimite = Duration(seconds: 10);

/// Délai accordé quand l'utilisateur CLIQUE sur « Me localiser » :
/// une demande explicite justifie d'attendre plus (30 s) qu'une
/// simple ouverture d'app (10 s). C'est un choix produit : le
/// contexte de la demande définit le budget de temps.
const Duration gpsTimeLimiteManuel = Duration(seconds: 30);
