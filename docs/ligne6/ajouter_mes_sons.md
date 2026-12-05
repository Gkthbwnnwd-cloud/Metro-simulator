# Ajouter mes propres sons (enregistrements iPhone)

Tes enregistrements remplacent les sons du jeu. Merci pour les deux vidéos de Quai de la
Gare : elles sont déjà dans le jeu (départ et arrivée d'une rame entendus du quai aérien).

## Comment enregistrer

- Avec l'appli **Dictaphone** (meilleur son) ou l'appli **Appareil photo** en vidéo : les deux
  vont très bien.
- Tiens le téléphone **immobile**, micro (en bas de l'iPhone) vers la voie, sans le frotter.
- **Pas de voix** pendant l'enregistrement (ni toi, ni des passants proches, ni les annonces) :
  je ne peux garder que les passages sans voix compréhensible.
- Note **où** et **quand** (station, sens, à quai ou en roulant, vitesse si tu la vois).

## Quoi enregistrer (du plus utile au moins utile)

| Nom dans le jeu | Où, quoi | Durée |
|---|---|---|
| `roulement_pneus_moyen` | **dans la rame, cabine ou 1re voiture**, en tunnel, à vitesse stable (≈ 45 km/h, entre deux stations) | 15-30 s |
| `roulement_pneus_rapide` | pareil à ≈ 60 km/h (longue interstation) | 15-30 s |
| `roulement_pneus_lent` | pareil à ≈ 20-25 km/h (départ ou arrivée) | 10 s |
| `roues_guidage_air_libre` | dans la rame, **sur le viaduc** (Bercy, Quai de la Gare, Corvisart…), vitesse stable | 15-30 s |
| `joint_piste_*` | dans la rame, en roulant lentement : on entend un « toum » à chaque joint | 20 s |
| `aiguille_choc_*` | dans la rame, au passage d'un **aiguillage** (avant Nation, Place d'Italie…) | 10 s |
| `rame_ext_air_libre` | **sur un quai aérien** ou sous le viaduc, rame qui passe sans s'arrêter (ou qui entre) | 10-20 s |
| `rame_ext_souterrain` | sur un **quai souterrain**, rame qui entre | 10-20 s |
| `rame_depart_quai_aerien` / `rame_arrivee_quai_aerien` | déjà faits (Quai de la Gare) ; d'autres stations aériennes bienvenues | 5-15 s |
| `ambiance_quai` | quai souterrain sans rame, peu de monde | 30 s |
| `ventilation_cabine` | dans la rame à l'arrêt, portes fermées | 20 s |

Depuis le 05/12/2026, les joints, les chocs d'aiguille, le crissement en courbe, le roulement
acier des aiguilles, le compresseur et le grondement du viaduc sont de **vrais enregistrements**
(métro de Paris à roues en acier, tramway, métro de Boston, viaduc de Bercy : détail dans
`docs/ligne6/recherche_son.md` § 7). Aucun ne vient d'une MP 89 de la ligne 6 : **tes
enregistrements des joints, des aiguillages (avant Nation, Place d'Italie, Denfert) et des
courbes serrées en tunnel seraient les plus fidèles** (`joint_piste_*`, `aiguille_choc_*`,
`crissement_courbe`).

Les sons « en roulant » doivent être **à vitesse constante** (pas d'accélération ni de
freinage), car le jeu les fait boucler et les accélère ou ralentit lui-même.

## Comment me les envoyer

Envoie simplement le fichier (vidéo ou mémo vocal) dans la conversation avec Claude, avec une
phrase : « roulement en tunnel entre Daumesnil et Bel-Air, vers 45 km/h, de 3 s à 20 s ».
Claude le prépare avec :

```
python3 tools/audio_synth/sons_joueur.py <fichier> <nom_dans_le_jeu> [--debut 3 --fin 20] [--boucle] [--vitesse 45]
```

qui le met dans `audio/sons/joueur/<nom>.wav` (mono 44,1 kHz, sans souffle aigu, fondus ou
boucle, crête -1,5 dBFS) et le décrit dans `audio/sons/joueur/joueur.json`. Au lancement, le
jeu prend **ton fichier à la place du sien** dès qu'il existe (`AudioDirector._charger_flux`).
Il est crédité dans la page Crédits des réglages (jamais sur l'écran de jeu).

Pour retirer un de tes sons : supprimer le fichier de `audio/sons/joueur/` (et sa ligne de
`joueur.json`) ; le son du jeu revient.
