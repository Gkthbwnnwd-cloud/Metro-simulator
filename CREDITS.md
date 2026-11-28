# Crédits

## Sons

Les sons sont produits par les scripts de `tools/audio_synth/` (`python3 tools/audio_synth/generer_tout.py`).
La provenance de chaque fichier est détaillée dans `audio/sons/sources_sons.json` (versionné).
Aucune annonce, voix, sonnerie ni jingle RATP / IDFM n'est utilisé : les annonces enregistrées
par-dessus la source ont été effacées (traitement « anti-voix »), et la sonnerie de fermeture,
le carillon et les signaux sont des créations originales.

### Sons tirés d'enregistrements réels

Source : **« Paris Métro Line 14 ride between two stations (I) »**, par **Mxsmanic**,
https://freesound.org/people/Mxsmanic/sounds/141591/ — licence **CC0 1.0** (domaine public,
vérifiée sur la page le 2026-11-28). Rame MP 89 CA (pneus), enregistrée dans la voiture.
Fichier utilisé : aperçu MP3 de Freesound (l'original 96 kHz / 24 bits demande un compte).

- `audio/sons/chuintement_air.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 98.2-99.75 s ; modifications : passe-haut 600 Hz, fondus d'entrée et de sortie
- `audio/sons/freinage_electrique.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 153.0-161.4 s ; modifications : annonce effacée (anti-voix fort puis seules les raies fixes gardées), vitesse rendue constante, boucle
- `audio/sons/moteur_traction.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 105.0-114.5 s ; modifications : anti-voix, vitesse rendue constante, raies des moteurs isolées (souffle retiré), boucle ; variante « tunnel » pré-calculée
- `audio/sons/moteur_traction_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 105.0-114.5 s ; modifications : anti-voix, vitesse rendue constante, raies des moteurs isolées (souffle retiré), boucle ; variante « air_libre » pré-calculée
- `audio/sons/moteur_traction_haut.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 102.1-104.8 s ; modifications : anti-voix, raies des onduleurs isolées, boucle
- `audio/sons/moteur_traction_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 105.0-114.5 s ; modifications : anti-voix, vitesse rendue constante, raies des moteurs isolées (souffle retiré), boucle ; variante « station » pré-calculée
- `audio/sons/roulement_pneus.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 130.0-140.0 s ; modifications : anti-voix, raies auxiliaires retirées, vitesse rendue constante, bande 150-7 500 Hz, boucle en fondu ; variante « tunnel » pré-calculée
- `audio/sons/roulement_pneus_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 130.0-140.0 s ; modifications : anti-voix, raies auxiliaires retirées, vitesse rendue constante, bande 150-7 500 Hz, boucle en fondu ; variante « air_libre » pré-calculée
- `audio/sons/roulement_pneus_grave.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 105.0-114.5 s ; modifications : anti-voix, vitesse rendue constante, bande 25-280 Hz, boucle, mêlé à une couche grave de synthèse ; variante « tunnel » pré-calculée
- `audio/sons/roulement_pneus_grave_air_libre.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 105.0-114.5 s ; modifications : anti-voix, vitesse rendue constante, bande 25-280 Hz, boucle, mêlé à une couche grave de synthèse ; variante « air_libre » pré-calculée
- `audio/sons/roulement_pneus_grave_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 105.0-114.5 s ; modifications : anti-voix, vitesse rendue constante, bande 25-280 Hz, boucle, mêlé à une couche grave de synthèse ; variante « station » pré-calculée
- `audio/sons/roulement_pneus_station.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 130.0-140.0 s ; modifications : anti-voix, raies auxiliaires retirées, vitesse rendue constante, bande 150-7 500 Hz, boucle en fondu ; variante « station » pré-calculée
- `audio/sons/ventilation_cabine.wav` : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic (Freesound), https://freesound.org/people/Mxsmanic/sounds/141591/, CC0 1.0 — extrait 99.45-100.35 s ; modifications : spectre moyen mesuré seulement ; bruit et raies recréés par synthèse

### Sons créés par synthèse pour le projet (licence CC0)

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
- `audio/sons/portes_fermeture.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/portes_ouverture.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/radio_bip.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/roues_guidage.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/roues_guidage_air_libre.wav` : créé par synthèse pour le projet — licence CC0
- `audio/sons/roues_guidage_station.wav` : créé par synthèse pour le projet — licence CC0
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
