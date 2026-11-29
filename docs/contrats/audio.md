# Contrat : audio

Agent Audio. Tous les sons sont produits par des scripts Python reproductibles
(`tools/audio_synth/generer_tout.py`, numpy + scipy + ffmpeg avec soxr et libvorbis) :

- la rame MP89CC (roulement, « rails », moteurs, onduleurs, freins, air, ventilation) vient
  d'un **enregistrement réel libre** (Freesound 141591, Mxsmanic, CC0, rame MP 89 CA) ;
- portes, avertisseur, crans du manipulateur, ambiances de quai / tunnel / viaduc et rame
  croisée sur le viaduc de Bercy viennent de **BigSoundBank** (CC0, FLAC 24 bits) ;
- restent **créés par synthèse** (CC0, auteurs du projet) : les signaux d'interface (bip,
  alerte, urgence, radio, bouton, test), la sonnerie de fermeture et le carillon (compositions
  originales, le carillon passe par un « haut-parleur de quai » pré-calculé), le compresseur,
  le crissement en courbe et le choc de joint (aucun enregistrement libre trouvé).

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
  à l'échantillon près) ; **OGG Vorbis stéréo** (qualité 7) pour les trois ambiances de lieu.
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
| `compresseur.wav` | oui | Compresseur (synthèse) |
| `crissement_courbe.wav` | oui | Crissement en courbe serrée (synthèse) |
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
`gain_db` est corrigé à la génération pour le niveau RMS visé par couche.

## Interface `audio/audio_director.gd` (`class_name AudioDirector`, `extends Node`)

```gdscript
func mettre_a_jour(etat: Dictionary, delta: float) -> void
# etat : vitesse_ms, effort_traction (0..1), effort_frein (0..1), urgence (bool),
#        zone ("tunnel" | "station" | "air_libre" | "viaduc" ; autre valeur = tunnel),
#        rayon_courbe_m (0 = droit), arret (bool)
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
