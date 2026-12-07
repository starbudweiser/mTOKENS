# mTOKENS — architecture proposée (à valider avant tout code)

Version personnelle de gnibu/tokens-on-track, en Swift, design **Socle standard** (sombre / sable).
Fournisseurs : **Claude Code** et **Antigravity (Gemini)**. Icône de barre : anneaux colorés.

## Modules (Swift Package, macOS 14+, SwiftUI + AppKit)

| Module | Rôle |
|---|---|
| `Providers/Claude` | Lit le jeton OAuth de Claude Code dans le Trousseau (`Claude Code-credentials`), appelle `api.anthropic.com/api/oauth/usage` (fenêtres `five_hour`, `seven_day`, reset `resets_at`). Aucun jeton copié ailleurs. |
| `Providers/Antigravity` | **À valider par un test** : lecture du quota via le serveur de langage local d'Antigravity (tant que l'appli tourne) ou via son fichier d'état dans `~/.gemini/antigravity`. Si rien de fiable, fournisseur affiché « indisponible » sans bloquer Claude. |
| `Pace` | Cible de dépense régulière par fenêtre, ratio utilisé/cible, état vert / orange (≤ 1,5×) / rouge (> 1,5× ou > 90 %). Heures de travail optionnelles. |
| `Store` | Rafraîchissement toutes les 10 min (réglable), historique minimal, état par fenêtre. |
| `MenuBar` | Anneaux colorés des fenêtres les plus chargées, ouverture du menu sous l'icône (`socleShow`, jamais `statusItem.menu`). |
| `Panel` | Menu déroulant (maquette), Socle standard. |
| `Alerts` | Notifications : seuil de %, « hors rythme » (1,5×), « très hors rythme » (3×), une fois par fenêtre, réarmées au reset. |
| `Settings` | Général (ouverture à la connexion, intervalle), Fournisseurs, Heures de travail, Alertes, Apparence (thème, police très lisible, taille du texte, taille de l'interface), À propos. |
| `Updater` | Mise à jour automatique (modèle mBACKUP), 4 langues (fr, en, es, it). |

## Deux types de compteurs (extensible dès la v1)

Un protocole `Provider` renvoie une liste de `Meter` :
- `QuotaWindow` : % consommé d'une fenêtre qui se réinitialise (Claude, Antigravity), avec cible de rythme.
- `CreditBalance` : solde restant en devise ou en unités, dépense moyenne par jour, **date d'épuisement estimée**, seuil d'alerte « solde bas » (état rouge sous N jours ou sous un montant).

Ajouter une plateforme = un fichier qui se déclare dans le registre, sans toucher au reste. Clés API saisies dans les réglages et gardées dans le Trousseau (jamais en clair).

Plateformes de crédits demandées, par faisabilité (à confirmer par un test chacune avant de promettre) :

| Niveau | Plateforme | Méthode envisagée |
|---|---|---|
| A, API de solde probable | ElevenLabs | abonnement : caractères utilisés / limite, date de renouvellement (clé déjà dans `~/.config/elevenlabs/.env`) |
| A | HeyGen | quota restant par clé API |
| B, à étudier | Higgsfield, Un.tablo, Jev | chercher une API ou un point d'accès de solde ; sinon niveau C |
| C, portail web sans API connue | Google Flow | crédits IA Google visibles seulement dans l'interface : lecture de la page avec une session connectée (fenêtre web intégrée) ou saisie manuelle du solde |

Règle : une plateforme du niveau C ne bloque rien ; elle s'affiche « solde saisi à la main » avec la date de dernière mise à jour.

## Flux

Minuteur → chaque fournisseur récupère ses fenêtres (en parallèle, erreurs isolées) → `Pace` calcule états → `Store` publie → `MenuBar` + `Panel` + `Alerts` réagissent.

## Données et sécurité

Jetons de Claude Code lus en lecture seule ; seules les clés API saisies pour les plateformes de crédits sont écrites dans le Trousseau de l'appli, aucun envoi hors des API des fournisseurs. Préférences dans `UserDefaults`. Bundle id `com.starbudweiser.mTOKENS` (dev : `….dev`).

## Hors périmètre (volontairement)

Livrés dans la v1 : Claude Code et Antigravity seulement, mais le socle `Meter` / registre est prêt pour les crédits. Plateformes de crédits, Codex, carte de bureau, comptes multiples : ajoutés ensuite, un par un.

## Point à risque

Antigravity n'a pas d'API de quota publique connue : un test (spike) sur ta machine décide de la méthode avant de construire le reste.
