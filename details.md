# 📱 Explication Détaillée du Projet Parking Nantes

## 🎯 But de l'Application

L'objectif est de créer une application mobile Flutter qui permet aux utilisateurs :
- ✅ **Visualiser sur une carte interactive** les 27 parkings publics de Nantes en temps réel (Open Data Nantes Métropole)
- ✅ **Connaître la disponibilité réelle** : places libres, taux d'occupation, statut officiel (ouvert, fermé, abonnés uniquement, compteur hors service)
- ✅ **Se localiser** en un geste (Bouton « Me localiser ») et ouvrir la fiche détaillée de chaque parking
- ✅ **Fonctionner hors-ligne** grâce au cache local SQLite (architecture *cache-first*, données datées à l'écran)
- ✅ **Ne jamais mentir** : un compteur muet affiche « ? » et non un faux « 0 places » ; une information que le flux ne publie pas (tarif, PMR…) n'est pas modélisée du tout

L'application est en **consultation uniquement** (pas de compte utilisateur, pas d'édition) : toute la valeur est dans la restitution fidèle de la donnée publique.

Projet évalué sur la qualité du code, l'IHM et l'utilisation d'API.

---

## 🛠️ Technologies & APIs Utilisées

| Composant | Technologie | Justification |
|-----------|-------------|---------------|
| **Carte interactive** | OpenStreetMap (`flutter_map` + `latlong2`) | Pas de clé API requise, gratuit, tuiles OpenStreetMap |
| **Flux de données** | API Opendatasoft v2.1 — Nantes Métropole (27 parkings) | Donnée officielle temps réel, JSON documenté, **fonctionne réellement** |
| **Géolocalisation** | `geolocator` | Position GPS de l'utilisateur pour se recentrer sur la carte |
| **Base locale** | SQLite (`sqflite` + `path`) | Mode hors-ligne : écriture transactionnelle atomique, relue au démarrage |
| **Appel API HTTP** | `package:http` + `async/await` | Appel asynchrone avec délai de 8 s, sans figer l'interface |
| **Gestion d'état** | `provider` (`ChangeNotifier`) | Le `ParkingProvider` est la source de vérité unique observée par les pages |

### 📡 Le flux de données (choix crucial)

L'API initialement prévue (Ville d'Angers) renvoyait une **erreur 404** : le projet a été bâti sur un dataset équivalent et **fonctionnel**, les parkings publics de Nantes Métropole :

```
https://data.nantesmetropole.fr/api/explore/v2.1/catalog/datasets/
  244400404_parkings-publics-nantes-disponibilites/records?limit=100
```

Réponse réelle : enveloppe `{"total_count": 27, "results": [...]}` avec des champs préfixés `grp_*` (nom, coordonnées, places disponibles, total, statut d'exploitation, seuil « complet », horodatage de mesure).

**Conséquence de conception (principe d'honnêteté)** : le modèle `ParkingModel` ne déclare **que les champs fournis par le flux**. Tarif, caractère couvert, accès PMR, local vélo → absents du flux, donc **absents du code** : la fiche garde le silence plutôt que d'afficher une ligne vide ou une valeur inventée.

### Statuts officiels affichés à l'écran

| Code du flux | Signification | Affichage |
|---|---|---|
| 1 | Ouvert | Badge vert + chiffre coloré selon le taux d'occupation |
| 2 | Fermé | Badge gris « Fermé », **chiffre masqué** (un parking fermé n'a pas de places « libres ») |
| 5 | Ouvert aux seuls abonnés | Badge dédié, chiffre conservé |
| 0 | Comptage hors service / inconnu | Badge « **?** » : le 0 du flux est un **mutisme**, pas un parking plein |

Règle métier « COMPLET » : places disponibles ≤ `seuil_complet` (fourni par l'éditeur) → affichage « Complet ».
Règle de fraîcheur : donnée plus vieille de **15 minutes** → avertissement « donnée peut-être obsolète ».

---

## 📚 Notions de Cours Mobilisées

### 1. Programmation asynchrone

| Concept | Rôle dans le projet |
|---------|---------------------|
| `Future` | Promesse du résultat de l'appel API et de la lecture SQLite |
| `async/await` | Chaînage lisible : HTTP → délai (`Future.timeout`, 8 s) → parsing → cache → `notifyListeners()` |
| `try/catch` | Erreurs typées et **traduites** : `FormatException` (JSON invalide), `TimeoutException`, `ClientException` (réseau) → bandeaux d'avertissement à l'écran, jamais de plantage |

**Question potentielle du prof :** *Pourquoi `async/await` plutôt que `then()` ?*
**Réponse attendue :** code qui se lit de haut en bas, `try/catch` unique pour toute la chaîne, plus facile à tester.

### 2. Widgets & Layouts

| Widget | Usage dans le projet |
|--------|---------------------|
| `Row` / `Column` | Cartes-parkings de la fiche : badge de statut + nom + places |
| `Expanded` / `Flexible` | Jauge d'occupation et lignes s'adaptant à toutes les largeurs d'écran |
| `ListView` (dans un `DraggableScrollableSheet`) | Feuille de liste des parkings au-dessus de la carte |
| `CustomPaint` / `Container` | Pastilles des marqueurs (badge texte « 132 », « ? ») + épingles colorées |
| `LinearProgressIndicator` | Jauge d'occupation — affichée **seulement quand elle a le droit d'exister** (jamais en comptage HS) |

**Question potentielle :** *Comment adapter l'interface aux différentes tailles d'écran ?*
**Réponse attendue :** `Expanded`/`Flexible` pour l'espacement proportionnel ; aucune largeur fixe dans les mises en page.

### 3. Navigation & Interaction

| Concept | Usage dans le projet |
|---------|---------------------|
| `MaterialPageRoute` + `Navigator.push` | Tap sur une pastille de la carte → fiche de détail du parking |
| `Consumer` / `context.watch` | Les pages se reconstruisent automatiquement quand le provider notifie |
| FAB | « Me localiser » (GPS) en temps normal, « Rafraîchir » quand les données sont anciennes |

### 4. Permissions & Sécurité

Dans `AndroidManifest.xml` :

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

**Question potentielle :** *Pourquoi ces permissions ?*
**Réponse attendue :** INTERNET pour le flux Open Data et les tuiles OSM ; les deux LOCATION (précise + approximative) pour le FAB « Me localiser ». Le `LocationService` est **défensif** : il renvoie `LatLng?` ou `null` (refus utilisateur, GPS désactivé) et ne lève jamais d'exception — l'app reste utilisable sans position.

### 5. Qualité du Code & Documentation

| Critère | Ce qui est réellement livré |
|---------|----------------------------|
| **Tests** | **69 tests / 69 réussis** (~2 s) : 34 unitaires, 16 d'intégration, 19 de widgets — 1 596 lignes de tests pour 2 148 lignes d'application |
| **Analyse statique** | `dart analyze lib test` : **0 issue** (lint officiel `flutter_lints`) |
| **Code commenté** | Commentaires « POURQUOI » systématiques sur chaque classe et chaque règle métier |
| **Architecture claire** | 13 fichiers `lib/` découpés en couches : core / models / services / providers / pages / widgets / utils |
| **Portabilité** | Widget tests rendus sur plusieurs largeurs ; testé sur téléphone Android 16 **sans Google Play Services** |
| **Documentation remise** | Rapport final (10 p.) + guide développeur (4 p.) en PDF |

**Question potentielle :** *Comment testes-tu le service API sans réseau ?*
**Réponse attendue :** `MockClient` (`http/testing`) avec le vrai JSON ODS capturé en direct : 404, 500, câble débranché, serveur muet (timeout), fiches sans id/GPS sautées sans planter. Et le provider est testé avec un `CacheLocal` **injecté** (interface), jamais SQLite réel.

---

## 🗺️ Architecture Technique

```
┌────────────────────────────────────────────────────────────────┐
│                     Flutter Mobile App                          │
│                                                                 │
│   ApiService              CacheLocal (interface)     Location    │
│   (http + timeout 8 s     impl. SQLite : batch       Service    │
│    + parsing grp_*)        atomique + date «sauvegarde»(défensif)│
│         │                        │                     │        │
│         └────────────┬───────────┴─────────────────────┘        │
│                      ▼                                          │
│              ParkingProvider (ChangeNotifier)                   │
│        stratégie CACHE-FIRST : cache d'abord, réseau ensuite,   │
│     datation de la sauvegarde, erreurs typées en bandeaux UI    │
│                      │ notifyListeners()                        │
│         ┌────────────┴────────────┐                             │
│         ▼                         ▼                             │
│      HomePage               ParkingDetailPage                   │
│  • flutter_map + tuiles    • statut officiel + jauge            │
│    OSM + 27 pastilles      • dernière mesure datée              │
│  • légende, bandeaux       • coordonnées GPS                    │
│    rouge/ambre datés     • uniquement ce que le flux publie     │
└────────────────────────────────────────────────────────────────┘
```

**Le parcours cache-first (à savoir raconter) :**
1. Démarrage → lecture SQLite instantanée → la carte s'affiche **immédiatement**, même avion activé ;
2. En parallèle, appel réseau → si succès, `replaceAll` du cache + carte rafraîchie ;
3. Si échec réseau → bandeau rouge « API injoignable — données en cache » + bandeau ambre « données en cache **du 04/12 à 11:29** » (colonne technique `sauvegarde` en ms UTC, `SELECT MAX(sauvegarde)` côté SQL).

Validé sur l'appareil réel : mode avion + redémarrage à froid → les 27 parkings sont toujours là.

---

## 💬 Questions d'Oral — Préparations

| Question du prof | Élément à expliquer | Réponse clé |
|------------------|-------------------|-------------|
| Pourquoi le cache local ? | Mode hors-ligne | SQLite relu au démarrage : l'app fonctionne sans réseau, avec la date de sauvegarde affichée honnêtement |
| Pourquoi `0 places` n'est jamais affiché bêtement ? | Statut 0 du flux | C'est un compteur **hors service** : afficher « 0 » ferait croire à un parking plein → badge « ? » |
| Pourquoi aucune ligne « tarif » dans la fiche ? | Principe d'honnêteté | Le flux ne publie pas de tarif → le champ n'existe pas dans le modèle ; on ne peut pas afficher ce qu'on ne reçoit pas |
| Pourquoi `provider` plutôt que `setState` ? | Gestion d'état | La logique (API + cache + statuts) vit dans une source de vérité unique, testable sans interface ; les pages ne font qu'écouter |
| Pourquoi SQLite plutôt que Hive ? | Persistance relationnelle | Écriture **transactionnelle atomique** (`batch`), requête `MAX()` côté SQL pour dater la sauvegarde |
| Comment éviter que l'UI se fige ? | `async/await` + `Future.timeout` | Appels suspendus hors du thread UI + délai de 8 s qui transforme un serveur muet en erreur gérée |
| Comment les tests sont-ils structurés ? | Pyramide de tests | Unitaires (modèle, statuts, API sur MockClient) → intégration (SQLite en mémoire, provider avec faux cache) → widgets (fiche, accueil, pastilles) |
| Que se passe-t-il si le JSON change de format ? | Robustesse du parsing | Champs lus défensivement (`?.toString() ?? ''`), `FormatException` typée remontée en bandeau ; fiches sans id/GPS sautées sans planter |

---

## 📋 Structure de Projet (13 fichiers, 2 148 lignes dans `lib/`)

| Dossier / fichier | Contenu | Notion associée |
|---------|---------|-----------------|
| `lib/main.dart` | `ChangeNotifierProvider` + `MaterialApp` | Composition, injection |
| `lib/core/constantes.dart` | URL ODS, délais (8 s, 15 min, GPS), centre/zoom carte | Centralisation des valeurs « magiques » |
| `lib/core/service_api.dart` | `ApiService` : HTTP + timeout + mapping `grp_*` | `async/await`, `Future`, erreurs typées |
| `lib/core/location_service.dart` | GPS défensif (`LatLng?`), ne lève jamais | Gestion du refus utilisateur |
| `lib/models/parking_model.dart` | Modèle typé + règles (statuts, COMPLET, fraîcheur) + `toJson`/`fromJson` symétriques | Classes Dart, sérialisation round-trip |
| `lib/models/parking_status.dart` | Énuméré `NiveauDispo` + fonction unique couleur/niveau | Énumérations, fonction partagée carte↔badge |
| `lib/providers/parking_provider.dart` | Orchestrateur **cache-first** | State management (`ChangeNotifier`) |
| `lib/services/local_db.dart` | Interface `CacheLocal` + impl. SQLite (batch atomique) | Interface/implémentation → testabilité |
| `lib/pages/home_page.dart` | Carte, légende, bandeaux datés, FAB | Widgets, `Consumer` |
| `lib/pages/parking_detail_page.dart` | Fiche épurée : statut, jauge, mesure datée, GPS | `MaterialPageRoute`, portabilité |
| `lib/widgets/parking_map_marker_widget.dart` | Fabrique de `Marker` + pastille tappable | Composants réutilisables, callback |
| `lib/widgets/status_indicator_widget.dart` | Badge de statut réutilisé | Réplication faible (critère « facteur de copier-coller ») |
| `lib/utils/parking_formatter.dart` | `formatteHorodatage` (« 04/12 à 11:29 ») | Un seul format date pour tout le projet |
| `test/` (8 fichiers, 1 596 lignes) | 69 tests + fixture `flux_nantes.dart` (vrai JSON capturé) | Critère d'évaluation |

---

## 🎓 En Résumé pour l'Oral

1. **Asynchrone maîtrisé** : `Future` / `async/await` / `try/catch` / `Future.timeout`, avec erreurs typées jusqu'à l'écran
2. **Widgets justifiés** : `Expanded`/`Flexible` pour la portabilité, pastilles maison sur `flutter_map`, `Consumer` pour la réactivité
3. **Architecture en couches** : ApiService / CacheLocal (interface) / Provider / pages — chaque couche testée séparément
4. **Choix techniques défendables** : OSM sans clé API, SQLite transactionnel, API officielle de Nantes Métropole (le flux d'Angers étant mort), `provider` minimaliste
5. **Fil conducteur : l'honnêteté de la donnée** — statut 0 → « ? », fermé → chiffre masqué, champ absent du flux → jamais inventé, cache → daté à l'écran
6. **Preuves chiffrées** : 69 tests / 69 verts, `dart analyze` 0 issue, validée sur téléphone réel (Xiaomi, Android 16, sans Play Services), scénario mode avion rejoué intégralement
