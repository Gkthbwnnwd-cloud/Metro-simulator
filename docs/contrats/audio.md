# Contrat : audio

Agent Audio. Tous les sons sont produits par des scripts Python reproductibles
(`tools/audio_synth/generer_tout.py`, numpy + scipy + ffmpeg) :

- les couches de la rame MP89CC (roulement, moteurs, onduleurs, freinage électrique, air)
  sont **tirées d'un enregistrement réel libre** (Freesound 141591, Mxsmanic, CC0, rame MP 89 CA),
  nettoyé : annonces et voix effacées (`traitement.anti_voix`), vitesse rendue constante pour
  boucler, boucles en fondu sans clic (`sons_rame.py`, `traitement.py`, `sources_reelles.py`) ;
- le reste est **créé par synthèse** (CC0, auteurs du projet).

Aucune annonce, voix, sonnerie ni jingle RATP / IDFM. Bruts dans `data/raw/sons/` (non versionnés,
téléchargés s'ils manquent, `sources.json`) ; provenance et licence de chaque fichier dans
`audio/sons/sources_sons.json` (versionné) ; une ligne par son réel dans `CREDITS.md`.

## Contraintes techniques (Safari sur iPhone)

- Godot en version web joue les sons comme des « échantillons » : **pas d'effets de bus**
  (pas de réverbération en temps réel). La réverbération des stations est donc
  **pré-calculée** dans les fichiers d'ambiance.
- Réglables en temps réel : volume (`volume_db`) et hauteur (`pitch_scale`) de chaque lecteur.
- Format : WAV mono 16 bits, 22 050 Hz (32 000 Hz si nécessaire), boucles sans clic.
- Taille totale : moins de 10 Mo (≈ 6,5 Mo à l'étape A1).

## Fichiers (`audio/sons/`) et `audio/sons/manifest.json`

| Fichier | Boucle | Rôle |
|---|---|---|
| `roulement_pneus.wav` | oui | Roulement des pneus, médium (réel, croisière ≈ 58 km/h) |
| `roulement_pneus_grave.wav` | oui | Roulement grave, basses vitesses (réel ≈ 33 km/h + infra-grave de synthèse) |
| `roues_guidage.wav` | oui | Roues de guidage sur les barres (synthèse, 40 km/h) |
| `moteur_traction.wav` | oui | Chant des moteurs, hauteur ∝ vitesse (réel ≈ 33 km/h) |
| `moteur_traction_haut.wav` | oui | Porteuse des onduleurs ≈ 1 190 Hz aux bas régimes (réel) |
| `freinage_electrique.wav` | oui | Freinage électrique, hauteur ∝ vitesse (réel ≈ 42 km/h) |
| `freinage.wav` | oui | Frein mécanique (frottement des semelles, synthèse) |
| `chuintement_air.wav` | non | Détente d'air du frein à l'arrêt et au desserrage (réel) |
| `ventilation_cabine.wav` | oui | Ventilation et convertisseur auxiliaire (spectre mesuré, recréé) |
| `frein_fin_arret.wav` | non | Grincement court en fin d'arrêt |
| `compresseur.wav` | oui | Compresseur (cycle de quelques secondes) |
| `joint_rail.wav` | non | Petit choc de joint (rails de guidage) |
| `crissement_courbe.wav` | oui | Crissement en courbe serrée |
| `portes_ouverture.wav` | non | Ouverture pneumatique |
| `sonnerie_fermeture.wav` | non | Sonnerie avant fermeture (**composée pour le jeu**, ≈ 2 s) |
| `portes_fermeture.wav` | non | Fermeture + claquement |
| `klaxon.wav` | non | Avertisseur |
| `cran.wav` | non | Clic de cran du manipulateur |
| `cran_neutre.wav` | non | Clic distinct pour le neutre |
| `bip_repere.wav` | non | Bip court du guidage d'arrêt |
| `alerte.wav` | non | Alerte de sécurité (survitesse) |
| `urgence.wav` | non | Freinage d'urgence |
| `radio_bip.wav` | non | Bip avant un message du PCC |
| `carillon_annonce.wav` | non | Carillon original avant annonce voyageurs (3 notes) |
| `bouton.wav` | non | Retour sonore d'un bouton |
| `ambiance_quai.wav` | oui | Quai (murmure, réverbération de voûte intégrée) |
| `ambiance_tunnel.wav` | oui | Grondement de tunnel |
| `test_son.wav` | non | Son du test au lancement |

Variantes de lieu **pré-calculées** (pas d'effet en temps réel) pour `roulement_pneus`,
`roulement_pneus_grave`, `roues_guidage`, `moteur_traction` : le fichier sans suffixe est la
version « tunnel » (réverbération courte et sombre), `<nom>_station.wav` a la résonance de voûte,
`<nom>_air_libre.wav` est sec et ouvert. Le directeur fait un fondu (≈ 1,5 s) selon `zone`.

`manifest.json` : `{"<fichier>": {"boucle": true, "vitesse_ref_kmh": 58.4, "gain_db": -6,
"lieu": "station", "echantillons": …}}`. `vitesse_ref_kmh` = vitesse de l'enregistrement
(estimée à ±20 % d'après la raie de roulement), utilisée pour `pitch_scale = v / v_ref`.
`gain_db` est corrigé à la génération pour un niveau RMS visé par couche.

## Interface `audio/audio_director.gd` (`class_name AudioDirector`, `extends Node`)

```gdscript
func mettre_a_jour(etat: Dictionary, delta: float) -> void
# etat : vitesse_ms, effort_traction (0..1), effort_frein (0..1), urgence (bool),
#        zone ("tunnel" | "station" | "air_libre" ; autre valeur = tunnel),
#        rayon_courbe_m (0 = droit), arret (bool)
func jouer(evenement: String) -> void
# evenement : nom d'un fichier sans extension, ex. "sonnerie_fermeture"
func baisser_pour_voix(actif: bool) -> void   # bruits -12 dB pendant la voix
func regler_volume_general(lineaire: float) -> void
func regler_volumes(v: Dictionary) -> void
# clés lues : volume_moteurs, volume_roulement, volume_ambiance, volume_reperes (0.0..1.5,
# défaut 1.0) ; volume_voix est ignoré ici (appliqué par la voix).
func jouer_spatial(nom: String, position_monde: Vector3, volume := 1.0) -> AudioStreamPlayer3D
# son placé dans le monde (rames croisées, étape C) ; la cabine reste non positionnelle.
```

Les sons-repères et signaux (`bip_repere`, `alerte`, `urgence`, `cran`, `radio_bip`, `sonnerie_fermeture`…)
ne sont jamais atténués ; pendant qu'ils sonnent, les bruits du train baissent de 6 dB (12 dB
pendant une voix). Le calcul du mélange est dans `audio/mixage_rame.gd` (`class_name MixageRame`).
