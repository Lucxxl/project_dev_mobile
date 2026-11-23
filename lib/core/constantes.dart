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
///    du projet (Métropole de Nantes).
///  - {z}/{x}/{y} : convention universelle des tuiles web
///    (zoom, colonne, ligne).
const String osmTileUrlTemplate =
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// User-Agent demandé par la politique d'usage des tuiles OSM :
/// chaque app doit s'identifier (voir https://tile.openstreetmap.org).
const String osmUserAgent = 'projet_final_devmobile/1.0 (cours-dev-mobile)';

/// Centre de la carte : Nantes, Loire-Atlantique, France.
///
/// POURQUOI ces coordonnées ? Parce que c'est LE sujet du projet : les
/// parkings affichés sont ceux de l'hyper-centre nantais, là où
/// l'Open Data de Nantes Métropole installe des compteurs.
/// Ce point (place Royale, 47.2174 N / 1.5543 O) couvre d'un seul coup
/// d'œil Graslin, Commerce, Gare sud et Chantenay côté Loire.
/// À la campagne le GPS du téléphone reste mondial : seule la DONNÉE
/// est nantaise (le test physique à La Poissonnière le prouve).
const double carteCentreLatitude = 47.2174;
const double carteCentreLongitude = -1.5543;

/// Niveau de zoom 13 ≈ une ville moyenne visible d'un bord à l'autre.
const double carteZoomInitial = 13.0;

// ---------------------------------------------------------------------------
// API officielle « Open Data Nantes » (Nantes Métropole, plate-forme ODS)
// ---------------------------------------------------------------------------

/// Endpoint des disponibilités temps réel des parkings publics de Nantes,
/// sur l'API « Explore » v2.1 (la v1 `api/records/1.0` est dépréciée).
///
/// SOURCE UNIQUE : seul [ApiService] l'utilise (cf. service_api.dart).
/// Si la Métropole change d'URL, ce fichier est le SEUL à modifier
/// (factorisation : une vérité => un endroit).
///
/// POURQUOI `?limit=100` ? L'API pagne par défaut à 10 enregistrements.
/// Le jeu compte 27 parkings : 100 est une marge confortable qui évite
/// de gérer la pagination pour 3 pages (on en reparle le jour où le jeu
/// dépassera 100 lignes, et le commentaire le dit plutôt que de le
/// laisser descobert).
const String nantesApiUrl =
    'https://data.nantesmetropole.fr/api/explore/v2.1/catalog/datasets/'
    '244400404_parkings-publics-nantes-disponibilites/records?limit=100';

/// Délai maximal à attendre une réponse réseau.
///
/// POURQUOI un timeout ? (oral) Sans lui, un serveur qui répond
/// très lentement (ou une connexion en demi-teinte) laisserait l'app
/// « coincée en chargement » indéfiniment. Au bout de ce délai l'appel
/// est ANNULÉ : c'est le cache local SQLite qui prend le relais, puis
/// le bandeau d'erreur si le cache est vide lui aussi. L'utilisateur
/// obtient toujours une réponse, jamais un sablier.
const Duration reseauDelaiMaximal = Duration(seconds: 8);

// ---------------------------------------------------------------------------
// Fraîcheur de la donnée & cache local
// ---------------------------------------------------------------------------

/// Au-delà de ce délai, une disponibilité n'est plus « en temps réel ».
///
/// POURQUOI 15 minutes ? C'est la règle d'exploitation du jeu de données
/// nantais, lue dans ses métadonnées : au-delà, le compteur n'est plus
/// garanti vivant. Plutôt que de cacher l'information, l'app la marque
/// à l'écran (voir [ParkingModel.estDonneeFraiche]) : honnêteté de
/// l'info plutôt que faux vert rassurant.
const Duration fraicheurDonneeMaximale = Duration(minutes: 15);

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
