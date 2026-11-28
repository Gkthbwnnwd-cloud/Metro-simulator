# Architecture

Mis à jour à l'étape : **prototype 1A, version « grande vue »** (28/11/2026).

## Vue d'ensemble

```
Safari (iPhone) ──► page web (web/shell.html)  ── menus HTML accessibles (VoiceOver, Zoom, texte agrandi)
                         │  voix (speechSynthesis), sauvegarde et réglages (localStorage)
                         │  messages JSON (docs/contrats/pont_web.md)
                         ▼
                    jeu Godot 4.7 (canvas, rendu Compatibilité)
                         game/main.gd ── reçoit les ordres, pas fixe 60 Hz, sauvegarde auto
                           ├─ core/SessionConduite   simulation pure (testable sans affichage)
                           │    ├─ physics/  TrainDynamics, Manipulateur, Portes, EvaluationArret
                           │    ├─ signaling/ControleVitesse
                           │    └─ core/GestionArrets (approche, guidage, notation, temps d'arrêt)
                           ├─ world/Monde            tunnels et stations générés par code, par morceaux
                           ├─ audio/AudioDirector    sons synthétisés, mixage selon vitesse et effort
                           ├─ ui/driving/EcranConduite  bandeau fin, manipulateur compact, petits boutons, loupe, vue dégagée
                           └─ accessibility/         Voix (file à priorités), Conseiller (bouton Aide)
```

## Principes

1. **Simulation séparée de l'affichage.** `SessionConduite` et ses composants sont des
   `RefCounted` sans nœud. L'écran, le monde et le son lisent leur état.
2. **Piloté par les données.** `data/lines/M1.json` (ligne), `data/rolling_stock/MP89CC.json`
   (rame), `data/trajets.json` (trajets jouables).
3. **Repérage par PK.** Tout est placé par distance le long de l'axe de la ligne.
   Le trajet utilise une coordonnée `r` (mètres parcourus depuis le départ).
4. **Une seule voix à la fois**, par priorité (sécurité > guidage > PCC > annonces).
5. **Aucun piège** : erreurs expliquées puis reprise immédiate ; sauvegarde toutes les 5 s
   et à la mise en pause ; doigt levé = neutre ; contrôle de vitesse toujours actif.

## Autoloads

| Nom | Fichier | Rôle |
|---|---|---|
| `WebBridge` | `core/web_bridge.gd` | dialogue avec la page web, sauvegarde |
| `Voix` | `accessibility/guide_vocal.gd` | synthèse vocale + sous-titres |
| `Reglages` | `core/reglages.gd` | réglages du joueur |

## Contrats d'interface

`docs/contrats/` : `donnees_ligne.md`, `pont_web.md`, `audio.md`, `monde.md`.

## Équipe d'agents

Le chef de projet (directeur technique) rédige les contrats, coordonne et intègre.
Chaque agent travaille dans ses dossiers, livre son travail testé et un rapport.

| Agent | Dossiers | Statut 1A |
|---|---|---|
| Architecte (chef de projet) | `core/`, `game/`, `project.godot`, CI | squelette, simulation, intégration |
| Accessibilité et ergonomie | `accessibility/`, `ui/`, `web/`, `ACCESSIBILITE.md` | charte, voix, menus, écran de conduite |
| Données et géographie | `tools/data_pipeline/`, `data/lines/` | ligne 1 depuis OSM / IDFM |
| Environnement 3D | `world/`, `trains/` | tunnels, stations, cabine |
| Physique et conduite | `physics/` | dynamique, portes, arrêts |
| Signalisation | `signaling/` | contrôle de vitesse (cantons : étape 2) |
| Audio | `audio/`, `tools/audio_synth/` | sons de synthèse, directeur audio |
| Tests et qualité | `tests/`, `BUGS.md` | tests automatiques, CI |
| Voyageurs, Matériel roulant détaillé, Interface de jeu | — | étapes suivantes |

## Aides à la conduite (prototype 1A)

- **Mode simple** : Avancer / Freiner tenus. Limiteur de vitesse qui coupe la traction sous la
  limite et freine doucement avant une limitation plus basse.
- **Contrôle de vitesse** (tous modes) : alerte à +3 km/h, freinage d'urgence à +10 km/h.
- **Guidage d'arrêt** : annonce de la station à 250 m, décompte vocal 100 / 50 / 20 / 10 / 5 m,
  bips de plus en plus rapides, note de précision.

## Essais automatiques dans le navigateur

Le jeu envoie à la page une **télémétrie** (`{"type":"telemetrie", r, vitesse_kmh, distance_repere, …}`,
4 fois par seconde), gardée dans `window.MetroTelemetrie`. Un script Playwright peut ainsi
conduire le vrai jeu exporté (iPhone 13 simulé) et prendre des captures.

## Rendu « grande vue »

- La 3D est rendue **dans la fenêtre principale, en pleine résolution** (densité de pixels
  de l'iPhone comprise, `allow_hidpi`) ; l'interface est dessinée par-dessus et couvre moins de
  15 % de l'écran (`ui/driving/disposition_conduite.gd`, testé).
- Shader commun avec **textures réelles** générées par code (`tools/textures/`, mipmaps,
  filtrage anisotrope), éclairage calculé : tunnel noir, cône des phares, lampes de tunnel,
  stations éclairées, brouillard de poussière (voir `docs/contrats/rendu.md`).
- **Qualité graphique** (`world/environment/qualite.gd`) : Économie / Normale / Belle / Automatique.
- Monde : voie sur pneus détaillée (`world/voie/`), équipements de tunnel (`world/tunnel/`),
  signaux de sortie de station (`world/signaux/`), décors, mobilier et voyageurs immobiles
  (`world/station/`), caméra de cabine réaliste (`trains/`).

## Publication

`.github/workflows/web.yml` : tests Python → installation de Godot → import → tests Godot
→ essai de lancement → export web → publication sur la branche `gh-pages` (GitHub Pages).
