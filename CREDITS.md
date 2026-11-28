# Crédits

## Sons

Tous les sons sont générés par les scripts de `tools/audio_synth/` (`python3 tools/audio_synth/generer_tout.py`). Aucun enregistrement extérieur.

- `audio/sons/alerte.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/ambiance_quai.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/ambiance_tunnel.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/bip_repere.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/bouton.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/carillon_annonce.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/compresseur.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/cran.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/cran_neutre.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/crissement_courbe.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/frein_fin_arret.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/freinage.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/joint_rail.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/klaxon.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/moteur_traction.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/moteur_traction_haut.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/portes_fermeture.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/portes_ouverture.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/radio_bip.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/roulement_pneus.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/roulement_pneus_grave.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/sonnerie_fermeture.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/test_son.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/urgence.wav` : créé par synthèse pour le projet — licence CC0

## Polices

- `assets/fonts/atkinson-hyperlegible-{latin,latin-ext}-{400,700}-normal.woff2` : **Atkinson Hyperlegible**,
  police conçue par le Braille Institute of America pour les personnes malvoyantes.
  © 2020 Braille Institute of America, Inc. — licence **SIL Open Font License 1.1**
  (texte complet : `assets/fonts/OFL_AtkinsonHyperlegible.txt`).
  Source : paquet npm `@fontsource/atkinson-hyperlegible` 5.3.0 (https://fontsource.org/fonts/atkinson-hyperlegible).
  Utilisée par les menus HTML (`web/shell.html`, incluse en base64 par `tools/web/assembler_shell.py`)
  et par l'interface de conduite Godot.

## Textures et modèles

Tout le décor 3D (tunnels, stations, voies, quais, panneaux, cabine) est **généré par code**
pour le projet (`world/`, `trains/`) : géométrie calculée à l'exécution, éclairage simulé dans
`world/environment/monde.gdshader`. Aucune image ni modèle extérieur — licence **CC0**.

Textures de `assets/textures/` : **créées par code** pour le projet
(`python3 tools/textures/generer_textures.py`, numpy + Pillow, graines fixes), aucune photo
ni banque d'images — licence **CC0** :

- `maconnerie.png`, `maconnerie_normales.png` : voûte de tunnel en moellons, joints, suie, coulures d'humidité (1024 px = 1,8 m)
- `carrelage.png`, `carrelage_normales.png` : carrelage blanc biseauté 15 × 7,5 cm des stations (1024 px = 1,2 m)
- `beton.png` : béton de radier (512 px = 2 m)
- `acier.png` : acier des rails et barres de guidage, légère rouille (512 px = 1 m)
- `bois.png` : bois de traverse créosoté (512 px = 1 m)
- `dalles.png` : dalles de quai 30 × 30 cm (512 px = 1,2 m)
- `piste.png` : piste de roulement des pneus (512 px = 1 m)

- Aucun logo, police, pictogramme ni charte graphique RATP / IDFM : les cartouches de nom
  de station (bleu foncé, filet jaune, texte blanc) et le repère d'arrêt « STOP » sont des
  créations originales du projet. Les textes 3D utilisent Atkinson Hyperlegible (voir « Polices »).
