/// Tests unitaires de [ApiService] (logique réseau + fallback).
///
/// COMMENT TESTER DU RÉSEAU SANS RÉSEAU ? (point pédagogique clé)
///  On injecte le `MockClient` de `package:http/testing.dart` (livré
///  AVEC le package http, aucune dépendance mockito nécessaire) :
///  il permet de fabriquer à la demande des réponses 200, 404, des
///  timeouts ou des exceptions « câble débranché ».
///
///  POURQUOI c'est important ? Un bon test unitaire doit être :
///   - RAPIDE   (pas d'aller-retour internet),
///   - DÉTERMINISTE (les mêmes causes produisent les mêmes effets),
///   - COMPLET  (on force des erreurs qu'on ne peut pas provoquer
///     volontairement sur un vrai serveur : panne, latence 30 s...).
///
/// Les 4 cas couverts (exigences du sujet) :
///   1. Succès API (200 + JSON)      => liste parsée, pas de repli.
///   2. Échec API (404)              => les 18 parkings mockés.
///   3. Timeout (serveur trop lent)  => les 18 parkings mockés.
///   4. Câble coupé (ClientException)=> les 18 parkings mockés.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:projet_final_devmobile/core/mock_parkings.dart';
import 'package:projet_final_devmobile/core/service_api.dart';

/// Fabrique un client factice répondant [code] avec [corps].
MockClient clientRepondant(int code, [String corps = '']) {
  return MockClient((_) async => http.Response(
        corps,
        code,
        headers: <String, String>{'content-type': 'application/json'},
      ));
}

/// Fabrique un client factice qui LEVE une exception (panne réseau).
MockClient clientPanneReseau() {
  return MockClient((_) async => throw http.ClientException('Câble coupé !'));
}

void main() {
  group('ApiService.fetchParkings - succès API', () {
    test('200 + liste JSON => modèles parsés, aucun repli', () async {
      // On renvoie le JSON de 2 parkings, exactement ce que produirait
      // la ville d'Angers (contrat validé par api_service_test.dart).
      final List<Map<String, dynamic>> corpsApi = generateMockParkings()
          .take(2)
          .map((p) => p.toJson())
          .toList();

      final ApiService api = ApiService(
        client: clientRepondant(200, json.encode(corpsApi)),
      );

      final resultats = await api.fetchParkings();

      expect(resultats, hasLength(2));
      expect(resultats.first.nom, 'Parc des Expositions');
      expect(api.dernierAppelEtaitRepli, isFalse,
          reason: 'Des données officielles arrivent : '
              'aucune raison de prévenir l\'UI d\'un mode dégradé.');
    });

    test('liste emballée dans { "parkings": [...] } est acceptée', () async {
      // Tolérance de forme : plusieurs portails open data emmaillotent
      // la liste dans un objet. Le parseur doit survivre aux deux.
      final Map<String, dynamic> emballe = <String, dynamic>{
        'parkings':
            generateMockParkings().take(3).map((p) => p.toJson()).toList(),
      };

      final ApiService api =
          ApiService(client: clientRepondant(200, json.encode(emballe)));

      expect(await api.fetchParkings(), hasLength(3));
    });

    test('200 + JSON invalide => repli sur les mocks (pas de crash)',
        () async {
      // Le serveur renvoie 200 mais un corps corrompu : FormatException
      // interceptée par le catch => repli. La promesse « toujours des
      // données » est respectée même face à l'imprévu.
      final ApiService api =
          ApiService(client: clientRepondant(200, 'ceci n\'est pas du JSON'));

      expect(await api.fetchParkings(), hasLength(18));
      expect(api.dernierAppelEtaitRepli, isTrue);
    });
  });

  group('ApiService.fetchParkings - échecs et repli', () {
    test('Erreur 404 (le cas actuel d\'Angers) => les 18 parkings mockés',
        () async {
      final ApiService api = ApiService(client: clientRepondant(404));

      final resultats = await api.fetchParkings();

      expect(resultats, hasLength(18));
      expect(resultats.map((p) => p.id), generateMockParkings().map((p) => p.id));
      expect(api.dernierAppelEtaitRepli, isTrue);
    });

    test('Erreur 500 (serveur en panne) => repli également', () async {
      final ApiService api = ApiService(client: clientRepondant(500));

      expect(await api.fetchParkings(), hasLength(18));
      expect(api.dernierAppelEtaitRepli, isTrue);
    });

    test('Serveur trop lent => TimeoutException => repli mock', () async {
      // Client qui met 200 ms à répondre alors qu'on n'accorde que
      // 20 ms : la TimeoutException déclenche le plan B.
      // (En prod, le délai réel est reseauDelaiMaximal = 5 s.)
      final MockClient clientLent = MockClient(
        (_) => Future<http.Response>.delayed(
          const Duration(milliseconds: 200),
          () => http.Response('[]', 200),
        ),
      );

      final ApiService api = ApiService(
        client: clientLent,
        timeout: const Duration(milliseconds: 20),
      );

      expect(await api.fetchParkings(), hasLength(18));
      expect(api.dernierAppelEtaitRepli, isTrue);
    });

    test('Connexion coupée (ClientException) => repli mock', () async {
      final ApiService api = ApiService(client: clientPanneReseau());

      expect(await api.fetchParkings(), hasLength(18));
      expect(api.dernierAppelEtaitRepli, isTrue);
    });

    test('Après un repli, un nouvel appel réussi efface le drapeau',
        () async {
      // Le drapeau décrit le DERNIER appel, pas l\'historique :
      // si l\'API revient à la vie, l\'UI arrête de signaler le mode
      // dégradé dès le premier succès.
      final MockClient client = clientRepondant(404);
      final ApiService api = ApiService(client: client);

      await api.fetchParkings();
      expect(api.dernierAppelEtaitRepli, isTrue);

      final ApiService apiRetablie =
          ApiService(client: clientRepondant(200, '[]'));
      await apiRetablie.fetchParkings();
      expect(apiRetablie.dernierAppelEtaitRepli, isFalse);
    });
  });
}
