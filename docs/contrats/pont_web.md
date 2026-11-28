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

## Côté jeu : `window.MetroGame.command(json)` (créé par `core/web_bridge.gd`)

- `{"type":"demarrer","trajet":"<id>","reglages":{...}}`
- `{"type":"reprendre_sauvegarde","reglages":{...}}`
- `{"type":"pause"}` / `{"type":"continuer"}`
- `{"type":"reglages","reglages":{...}}` (application immédiate)
- `{"type":"recommencer"}`
- `{"type":"quitter_vers_menu"}`
- `{"type":"fin_parole","id":12}`
- `{"type":"visibilite","visible":false}` (page cachée → pause + sauvegarde)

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
  "volume_reperes": 1.0
}
```

`mode_commande` ∈ {"complet", "simple"} ; `taille_texte` ∈ {"grand", "tres_grand"} ;
`notation` ∈ {"indulgente", "stricte"} ;
`taille_interface` ∈ {"tres_petite", "petite", "moyenne", "grande"} (taille de l'écran de conduite) ;
`transparence_panneaux` ∈ {"opaque", "legere", "moyenne", "forte"} ;
`qualite_graphique` ∈ {"auto", "economie", "normal", "beau"} ;
`taille_menus` ∈ {"petite", "normale", "grande", "tres_grande"} (taille du texte des menus HTML) ;
`taille_texte` est conservé pour compatibilité (ancien réglage) ;
`lecture_menus` ∈ {"non", "annonce", "toucher_pour_lire"}.
Les curseurs vont de 0.5 à 2.0, sauf les volumes.

Volumes par couche sonore (section « Voix et son ») : `volume_moteurs`, `volume_roulement`,
`volume_ambiance`, `volume_voix`, `volume_reperes` vont de 0.0 à 1.5 par pas de 0.25
(1.0 = normal, affiché « 100 % »). Le jeu les reçoit avec la commande `reglages`
(`AudioDirector.regler_volumes`). `volume_voix` règle aussi la voix de la page
(speechSynthesis : `utterance.volume = min(1, volume_voix)`). Anciens réglages sans ces
clés : elles prennent la valeur 1.0.

## Trajets du prototype 1A

- `vincennes_saint_mande` : Château de Vincennes → Bérault → Saint-Mandé (sens 2).
- `saint_mande_vincennes` : Saint-Mandé → Bérault → Château de Vincennes (sens 1).

## Hors navigateur (ordinateur, tests)

`core/web_bridge.gd` détecte l'absence de navigateur : les réglages et la sauvegarde
vont dans `user://`, la voix utilise `DisplayServer.tts_speak` (ou un simple journal
en mode sans affichage), et un menu de secours Godot démarre le trajet.
