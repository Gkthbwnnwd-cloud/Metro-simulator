# Conventions du projet

## Général
- Moteur : Godot 4 (version fixée dans `tools/godot_version.txt`), rendu **Compatibilité**
  (obligatoire pour la version web / Safari).
- Commentaires et documentation **en français**. Noms de code : français ou anglais
  simples, en `snake_case` ; classes en `PascalCase` ; constantes en `MAJUSCULES`.
- GDScript **typé** (`var v: float`, `func f(x: int) -> bool`).
- Fichiers courts : **300 lignes maximum**. Au-delà, découper.
- Un dossier par module : `core`, `data`, `world`, `trains`, `physics`, `signaling`,
  `audio`, `passengers`, `ui`, `accessibility`, `web`, `tests`, `tools`.
- La **simulation** (physique, portes, vitesse, conseils) est faite de classes
  `RefCounted` sans nœud, testables sans affichage. Les nœuds 3D et l'interface
  ne font que **lire** l'état de la simulation et lui envoyer des commandes.
- Les modules communiquent par les signaux de l'autoload `EventBus` ou par les
  interfaces décrites dans `docs/contrats/`.

## Tests
- Lanceur maison sans dépendance : `godot --headless -s tests/run_tests.gd`.
- Un fichier `tests/unit/test_<sujet>.gd` par sujet, `extends "res://tests/test_case.gd"`,
  méthodes `test_*`, assertions `verifier(cond, message)`, `verifier_egal(a, b, msg)`,
  `verifier_proche(a, b, tolerance, msg)`.
- Outils Python : `python3 -m pytest tools/` (ou `python3 tools/<module>/test_*.py`).

## Git
- Messages de commit en français, à l'impératif, clairs.
- Aucun fichier généré lourd hors `audio/sons/` et `data/lines/` ; caches dans `data/raw/` (ignoré).

## Propriété intellectuelle
- Aucun logo, police, pictogramme ou son officiel RATP / IDFM.
- Toute ressource ajoutée est listée dans `CREDITS.md` (source + licence).
- Toute donnée est listée dans `DATA_SOURCES.md` (source + licence).
