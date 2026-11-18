/// Point d'entrée de l'application "Parking Angers".
///
/// RÔLE DE CE FICHIER (à expliquer à l'oral) :
///  main() se contente de DEUX choses :
///   1. Créer le [ParkingProvider] (source de vérité des données) via
///      le paquet `provider` : il est injecté EN DESSOUS de toute
///      l'arborescence widget => n'importe quel widget y accède par
///      `context.read/watch<ParkingProvider>()`.
///   2. Démarrer le [MaterialApp] sur la [HomePage] (la carte).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'pages/home_page.dart';
import 'providers/parking_provider.dart';

void main() {
  runApp(
    // ChangeNotifierProvider : construit le provider UNIQUEMENT à la
    // première utilisation et écoute ses notifyListeners() pour
    // rebuild les Consumer abonnés (voir home_page.dart).
    ChangeNotifierProvider<ParkingProvider>(
      create: (_) => ParkingProvider(),
      child: const ParkingAngersApp(),
    ),
  );
}

/// Racine Material de l'application.
/// `const` : widget sans état interne, jamais reconstruit pour rien.
class ParkingAngersApp extends StatelessWidget {
  const ParkingAngersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Parking Angers',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Couleur primaire "signalétique parking" (panneau bleu-blanc).
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const HomePage(), /// Page par défaut
    );
  }
}
