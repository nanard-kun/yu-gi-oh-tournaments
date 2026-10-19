# Yu-Gi-Oh! Tournaments

Application Flutter de gestion de tournois et de duels Yu-Gi-Oh!. Elle réunit
la création de tournois, le suivi de matchs amicaux, un compteur de points de
vie partagé et des ressources de jeu, dont les banlists par format.

## Fonctionnalités

### Matchs et tournois

- Création et gestion de tournois.
- Formats, rounds, brackets et classements.
- Gestion des matchs amicaux.
- Gestion des joueurs, de leurs decks et des résultats.
- Statistiques, classement Elo et tableau de bord.
- Import et export des données.

### Compteur de points de vie

- Deux joueurs personnalisables, avec 8 000 PV au départ.
- Animation de défilement des PV et protection contre les valeurs négatives.
- Calculatrice manuelle : ajout, soustraction, `/2`, touches `00` et `000`.
- Calculateur de dégâts attaque/défense, appliqué au bon joueur.
- Calculs rapides par joueur : valeurs fixes, division/multiplication par deux
  et bascule ajout/soustraction.
- Annulation de la dernière modification et historique chronologique sous
  forme de tableau par joueur.
- Gestion des manches : victoire, nul, abandon, score global et pastilles de
  résultats.
- Historique de match séparé par manche, conservé jusqu'à la réinitialisation
  des résultats.
- Dé animé, pièce animée et chronomètre unique partagé par toute l'application.
- Mode portrait face-à-face optionnel : joueur 2 en haut, joueur 1 en bas et
  tourné à 180 degrés.

### Informations et banlists

- Banlists GOAT, Edison et REDU.
- Catégories : cartes interdites, limitées et semi-limitées.
- Tri des cartes par type : monstres normaux, à effet, rituels, fusion,
  synchro, Xyz, magie et piège.
- Bascule entre liste textuelle et galerie d'images.
- Miniatures `small` pour les listes et aperçu zoomable `large` au clic.

### Personnalisation

- Thème clair ou sombre.
- Réglage de l'opacité et de la couleur des surfaces.
- Réglage de la couleur du texte et des couleurs associées aux deux joueurs.
- Sélecteur de couleurs personnalisé : ruche, RGB et code hexadécimal.
- Fonds d'écran importables et cadrage visuel spécifique au paysage.
- Les fenêtres modales restent opaques pour préserver leur lisibilité.

## Prérequis

- [Flutter](https://docs.flutter.dev/get-started/install) compatible avec le
  SDK Dart défini dans `pubspec.yaml`.
- Un environnement de compilation configuré pour la plateforme cible
  (Android, Windows, iOS, Linux ou macOS).

Vérifiez l'installation :

```powershell
flutter doctor
```

## Installation et lancement

```powershell
git clone https://github.com/<votre-compte>/yu-gi-oh-tournaments.git
Set-Location yu-gi-oh-tournaments
flutter pub get
flutter run
```

Pour choisir une cible :

```powershell
flutter devices
flutter run -d <device-id>
```

## Qualité et tests

```powershell
dart format lib test
dart analyze
flutter test
```

## Organisation du projet

```text
lib/
  models/       Modèles métier
  providers/    État applicatif et préférences
  screens/      Écrans et parcours utilisateur
  services/     Logique métier, persistance et chronomètre
  widgets/      Composants réutilisables
assets/
  background/   Fonds d'écran intégrés
  banlist/      Images de banlists par format et catégorie
  life_points/  Ressources du compteur de points de vie
test/           Tests Flutter
```

## Assets de banlist

Les cartes de banlist sont organisées par époque, niveau de restriction et
type de carte. Chaque carte existe en version `small` pour les listes et
`large` pour l'aperçu.

```text
assets/banlist/<epoque>/<restriction>/<type>/small/
assets/banlist/<epoque>/<restriction>/<type>/large/
```

Les dossiers d'assets doivent être déclarés dans `pubspec.yaml` ; Flutter
n'inclut pas automatiquement les sous-dossiers d'un dossier déclaré.

## Contribution

1. Créez une branche : `git switch -c feature/ma-fonctionnalite`
2. Implémentez et testez la modification.
3. Exécutez le formatage, l'analyse et les tests.
4. Commitez avec un message descriptif.
5. Poussez la branche puis ouvrez une pull request.

## Licence

Projet privé — aucune licence de redistribution n'est définie.
