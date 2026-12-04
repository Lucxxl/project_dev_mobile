/// Formatage des DONNÉES pour l'affichage (dates, horodatages).
/// POURQUOI un fichier séparé (plutôt que des `Text('${...}')` éparpillés) ?
///  - "Formatage" = présentation pure, sans logique métier ni Flutter :
///    la même règle (« 20/11 à 18:03 ») sert au bandeau de la carte,
///    à la fiche détail, sans jamais être réécrite.
///  - `intl` n'est pas une dépendance du projet : on n'appelle
///    `DateFormat` de personne, on fabrique le patron (2 lignes de Dart au lieu d'1 dépendance de plus).
library;

/// Formatte une date en « 20/11 à 18:03 » (jours/mois et heure du téléphone, sur 2 chiffres).
/// `null` s'affiche « ? » : la valeur est souvent absente (horodatage
/// fourni par personne), et le point d'interrogation reste HONNÊTE.
String formatteHorodatage(DateTime? date) {
  if (date == null) return '?';
  return '${_deuxChiffres(date.day)}/${_deuxChiffres(date.month)} '
      'à ${_deuxChiffres(date.hour)}:${_deuxChiffres(date.minute)}';
}

/// "5" -> "05" : le formatage ISO court évite que « 3/7 à 9:5 » saute aux yeux à côté de « 20/11 à 18:03 ».
String _deuxChiffres(int valeur) =>
    valeur.toString().padLeft(2, '0');
