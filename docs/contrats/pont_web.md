# Contrat : pont entre la page web (menus HTML) et le jeu Godot

Les **menus** sont en HTML (`web/`) pour rester compatibles avec VoiceOver, le Zoom
et le texte agrandi. La **conduite** est dans Godot (canvas plein écran).
Les deux parties dialoguent par messages JSON (chaînes de caractères).

## Côté page : `window.MetroShell` (défini dans `web/shell.js`)

| Fonction | Rôle |
|---|---|
| `speak(json)` | Dit un texte. `json` = `{"id": 12, "texte": "...", "debit": 1.0, "interrompre": true}`. À la fin (ou en cas d'échec), la page envoie `{"type":"fin_parole","id":12}` au jeu. |
| `cancelSpeech()` | Coupe la voix en cours. |
| `fromGame(json)` | Événement envoyé par le jeu (liste ci-dessous). |
| `loadSave()` | Renvoie la sauvegarde (chaîne JSON) ou `""`. |
| `writeSave(json)` | Écrit la sauvegarde (localStorage, synchrone). |
| `clearSave()` | Efface la sauvegarde. |
| `getSettings()` | Renvoie les réglages (chaîne JSON). |

Événements du jeu vers la page (`fromGame`) :

- `{"type":"pret"}` : moteur chargé, en attente d'un ordre.
- `{"type":"demande_pause"}` : le joueur a touché « Pause » → la page affiche le menu Pause.
- `{"type":"trajet_termine","resume":{...}}` : fin du trajet → la page affiche le bilan.
- `{"type":"etat","en_partie":true}` : état courant (pour le bouton « Reprendre »).
- `{"type":"telemetrie", ...}` : état de conduite, 4 fois par seconde (voir plus bas).

## Côté jeu : `window.MetroGame.command(json)` (créé par `core/web_bridge.gd`)

- `{"type":"demarrer","trajet":"<id>","reglages":{...}}` (ancien format, toujours accepté)
- `{"type":"demarrer","trajet":"nation_place_italie","station_depart":"bercy","heure_s":28800,"meteo":"pluie","reglages":{...}}`
  (menu de départ, voir plus bas ; chaque champ ajouté est facultatif)
- `{"type":"reprendre_sauvegarde","reglages":{...}}`
- `{"type":"pause"}` / `{"type":"continuer"}`
- `{"type":"reglages","reglages":{...}}` (application immédiate)
- `{"type":"recommencer"}`
- `{"type":"quitter_vers_menu"}`
- `{"type":"fin_parole","id":12}`
- `{"type":"test_son"}` : le moteur du jeu joue le son « test_son » (bouton « Tester le son »).
- `{"type":"visibilite","visible":false}` (page cachée → pause + sauvegarde)
- `{"type":"conduite","action":"<action>", ...}` : commandes de la couche VoiceOver (ci-dessous)

## Couche « VoiceOver pendant la conduite » (`web/src/conduite_vo.js`)

Affiché « **Désactiver VoiceOver pendant la conduite** » (Oui par défaut ; Oui ⇔
`voiceover_conduite` faux et `source_voix` ≠ "voiceover", `MetroStockage.voiceOverCoupe`).
Désactivé, pendant la partie : `#ui` passe `aria-hidden` + `inert`, le canvas reste
`aria-hidden`, aucun focus automatique, zones d'annonce vidées, titre inchangé ; seule la voix
du jeu parle (`MetroShell.silenceVoiceOver`). Une page ne peut pas couper VoiceOver lui-même :
le joueur le coupe par triple clic (dit dans l'aide du réglage).

Réglage `voiceover_conduite` (défaut `false`). Sur `true`, pendant la partie, la page pose
par-dessus le canvas des éléments HTML invisibles à l'œil (opacité 0) mais lus par VoiceOver :
un curseur vertical (`<input type="range">`, rôle ARIA `slider`, `aria-valuetext` « Traction 2 »,
« Neutre », « Freinage 1 »…) et des boutons. Le canvas reste alors `aria-hidden`. Sur `false`,
rien ne change : la couche est cachée et le canvas reçoit les touchers.

Commandes envoyées au jeu (`game/commandes_externes.gd`, appelé par `game/main.gd`) :

| Commande | Effet dans le jeu |
|---|---|
| `{"type":"conduite","action":"cran","valeur":v}` | `session.placer_cran(...)` (ignoré si la session est bloquée) |
| `"portes"` / `"urgence"` / `"klaxon"` | `commande_portes()` / `urgence_manuelle()` / `klaxon()` |
| `"aide"` / `"repeter"` | conseil du `Conseiller` dit à voix haute / `Voix.repeter()` |
| `"phares"` | bascule phares forts / normaux |
| `"bien_recu"` | acquitte l'erreur affichée, sinon répond à la radio (« Bien reçu ») |
| `"camera"` | change de vue si le monde le permet, sinon le dit |
| `"pause"` | comme le bouton Pause : le jeu répond `demande_pause` |
| `"demander_aiguille"` / `"confirmer_aiguille"` | bouton jaune : `BranchementTerminus.bouton_aiguille()` / `confirmer_aiguille()` |
| `"sortir"` | carré rouge : `EcranConduite.sortir()` (conditions de `ReglesCommandes.raison_sortie`) |

**Cran logique** `valeur` : entier de −4 à 4, indépendant de l'écran de conduite.
`0` = neutre ; `1..4` = traction (4 = la plus forte) ; `−1..−4` = freinage (−4 = le plus fort).
L'urgence n'est pas un cran logique (action `urgence`) ; si le manipulateur est sur Urgence,
la télémétrie donne `cran` = `cran_min` et `cran_libelle` = « Urgence ».
Une valeur au-delà des crans de la rame est ramenée au cran le plus proche (une rame à 3 crans
de traction ferait de 4 Traction 3). Correspondance avec `Manipulateur.CRANS` par le code
du cran (`T4` ↔ 4, `N` ↔ 0, `F2` ↔ −2).

## Télémétrie (`{"type":"telemetrie"}`, jeu → page, gardée dans `window.MetroTelemetrie`)

`r` (m), `vitesse_kmh`, `distance_repere` (m), `portes` (état), `arret` (booléen), `erreur`
(code ou `""`), `zone`, et pour la couche VoiceOver : `cran` (cran logique), `cran_libelle`,
`cran_min` / `cran_max` (bornes réelles de la rame), `limite_kmh`, `station` (prochain arrêt),
`urgence`, `en_pause`. La couche lit l'état à la demande (bouton « État du train ») et annonce
seule les erreurs et le freinage d'urgence (zone `aria-live="assertive"`) **seulement si
`source_voix` = "voiceover"** ; sinon la voix du jeu les dit déjà (aucun texte deux fois).

## Réglages (clé → valeur par défaut)

```json
{
  "main": "droite",
  "mode_commande": "complet",
  "luminosite_tunnel": 1.0,
  "puissance_phares": 1.0,
  "contour_trains": false,
  "formes_signaux": true,
  "debit_voix": 1.0,
  "taille_texte": "grand",
  "taille_interface": "petite",
  "transparence_panneaux": "legere",
  "sous_titres": false,
  "qualite_graphique": "auto",
  "taille_menus": "normale",
  "notation": "indulgente",
  "lecture_menus": "annonce",
  "economie_batterie": false,
  "secousses_camera": true,
  "volume_moteurs": 1.0,
  "volume_roulement": 1.0,
  "volume_ambiance": 1.0,
  "volume_voix": 1.0,
  "volume_reperes": 1.0,
  "voiceover_conduite": false,
  "manette_style": "simulateur",
  "baisser_sons_voix": true,
  "source_voix": "jeu",
  "volume_joints": 1.0,
  "volume_courbes": 1.0,
  "volume_vent": 1.0,
  "volume_freins": 1.0,
  "volume_rames_croisees": 1.0,
  "difficulte": "facile",
  "danger_voie": "facile"
}
```

`mode_commande` ∈ {"complet", "simple"} ; `taille_texte` ∈ {"grand", "tres_grand"} ;
`notation` ∈ {"indulgente", "stricte"} (plus affiché : réglé par `difficulte`) ;
`difficulte` ∈ {"facile", "realiste"} (Réglages → Conduite, « Difficulté ») : Facile = notation
indulgente + `danger_voie` facile, Réaliste = notation stricte + `danger_voie` réaliste. Anciens
réglages sans la clé : déduite (réaliste si notation stricte ou danger réaliste), rien réécrit ;
`main` n'est plus affiché (manette toujours à gauche), la clé reste ;
`taille_interface` ∈ {"tres_petite", "petite", "moyenne", "grande"} (taille de l'écran de conduite) ;
`transparence_panneaux` ∈ {"opaque", "legere", "moyenne", "forte"} ;
`qualite_graphique` ∈ {"auto", "economie", "normal", "beau"} ;
`taille_menus` ∈ {"petite", "normale", "grande", "tres_grande"} (taille du texte des menus HTML) ;
`taille_texte` est conservé pour compatibilité (ancien réglage) ;
`lecture_menus` ∈ {"non", "annonce", "toucher_pour_lire"} ;
`manette_style` ∈ {"simulateur", "grande"} (Réglages → Conduite, « Manette » : « Comme le simulateur »
ou « Grande manette », plus facile à toucher ; anciens réglages sans la clé : "simulateur").
Les curseurs vont de 0.5 à 2.0, sauf les volumes.

Volumes par couche sonore (section « Voix et son ») : `volume_moteurs`, `volume_roulement`,
`volume_ambiance`, `volume_voix`, `volume_reperes`, et depuis le 04/12/2026 `volume_joints`,
`volume_courbes`, `volume_vent`, `volume_freins`, `volume_rames_croisees` vont de 0.0 à 1.5 par pas de 0.25
(1.0 = normal, affiché « 100 % »). Le jeu les reçoit avec la commande `reglages`
(`AudioDirector.regler_volumes`). `volume_voix` règle aussi la voix de la page
(speechSynthesis : `utterance.volume = min(1, volume_voix)`). Anciens réglages sans ces
clés : elles prennent la valeur 1.0.

Section « Accessibilité » : `voiceover_conduite` (couche VoiceOver ci-dessus) et
`source_voix` ∈ {"jeu", "voiceover", "aucune"} (une seule voix pendant la conduite : « Voix du jeu »,
« VoiceOver » : le jeu se tait, ses messages vont dans la zone aria-live #annonce (en partie :
#annonce-conduite, hors de #ui caché), et la page signale la
fin au jeu après une durée estimée ; « Aucune » : sous-titres seulement ; anciens réglages : "jeu").

`baisser_sons_voix` (vrai : le son du jeu baisse pendant que la voix parle ;
`game/main.gd` relie `Voix.parole_active` à `AudioDirector.baisser_pour_voix` seulement si vrai).

## Crédits

Réglages → « Crédits » (dernier bouton, jamais pendant la conduite) : texte simple tiré de
`CREDITS.md` par `tools/web/generer_credits.py` → `web/src/credits.json`, inclus dans la page
par `tools/web/assembler_shell.py` (`window.MetroCreditsDonnees`).

## Menu de départ (`web/src/menus_depart.js`)

« Conduire » → choix de la ligne (`choix_ligne` : Ligne 6 Nation ⇄ Place d'Italie, puis Ligne 1
prototype, puis « Même départ que la dernière fois » si un départ est mémorisé). Ligne 6 : sens
(`depart_sens`), station de départ (`depart_station`, dans l'ordre du sens, sans le terminus
d'arrivée), heure (`depart_heure`), météo (`depart_meteo`), résumé (`depart_resume`,
« Départ de Bercy vers Place d'Italie, 8 h, pluie ») et « Commencer ». Chaque écran a Retour et
est lu à voix haute. Le dernier choix est gardé dans `localStorage` (`metro_dernier_depart`).
Ligne 1 : écran `conduire` (trajets du prototype, ancien format de `demarrer`).
Les noms des stations viennent de `data/trajets.json` et `data/lines/M6.json`
(`window.MetroDepartDonnees`, inclus par `tools/web/assembler_shell.py`).

Champs ajoutés à `demarrer` :

| Champ | Valeur |
|---|---|
| `station_depart` | id d'une station du trajet (pas le terminus d'arrivée) : les arrêts commencent là (`Trajet.creer(..., station_depart)`) |
| `heure_s` | heure du jeu au départ, en secondes depuis minuit (0 à 86399) : « Maintenant » = heure de l'iPhone ; 6 h = 21600, 8 h = 28800, 12 h = 43200, 18 h = 64800, 22 h = 79200, 1 h = 3600 |
| `meteo` | `"soleil"`, `"nuageux"`, `"pluie"` ou `"neige"` ; « Selon la saison » est résolu par la page (temps habituel du mois) |

Côté jeu (`game/main.gd`) : la session reçoit `heure_jeu_s` (avance avec le temps de jeu) et
`meteo` ; si le monde a `regler_meteo(heure_s, meteo)`, elle est appelée au départ. Sans ces
champs, rien ne change. `recommencer` et « Rejouer » (bilan) gardent la même station, heure et
météo. La sauvegarde garde `station_depart`, `heure_jeu_s` et `meteo` pour la reprise.

## Trajets du prototype 1A

- `vincennes_saint_mande` : Château de Vincennes → Bérault → Saint-Mandé (sens 2).
- `saint_mande_vincennes` : Saint-Mandé → Bérault → Château de Vincennes (sens 1).
- Ligne 6 : `nation_denfert_rochereau` et `denfert_rochereau_nation` (14 stations), plus les trajets courts `nation_place_italie` et `place_italie_nation` (10 stations), menu de départ ci-dessus.

## Hors navigateur (ordinateur, tests)

`core/web_bridge.gd` détecte l'absence de navigateur : les réglages et la sauvegarde
vont dans `user://`, la voix utilise `DisplayServer.tts_speak` (ou un simple journal
en mode sans affichage), et un menu de secours Godot démarre le trajet.
