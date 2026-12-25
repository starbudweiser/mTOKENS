# mTOKENS, guide utilisateur

Version 1.0.5 · macOS 14 ou plus (Apple Silicon) · DESKTOP MAC TOOLKIT

mTOKENS montre dans la barre de menus ce qu'il reste de tes quotas et crédits d'IA. Les captures de ce guide affichent des valeurs d'exemple.

## Installer

1. Télécharge `mTOKENS.zip` depuis la [dernière version](https://github.com/starbudweiser/mTOKENS/releases/latest).
2. Décompresse-le et glisse l'appli dans Applications.
3. Ouvre-la. macOS demande l'autorisation d'envoyer des notifications, qui sert aux alertes.

L'appli n'a pas d'icône dans le Dock. Elle suit la langue du Mac (français, anglais, espagnol ou italien ; anglais sinon).

## Brancher les comptes

| Service | Ce qu'il faut |
| --- | --- |
| Claude | Être connecté dans Claude Code (commande `claude`). Si son jeton a expiré ou manque, mTOKENS lit la page d'usage de claude.ai. |
| Antigravity | Rien à faire. La section n'apparaît que si sa connexion est lisible. |
| ElevenLabs | Une clé API : Réglages, Crédits, « Modifier la clé ». Elle est rangée dans le Trousseau. mTOKENS lit aussi `ELEVENLABS_API_KEY` dans `~/.config/elevenlabs/.env`. |
| Google IA, HeyGen, Higgsfield, Un.tablo, Jev | Te connecter une fois sur le site : Réglages, Crédits, « Ouvrir » ou « Se connecter ». |

Si [wCLAUDE](https://github.com/starbudweiser/wCLAUDE) est installé, la page s'ouvre dans wCLAUDE et les comptes qui y sont connectés servent aux lectures. Sinon, mTOKENS ouvre sa propre fenêtre : identifie-toi, puis clique sur « Terminé ». La session reste enregistrée pour la suite.

![Réglages, page Crédits](img/credits-fr.png)

## La barre de menus

L'icône montre jusqu'à trois fenêtres de quota, les plus consommées. Chacune a la lettre du service, un anneau coloré et le pourcentage. La lettre dans l'anneau indique la durée : `s` pour la fenêtre courte, `w` pour la semaine.

- Un clic ouvre le panneau. Un second clic, ou un clic ailleurs, le referme.
- Un clic droit ouvre le menu : À propos, Réglages, Rechercher les mises à jour, Quitter.

## Lire le panneau

![Le panneau](img/panel-fr.png)

La phrase du haut désigne la fenêtre de quota la plus en difficulté, ou confirme que tout va bien. Les deux boutons actualisent les chiffres et ouvrent les réglages.

Sur une fenêtre de quota, la barre montre la part consommée et le trait montre où tu en serais à rythme régulier.

| Couleur | Sens |
| --- | --- |
| Vert | Tu es au niveau du repère ou en dessous. |
| Orange | Tu le dépasses, jusqu'à une fois et demie. |
| Rouge | Plus d'une fois et demie le repère, ou plus de 90 % consommés. |

Sur une ligne de crédits avec une barre (ElevenLabs, HeyGen, Higgsfield), la barre montre ce qui reste. Elle devient orange sous 25 %, rouge sous 10 % ou quand l'autonomie estimée passe sous le nombre de jours choisi. L'autonomie (`~12 j`) s'affiche après au moins six heures de baisse observée, calculée sur les sept derniers jours.

Google IA, Un.tablo et Jev n'ont pas de total, donc pas de barre. Le montant passe à l'orange sous 100 crédits, ou sous 5 $ pour Jev.

Dans la colonne de droite :

- une heure, un jour ou une date : remise à zéro du quota, ou moment de la dernière lecture du solde ;
- « à connecter » : la session du site a expiré ;
- « illisible » : le solde n'a encore jamais été lu.

## Actualisation

Les quotas sont relus toutes les 10 minutes et au réveil du Mac. Les soldes web sont relus au plus une fois par heure. Le bouton d'actualisation du panneau et « Actualiser les soldes » forcent une lecture.

## La carte de bureau

![La carte de bureau](img/card-fr.png)

Active « Afficher la carte de bureau » dans Réglages, Général. Elle reprend la fenêtre la plus chargée et les compteurs qui ont une barre. Fais-la glisser où tu veux, sa place est retenue. « Garder la carte au premier plan » la place devant les autres fenêtres. Un clic droit dessus permet d'actualiser les soldes, d'ouvrir les réglages ou de quitter. Tant que la carte est affichée, l'icône de la barre de menus se réduit à un anneau.

## Réglages

### Général

![Réglages, page Général](img/general-fr.png)

Ouverture à la connexion, intervalle d'actualisation (5, 10, 15, 30 ou 60 minutes), carte de bureau, installation automatique des mises à jour, recherche manuelle et À propos.

### Apparence

![Réglages, page Apparence](img/look-fr.png)

Thème sombre, clair ou automatique, police très lisible (Atkinson Hyperlegible Next), taille du texte et taille de l'interface. Quand une fenêtre de mTOKENS est active, ⌥ + et ⌥ − changent la taille de l'interface, ⌥ 0 revient à 100 %.

### Heures de travail

![Réglages, page Heures de travail](img/hours-fr.png)

Avec « Répartir le quota sur les heures de travail », le repère avance selon les jours et les heures choisis (du lundi au vendredi, de 9 h à 19 h au départ). En dehors de ces heures, il suit de nouveau l'horloge.

### Alertes

![Réglages, page Alertes](img/alerts-fr.png)

- Consommation : une fenêtre atteint 50, 70, 80 (au départ) ou 90 %.
- Hors rythme : plus d'une fois et demie le repère. Très hors rythme : plus de trois fois. Ces deux alertes attendent que le repère et la consommation aient atteint 10 %.
- Solde bas : pour les crédits avec une barre, sous 10 % ou sous 1, 3 (au départ), 7 ou 14 jours d'autonomie.

Chaque alerte de quota est envoyée une fois par fenêtre et redevient possible après la remise à zéro.

## Données

- Les jetons de Claude Code et d'Antigravity sont lus dans le Trousseau, sans être renouvelés ni copiés.
- mTOKENS ne voit ni tes mots de passe ni ce que tu saisis sur les sites.
- Les réglages et les derniers soldes sont dans `~/Library/Application Support/mTOKENS/config.json`.

## En cas de problème

| Ce que tu vois | Que faire |
| --- | --- |
| « Connexion à refaire : Réglages, Crédits, Claude » | Ouvre Claude depuis la page Crédits et connecte-toi. |
| « Connexion expirée : ouvre l'appli du fournisseur » | Relance Claude Code ou Antigravity et connecte-toi. |
| « à connecter » sur un solde | Réglages, Crédits, « Se connecter ». |
| Un solde reste « illisible » | Vérifie que la page s'affiche une fois connecté. Si elle a changé de présentation, il faut attendre une mise à jour. |
| La section Antigravity est absente | Sa connexion n'est pas lisible : ouvre Antigravity. |
