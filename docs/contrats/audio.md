# Contrat : audio

Agent Audio. Tous les sons sont produits par des scripts Python reproductibles
(`tools/audio_synth/generer_tout.py`, numpy + scipy + ffmpeg avec soxr et libvorbis) :

- la rame MP89CC (roulement, « rails », moteurs, onduleurs, freins, air, ventilation) vient
  d'un **enregistrement réel libre** (Freesound 141591, Mxsmanic, CC0, rame MP 89 CA) ;
- portes, avertisseur, crans du manipulateur, ambiances de quai / tunnel / viaduc et rame
  croisée sur le viaduc de Bercy viennent de **BigSoundBank** (CC0, FLAC 24 bits) ;
- restent **créés par synthèse** (CC0, auteurs du projet) : les signaux d'interface (bip,
  alerte, urgence, radio, bouton, test), la sonnerie de fermeture et le carillon (compositions
  originales, le carillon passe par un « haut-parleur de quai » pré-calculé), le frotteur qui
  quitte la barre de guidage et le verrouillage des lames au terminus (`joint_rail`) : aucun
  enregistrement libre convenable trouvé ;
- depuis le 05/12/2026, les **joints, chocs d'aiguille, crissement en courbe, roulement acier,
  compresseur, souffle du tunnel et grondement du viaduc** sont aussi de **vrais
  enregistrements** (BigSoundBank 3040 et 3595, Freesound 807112, 698204, 349145, 141591 ;
  `docs/ligne6/recherche_son.md` § 7) ; l'écho des lieux y est calculé.

Aucune annonce, voix, sonnerie ni jingle RATP / IDFM. Bruts dans `data/raw/sons/` (non versionnés,
téléchargés s'ils manquent, `sources.json`) ; catalogue et licences dans
`tools/audio_synth/catalogue_sources.py` ; provenance de chaque fichier dans
`audio/sons/sources_sons.json` (versionné) ; une ligne par son réel dans `CREDITS.md`.

## Diagnostic des grésillements de l'étape A1 (mesures, 29/11/2026)

| Cause | Mesure | Correction |
|---|---|---|
| Couches de **bruit blanc filtré** jouées en continu (roues de guidage avec « cliquetis », frein, compresseur, ventilation, souffle de tunnel) | roues_guidage : S/B 15 dB, 4 % de l'énergie au-dessus de 9 kHz ; compresseur S/B 18 dB | remplacées par du réel, ou synthèse sans bruit large bande |
| **Souffle du micro** de la source (Zoom H4n, crête -17,5 dBFS, remontée de +16 dB) : plateau plat 6-12 kHz | plateau à -48 dB, planéité 0,6 | réduction douce au-dessus de 3 kHz + passe-bas doux |
| **22 050 Hz** : la lecture rééchantillonnée (interpolation du navigateur) crée des images au-dessus de 11 kHz | images à -46 dB | 44 100 Hz partout |
| **Hauteur trop étirée** (pitch_scale 0,15 à 2,4) : grognement grave, grain | — | 3 enregistrements (≈ 23, 46, 58 km/h) en fondu, hauteur 0,6..1,6 |
| Infra-grave de synthèse + ronflement 100 Hz dans les ambiances | énergie < 30 Hz : -11 à -14 dB | passe-haut 30 Hz, ambiances réelles |
| « Anti-voix » (écrêtage temps-fréquence) sur le roulement | — | supprimé (seulement sur des raies déjà isolées) |
| Crête à -1,0 dBFS juste, artefacts MP3 > 16 kHz | — | crête à -1,5 dBFS (vraie crête < -1), coupure raide 15,5 kHz |

Aucune saturation ni clic de boucle mesuré dans A1 (les clics n'étaient pas la cause).

## Contraintes techniques (Safari sur iPhone)

- Godot web joue les sons comme des « échantillons » : **pas d'effets de bus**. La réverbération
  des lieux est **pré-calculée** dans les fichiers.
- Réglables en temps réel : `volume_db` et `pitch_scale` (borné à **0,6..1,6** par le directeur).
- Format : **44 100 Hz, 16 bits** ; WAV **mono** pour la cabine et les sons ponctuels (boucles
  à l'échantillon près) ; les courts extraits réels de la voie (joints, aiguilles, crissement,
  roulement acier, compresseur) en WAV mono **32 000 Hz** (moins de mémoire sur l'iPhone ; la
  fréquence de chaque fichier est dans `manifest.json`) ; **OGG Vorbis stéréo** (qualité 7) pour les trois ambiances de lieu.
- Taille totale : moins de 25 Mo (≈ 18 Mo). Crête vraie < -1 dBFS.

## Fichiers (`audio/sons/`) et `audio/sons/manifest.json`

| Fichier | Boucle | Rôle (source) |
|---|---|---|
| `roulement_pneus_lent / _moyen / _rapide.wav` | oui | Roulement à ≈ 23 / 46 / 58 km/h (réel) |
| `roulement_pneus_grave.wav` | oui | Grave de caisse et de bogie, 30-260 Hz (réel) |
| `roues_guidage.wav` | oui | « Rails » : contact des pneus et roues de guidage, 0,7-5 kHz (réel) |
| `moteur_traction.wav` | oui | Chant des moteurs, ≈ 10-40 km/h (réel) |
| `moteur_traction_haut.wav` | oui | Porteuse des onduleurs ≈ 1 190 Hz aux bas régimes (réel) |
| `freinage_electrique.wav` | oui | Freinage électrique, > 18 km/h (réel) |
| `freinage.wav` | oui | Frottement de fin de freinage (réel) |
| `ventilation_cabine.wav` | oui | Ventilation et convertisseur à l'arrêt (réel) |
| `compresseur.wav` | oui | Compresseur d'air sous la caisse d'un train (réel, Freesound 349145) |
| `crissement_courbe.wav` | oui | Crissement de roues dans une courbe serrée de tunnel (réel, Freesound 807112) |
| `grondement_survitesse.wav` | oui | Survitesse : roulement réel le plus rapide + claquements de caisse (réel modifié + synthèse) |
| `ambiance_tunnel.ogg` | oui | Souffle d'une voiture en tunnel, écho de tunnel (réel, stéréo) |
| `ambiance_quai.ogg` | oui | Brouhaha de foule sous une voûte de station (réel, stéréo) |
| `ambiance_viaduc.ogg` | oui | Rue de Paris + vent, sec et ouvert (réel, stéréo) |
| `chuintement_air.wav` | non | Détente d'air du frein (réel) |
| `frein_fin_arret.wav` | non | Fin d'arrêt (réel) |
| `joint_rail.wav` | non | Choc sourd d'un joint (synthèse) |
| `portes_ouverture.wav` / `portes_fermeture.wav` | non | Portes (réel ; sonnerie d'origine retirée) |
| `sonnerie_fermeture.wav` | non | Sonnerie avant fermeture (**composée pour le jeu**, ≈ 2 s) |
| `klaxon.wav` | non | Avertisseur pneumatique à deux tons (réel) |
| `cran.wav` / `cran_neutre.wav` | non | Clics mécaniques du manipulateur (réels) |
| `carillon_annonce.wav` | non | Carillon original, par les haut-parleurs du quai (synthèse) |
| `bip_repere`, `alerte`, `urgence`, `radio_bip`, `bouton`, `test_son` (.wav) | non | Signaux (synthèse) |
| `rame_croisee_viaduc.wav` | non | Rame de la ligne 6 passant sur le viaduc de Bercy (réel, mono, pour `jouer_spatial`) |

Variantes de lieu **pré-calculées** pour les six couches `roulement_pneus_*`, `roulement_pneus_grave`,
`roues_guidage`, `moteur_traction` : le fichier sans suffixe est la version « tunnel » (parois
proches, traîne sombre, +3 dB), `<nom>_station.wav` la voûte carrelée (traîne 1,8 s),
`<nom>_air_libre.wav` le viaduc (sec, grave allégé, contact pneu présent, -4 dB). Le directeur
fait un fondu (≈ 1,5 s) selon `zone` et choisit l'ambiance du lieu.

`manifest.json` : clé = nom de fichier avec extension, `{"boucle": true, "gain_db": -6,
"vitesse_ref_kmh": 46.3, "lieu": "station", "canaux": 1, "echantillons": …, "frequence": 44100}`.
`vitesse_ref_kmh` (estimée à ±20 % d'après la raie de roulement) sert à `pitch_scale = v / v_ref`.
`niveau_tel_dbfs` : niveau du fichier dans la bande 300 Hz - 5 kHz (ce que rend un haut-parleur de
téléphone ; RMS pour une boucle, pointe sur 25 ms pour un choc), recalculé par
`generer_tout.py --niveaux` ; les tests de mixage (`tests/unit/test_son_rails.gd`) s.en servent.
`gain_db` est corrigé à la génération pour le niveau RMS visé par couche.

## Interface `audio/audio_director.gd` (`class_name AudioDirector`, `extends Node`)

```gdscript
func mettre_a_jour(etat: Dictionary, delta: float) -> void
# etat : vitesse_ms, effort_traction (0..1), effort_frein (0..1), urgence (bool),
#        zone ("tunnel" | "station" | "air_libre" | "viaduc" ; autre valeur = tunnel),
#        rayon_courbe_m (0 = droit), arret (bool), limite_kmh (limite de la voie ; défaut 80 :
#        au-delà de limite + 2 km/h, survitesse : grondement, vibrations, tremblement de la vue)
func jouer(evenement: String) -> void
# evenement : nom d'un fichier sans extension, ex. "sonnerie_fermeture"
func baisser_pour_voix(actif: bool) -> void   # bruits -12 dB pendant la voix
func regler_volume_general(lineaire: float) -> void
func regler_volumes(v: Dictionary) -> void
# clés lues : volume_moteurs, volume_roulement, volume_ambiance, volume_reperes (0.0..1.5,
# défaut 1.0) ; volume_voix est ignoré ici (appliqué par la voix).
func jouer_spatial(nom: String, position_monde: Vector3, volume := 1.0) -> AudioStreamPlayer3D
# son placé dans le monde (ex. "rame_croisee_viaduc") ; la cabine reste non positionnelle.
```

Les sons-repères et signaux (`bip_repere`, `alerte`, `urgence`, `cran`, `radio_bip`, `sonnerie_fermeture`…)
ne sont jamais atténués ; pendant qu'ils sonnent, les bruits du train baissent de 6 dB (12 dB
pendant une voix). Le calcul du mélange est dans `audio/mixage_rame.gd` (`class_name MixageRame`).

## Contrôle

`python3 tools/audio_synth/test_sons.py` : fichiers, formats, crête vraie < -1 dBFS, propreté des
couches continues (signal/bruit ≥ 35 dB, énergie > 9 kHz ≤ -40 dB, < 30 Hz ≤ -20 dB ; rue du viaduc
≥ 24 dB / ≤ -25 dB), continuité des boucles (WAV et OGG décodés), lieux distincts, licences.
`python3 tools/audio_synth/spectres.py <dossier>` : un spectrogramme PNG par son (jonction des
boucles au centre). `python3 tools/audio_synth/controle_qualite.py <fichiers>` : mesures.

## Voie, lieux, rames entendues de l'extérieur (étape SON, 12/2026)

Recherche et part fidèle / estimée : `docs/ligne6/recherche_son.md`. Nouveaux fichiers
(`tools/audio_synth/sons_voie.py`, `generer_tout.py --seulement <noms>`) :

| Fichier | Boucle | Rôle |
|---|---|---|
| `joint_piste_{tunnel,station,air_libre,viaduc,tranchee}.wav` | non | Vrai choc de joint (métro de Paris en tunnel, adouci pour le pneu), avec la réponse du lieu (viaduc : tablier + échos 0,14 / 0,31 s) ; 32 kHz |
| `aiguille_choc_{tunnel,station,air_libre}.wav` | non | Vrai choc acier sur appareil de voie (souterrain : métro de Paris ; air libre : tramway), roues de sécurité sur les lames / le cœur ; 32 kHz |
| `frotteur_rampe.wav` | non | Frotteur qui quitte / retrouve la barre de guidage |
| `roulement_fer.wav` | oui | Acier sur rail dans la zone d'aiguille (vrai roulement d'une rame de Paris en tunnel) ; 32 kHz |
| `vibration_viaduc.wav` | oui | Grondement du tablier métallique (vrai viaduc de Bercy, ligne 6, bande 45-1 100 Hz) |
| `rame_ext_air_libre / _souterrain / _etouffee.wav` | oui | Rame du trafic vue de l'extérieur (claire / voûte / à travers un mur) |
| `croisement_tunnel.wav` | non | Croisement en tunnel (coup de pression) |
| `joueur/rame_depart_quai_aerien.wav`, `joueur/rame_arrivee_quai_aerien.wav` | non | Enregistrements du joueur (Quai de la Gare) |

**Lieu du son** (`AudioDirector.lieu_du_son(zone, section, station_aerienne)`) : `tunnel`,
`station`, `station_aerienne` (70 % air libre + 30 % voûte, ambiance de rue), `tranchee`
(55 % air libre + 45 % tunnel), `rampe`, `viaduc` (+ tablier qui gronde), `air_libre`. Poids des
trois variantes en fondu ≈ 1,5 s (puissance constante) : passage tunnel ↔ air libre en fondu.
Les chocs de la voie prennent la version du lieu (`nom_ponctuel`).

**Joints** (`MixageRame`) : un joint tous les 15 m (estimé) → rythme ∝ vitesse
(`intervalle_joints`), hauteur croissante avec la vitesse (`hauteur_joint`, 0,82 → 1,4), motif
« ta-tac … ta-tac » (essieux à 2 m, bogie arrière à 10 m, plus faible). **Aiguilles** : liste
`[{pk, pk_coeur}]` de la voie parcourue → chocs aux lames et au cœur, frotteur à l'entrée et à
la sortie, `roulement_fer` dans la zone.

**Contexte** : `AudioDirector.regler_contexte({pk, section, station_aerienne, aiguilles,
rames})` est appelé à chaque pas par `game/branchement_trafic.gd`. `rames` :
`[{id, position (point de la rame le plus proche de l'auditeur), vitesse (Vector3),
vitesse_ms, lieu, station_aerienne, ecart_lateral}]`.

**Auditeur = caméra active** : en cabine (`CameraCabine`, groupe `camera_cabine`) ou à pied
(autre caméra ; endroit lu dans `BranchementPieton.pieton.lieu`). `SonRamesExterieures` :
Doppler (vitesses de la rame et de l'auditeur), gain 1/d (8 m → plein, 0 à 350 m), occlusion
[gain, étouffement] selon l'endroit (bord / fond du quai, escalier, couloir, cabine, au-dessus de
la voie), au plus 3 rames à la fois, souffle d'air d'une rame qui arrive en souterrain,
croisement (minimum de distance < 18 m à plus de 6 m/s relatifs), départ / arrivée vus du quai
aérien. À pied, la rame du joueur s'entend aussi de l'extérieur (`facteur_rame_a_pied`).

**Volumes** (`regler_volumes`) : couches mères `volume_moteurs`, `volume_roulement`,
`volume_ambiance`, `volume_reperes` ; sous-couches (défaut 1.0, 0..1.5, multipliées par la mère)
`volume_joints` (joints, aiguilles, frotteurs, acier), `volume_courbes` (crissement),
`volume_vent`, `volume_freins` (électrique, mécanique, fin d'arrêt, air),
`volume_rames_croisees` (rames du trafic, croisements, départs vus du quai).

**Polyphonie** : 12 lecteurs ponctuels (les chocs de voie ne sont JAMAIS sautés : sans lecteur libre,
ils reprennent celui du plus ancien choc), 3 voix × 2 pour les rames du trafic,
`MAX_SONS_SIMULTANES = 32` (les sons secondaires sont sautés au-delà ; jamais un signal).

**Sons du joueur** : `audio/sons/joueur/<nom>.wav|.ogg` remplace `<nom>` ; réglages dans
`audio/sons/joueur/joueur.json` (`tools/audio_synth/sons_joueur.py`,
`docs/ligne6/ajouter_mes_sons.md`).

`jouer_spatial` reste pour compatibilité (plus utilisé par le trafic).

## Bruits des rails audibles sur téléphone (agent SON 2, 05/12/2026)

Mesures avant / après et tableau vrai / synthétisé : `docs/ligne6/recherche_son.md` (fin).
Règles vérifiées par `tests/unit/test_son_rails.gd` (niveau « téléphone » = `volume_db` du
lecteur + `niveau_tel_dbfs`) :
- pointe des joints ≥ roulement + 3 dB, ≥ moteurs et ambiance + 6 dB, de 10 à 85 km/h, dans
  chaque lieu ; aiguilles ≥ roulement + 4 dB ; roulement et joints qui montent avec la vitesse
  (roulement +15 dB au moins de 10 à 70 km/h) ;
- `MixageRame.force_joint` (0,22 → 1), `hauteur_joint` (0,8 → 1,5), `intervalle_joints`
  (15 m / v), `niveau_roulement`, `survitesse` (0..1, d'après `limite_kmh`) ;
- `MARGE_BRUITS_DB = -4` : tous les bruits (pas les signaux) restent sous le limiteur de la page ;
- `CameraCabine.facteur_survitesse` : même courbe pour le léger tremblement de la vue.
- `MetroSon.analyserBandes(ms)` (web, tests seulement) : niveaux sous 300 Hz / 300-5 000 Hz /
  au-dessus et chocs par seconde de la sortie réelle.
