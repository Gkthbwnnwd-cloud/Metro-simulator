# Contrat : audio

Agent Audio. Tous les sons sont **créés pour le projet par synthèse** (scripts Python
reproductibles dans `tools/audio_synth/`), donc libres de droits (CC0, auteurs du projet).
Aucun enregistrement officiel RATP / IDFM.

## Contraintes techniques (Safari sur iPhone)

- Godot en version web joue les sons comme des « échantillons » : **pas d'effets de bus**
  (pas de réverbération en temps réel). La réverbération des stations est donc
  **pré-calculée** dans les fichiers d'ambiance.
- Réglables en temps réel : volume (`volume_db`) et hauteur (`pitch_scale`) de chaque lecteur.
- Format : WAV mono 16 bits, 22 050 Hz (32 000 Hz si nécessaire), boucles sans clic.
- Taille totale visée : moins de 6 Mo.

## Fichiers (`audio/sons/`) et `audio/sons/manifest.json`

| Fichier | Boucle | Rôle |
|---|---|---|
| `roulement_pneus.wav` | oui | Roulement doux sur pneus, vitesse de référence 40 km/h |
| `roulement_pneus_grave.wav` | oui | Couche grave (basses vitesses) |
| `moteur_traction.wav` | oui | Sifflement électronique de traction, hauteur ∝ vitesse |
| `freinage.wav` | oui | Frottement des freins |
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

`manifest.json` : `{"<fichier>": {"boucle": true, "vitesse_ref_kmh": 40, "gain_db": -6}}`.

## Interface `audio/audio_director.gd` (`class_name AudioDirector`, `extends Node`)

```gdscript
func mettre_a_jour(etat: Dictionary, delta: float) -> void
# etat : vitesse_ms, effort_traction (0..1), effort_frein (0..1), urgence (bool),
#        zone ("tunnel" | "station"), rayon_courbe_m (0 = droit), arret (bool)
func jouer(evenement: String) -> void
# evenement : nom d'un fichier sans extension, ex. "sonnerie_fermeture"
func baisser_pour_voix(actif: bool) -> void   # atténuation pendant la voix
func regler_volume_general(lineaire: float) -> void
```
