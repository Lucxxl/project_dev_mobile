📱 Explication Détaillée du Projet Parking Angers

🎯 **But de l'Application**

L'objectif est de créer une application mobile Flutter qui permet aux utilisateurs :
- ✅ **Visualiser en temps réel** la disponibilité des parkings à Angers
- ✅ **Trouver le parking le plus proche** via calcul de distance GPS
- ✅ **Accéder aux informations détaillées** (tarifs, équipements handicapés, couvert, vélo)
- ✅ **Fonctionner hors-ligne** grâce au cache local

C'est un projet en **binôme**, évalué sur la qualité du code, l'IHM et l'utilisation d'API [1].

---

🛠️ **Technologies & APIs Utilisées**

| Composant | Technologie | Justification |
|-----------|-------------|---------------|
| **Carte interactive** | OpenStreetMap (`flutter_map`) | Pas de clé API requise, gratuit [4] |
| **Calcul distance** | OSRM (Open Source Routing Machine) | Calcul optimisé du trajet entre GPS utilisateur & parkings [1] |
| **Géolocalisation** | `geolocator` (API Flutter) | Permissions GPS pour déterminer position utilisateur |
| **Base locale** | SQLite ou Hive | Mode hors-ligne requis par la spécification du projet [1] |
| **Appel API HTTP** | `package:http` + `async/await` | Pour appeler l'API Angers et OSRM de façon asynchrone [2] |

**⚠️ Contrainte importante :** L'API Ville d'Angers actuelle retourne une erreur 404. Solution : 
- Option A : Simuler des données (mock data) pendant le développement
- Option B : Utiliser un dataset similaire sur une autre ville

---

📚 **Notions de Cours Mobilisées**

1. **Programmation Asynchrone [source id="2"]**
Les concepts fondamentaux que tu dois maîtriser pour l'oral :

| Concept | Rôle dans ton projet | Référence cours |
|---------|---------------------|-----------------|
| `Future` | Promesse de données à venir (résultat API) | "Un Future est une promesse" [2] |
| `async/await` | Appeler l'API sans figer l'interface | Code plus lisible vs `then/catchError` [2] |
| `try/catch` | Gestion des erreurs API (404, timeout) | Intercepte les erreurs et prévient l'utilisateur [2] |

**Question potentiel du prof :** *Pourquoi utiliser async/await plutôt que then() ?*  
**Réponse attendue :** Code qui se lit de haut en bas, meilleure lisibilité, gestion plus simple des erreurs [2].

---

2. **Widgets & Layouts [source id="3"]**
Pour structurer l'interface des cartes parking :

| Widget | Usage dans ton projet | Référence cours |
|--------|---------------------|-----------------|
| `Row` / `Column` | Disposition des informations (icône + texte) [3] | Pour afficher status, nom et places restantes |
| `Expanded` / `Flexible` | Adapter l'affichage à différents écrans [5] | Espace proportionnel pour portabilité |
| `ListView.builder` | Liste optimisée des 18 parkings [7] | Évite de tout charger en mémoire |

**Question potentiel :** *Comment adapter l'interface aux différentes tailles d'écran ?*  
**Réponse attendue :** Utilisation de `Expanded` et `Flexible` pour un espacement proportionnel [5].

---

3. **Navigation & Interaction [source id="7"][8]**
Pour la navigation entre pages :

| Concept | Usage dans ton projet | Référence cours |
|---------|---------------------|-----------------|
| `MaterialPageRoute` | Transition vers les détails du parking [7] | Animation adaptée à la plateforme |
| `showDialog` / `AlertDialog` | Boîtes de dialogue (confirmation favoris) [8] | Routes au-dessus de l'application actuelle [8] |
| `Navigator.push()` | Navigation entre Home et détails [7] | Utilise la même API que showDialog |

---

4. **Permissions & Sécurité [source id="1"]**
Dans `AndroidManifest.xml` :

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

**Question potentiel :** *Pourquoi ces permissions sont nécessaires ?*  
**Réponse attendue :** INTERNET pour les appels API, LOCATION pour le GPS et calcul de distance [1].

---

5. **Qualité du Code & Documentation [source id="1"]**
Critères d'évaluation :

| Critère | Ce que le prof vérifie | Tes explications à préparer |
|---------|-----------------------|----------------------------|
| **1000 lignes testées** | Tests unitaires + widget tests [1] | Comment tu testes les services API ? |
| **Code commenté** | Commentaires non comptabilisés [1] | Pourquoi ce package, cette architecture ? |
| **Architecture claire** | Classes/interfaces/modeles documentés [1] | Diagramme d'architecture à présenter |
| **Facteur de réplication** | Peu de copier-coller [1] | Utilise-t-on des fonctions réutilisables ? |
| **Portabilité interface** | Adaptation aux différents écrans [1] | Widgets Expanded/Flexible expliqués [5] |

---

🗺️ **Architecture Technique (Diagramme Mental)**

```
┌───────────────────────────────────────────────────────────┐
│                    Flutter Mobile App                      │
│                                                            │
│  ┌─────────────┐    ┌─────────────┐    ┌──────────────┐   │
│  │  API Service│    │ Local DB    │    │ OSRM Service │   │
│  │ (parkings)  │    │ (SQLite)    │    │ (distance)   │   │
│  └──────┬──────┘    └──────┬──────┘    └──────┬───────┘   │
│         │                  │                    │           │
│         ▼                  ▼                    ▼           │
│  ┌───────────────────────────────────────────────────┐     │
│  │              Provider / State Management          │     │
│  │            (ParkingProvider, LocationProvider)    │     │
│  └───────────────────────┬───────────────────────────┘     │
│                          ▼                                   │
│  ┌─────────────────────────────────────────────────────┐   │
│  │                    HomePage                         │   │
│  │  • Widget: Column/Row pour les cartes [3]          │   │
│  │  • ListView.builder optimisée [7]                  │   │
│  │  • Carte interactive (OSM) via flutter_map         │   │
│  │  • Marqueurs parkings + labels                      │   │
│  └─────────────────────────────────────────────────────┘   │
│                          ▼                                   │
│  ┌─────────────────────────────────────────────────────┐   │
│  │               ParkingDetailPage                      │   │
│  │  • Navigation via Navigator.push() [7]              │   │
│  │  • Boîte de dialogue confirmations [8]              │   │
│  └─────────────────────────────────────────────────────┘   │
└───────────────────────────────────────────────────────────┘
```

---

💬 **Questions d'Oral - Préparations**

| Question du Prof | Élément à expliquer | Réponse clé |
|------------------|-------------------|-------------|
| Pourquoi utiliser async/await ? | Service API [2] | Code plus lisible, pas de blocage UI |
| Comment éviter que l'UI se fige ? | FutureBuilder [2] | Opérations en arrière-plan |
| Pour quelle raison le cache local ? | Mode hors-ligne [1] | Fonctionne sans internet via SQLite |
| Pourquoi Expanded/Flexible ? | Portabilité écran [5] | Espacement proportionnel sur toutes tailles |
| Comment les tests sont structurés ? | Tests unitaires [1] | Coverage des services et widgets |

---

📋 **Structure de Projet à Présenter**

| Dossier | Contenu | Notion associée |
|---------|---------|-----------------|
| `lib/core/` | Constants, API client, theme | Bonnes pratiques, centralisation |
| `lib/models/` | ParkingModel, UserFavorites | Classes Dart, fromJson/toJson [6] |
| `lib/services/` | api_service.dart, local_db.dart | async/await, Future |
| `lib/providers/` | State management | Pattern de gestion d'état |
| `lib/pages/` | home_page.dart, details_page.dart | Widgets Column/Row, Navigation [3][7] |
| `lib/widgets/` | parkig_card_widget, etc. | Composants réutilisables |
| `test/` | Tests unitaires et widget tests | Critère d'évaluation [1] |

---

🎓 **En Résumé pour Ton Oral**

1. **Tu comprends l'asynchrone** (Future, async/await) [2]
2. **Tu maîtrises les widgets** (Row, Column, Expanded, Flexible) [3][5]
3. **Tu sais expliquer la navigation** (Navigator, showDialog) [7][8]
4. **Tu justifies chaque choix technique** (OSM gratuit, SQLite pour le hors-ligne)
5. **Tu peux dessiner l'architecture** et expliquer comment les services communiquent
