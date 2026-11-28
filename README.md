# Métro de Paris – Simulateur

Simulateur de conduite de métro parisien en 3D, **accessible en priorité** :
il est conçu pour être joué au doigt sur iPhone, dans Safari, par un joueur très
malvoyant. Le jeu parle, tout est écrit en très gros, rien ne piège le joueur.
Voir [ACCESSIBILITE.md](ACCESSIBILITE.md).

Étape en cours : **prototype 1A** — ligne 1 vers 2010, rame MP89CC, trajet
Château de Vincennes → Bérault → Saint-Mandé (et retour).

## Jouer

- Sur iPhone : ouvrir **https://gkthbwnnwd-cloud.github.io/Metro-simulator/** dans Safari,
  puis « Partager » → « Sur l'écran d'accueil ».
- La version en ligne est republiée automatiquement à chaque nouvelle version
  (GitHub Actions : `.github/workflows/web.yml`).

## Lancer sur ordinateur

1. Installer **Godot 4.7.2** (version fixée dans `tools/godot_version.txt`).
2. Ouvrir le dossier du projet dans Godot, puis lancer (F5).
3. Sans menus web, le jeu démarre directement un trajet. Commandes au clavier :
   flèches haut/bas = manipulateur, N = neutre, Espace = portes, A = aide,
   R = répéter, U = urgence, Entrée = « Compris », Échap = pause.
   La souris simule le doigt.

## Tests

```
godot --headless --import
godot --headless -s tests/run_tests.gd        # simulation, voix, monde
python3 -m pytest tools/audio_synth tools/web  # sons et page web
python3 tools/web/assembler_shell.py && node tests/web/test_menus.js   # menus (Playwright)
```

## Régénérer les ressources

```
python3 tools/audio_synth/generer_tout.py      # sons (synthèse)
python3 tools/data_pipeline/construire_ligne.py # données de la ligne 1
python3 tools/web/assembler_shell.py           # page web (menus)
python3 tools/web/generer_icones.py            # icônes
```

## Documents

- [ARCHITECTURE.md](ARCHITECTURE.md) : organisation du code et des agents.
- [ACCESSIBILITE.md](ACCESSIBILITE.md) : charte obligatoire.
- [DATA_SOURCES.md](DATA_SOURCES.md) : sources des données et licences.
- [CREDITS.md](CREDITS.md) : sons, polices, textures et licences.
- [BUGS.md](BUGS.md) : problèmes connus.

Aucun logo, police, pictogramme ou son officiel de la RATP ou d'Île-de-France Mobilités.
