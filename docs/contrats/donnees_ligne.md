# Contrat : données d'une ligne (`data/lines/<ID>.json`)

Produit par le pipeline `tools/data_pipeline/` (agent Données). Lu par
`world/track/line_data.gd` (jeu). Encodage UTF-8, JSON.

## Conventions

- Unités : mètres, km/h, pour mille (‰).
- **PK** (point kilométrique) : distance en mètres le long de l'axe de la ligne.
  Pour la ligne 1 : PK 0 côté La Défense, PK croissant vers Château de Vincennes.
- **Sens 1** = PK croissant (vers Château de Vincennes). **Sens 2** = PK décroissant.
- Circulation **à droite** : en sens 1, la voie 1 est à droite de l'axe.
- Repère local : `est`, `nord` en mètres depuis `origine` (Lambert-93, EPSG:2154),
  `alt` = niveau du rail en mètres (référence locale arbitraire, 0 = surface moyenne).
- Toute valeur estimée (non tirée directement d'une source) porte `"estime": true`
  et une `"methode"` courte.

## Schéma

```json
{
  "id": "M1",
  "nom": "Ligne 1",
  "epoque": "2010",
  "version_donnees": 2,
  "sources": ["OSM ...", "IDFM GTFS ..."],
  "origine_lambert93": [652000.0, 6862000.0],
  "entraxe_voies_m": 3.3,
  "axe": {
    "pas_m": 5.0,
    "points": [[est, nord, alt], ...]
  },
  "stations": [
    {
      "id": "chateau_de_vincennes",
      "nom": "Château de Vincennes",
      "pk": 16540.0,
      "type_quai": "lateral",
      "cote_quai_sens1": "droite",
      "cote_quai_sens2": "droite",
      "longueur_quai_m": 90.0,
      "profondeur_m": 6.0,
      "terminus": true,
      "correspondances": ["RER A"],
      "style": "classique",
      "estime": {"profondeur_m": true, "type_quai": false}
    }
  ],
  "limites_vitesse": [
    {"pk_debut": 0.0, "pk_fin": 120.0, "kmh": 30, "raison": "terminus", "estime": true}
  ],
  "courbes": [
    {"pk_debut": 0.0, "pk_fin": 0.0, "rayon_m": 0.0, "sens": "gauche"}
  ],
  "profil": [
    {"pk_debut": 0.0, "pk_fin": 0.0, "pente_pour_mille": 0.0, "estime": true}
  ],
  "voies_extremites": [
    {"station": "chateau_de_vincennes", "type": "arriere_gare", "longueur_m": 300.0}
  ]
}
```

## Champs ajoutés en version 2 (aiguillages, signaux, configuration des stations)

Champs additifs : un lecteur de la version 1 peut les ignorer. Les PK des objets
situés au-delà des extrémités de l'axe (arrière-gare de La Défense) peuvent être
négatifs ou supérieurs à la longueur de l'axe : ils portent alors `"hors_axe": true`.
Convention de côté : `cote` est toujours vu **en regardant vers les PK croissants**
(sens 1), quelle que soit la voie.

### `aiguillages` (liste triée par PK)

```json
{"pk": 16530.6, "type": "bretelle", "voie": 0, "cote": "gauche",
 "pk_voie1": 16542.6, "pk_voie2": 16518.7, "pointe_voie1": "sens2",
 "longueur_m": 24.0, "estime": true, "hors_axe": false,
 "osm_noeuds": [11565055440, 9413758333], "methode": "..."}
{"pk": 4008.2, "type": "simple", "voie": 1, "cote": "droite", "pointe": "sens2",
 "vers": "atelier", "estime": false, "hors_axe": false, "osm_noeuds": [3703620063]}
```

- `type` ∈ {"simple", "croisement", "bretelle"} :
  - `simple` : une aiguille sur la voie `voie` (1 ou 2) vers une voie qui n'est pas
    l'autre voie principale ; `vers` ∈ {"atelier", "voie_de_service", "raccord",
    "inconnu"} (`ligne`, ex. "M9", pour un raccord) ; `cote` = côté où part la voie
    déviée (null si inconnu) ; `pointe` = sens de circulation qui aborde l'aiguille
    par la pointe ("sens1" / "sens2").
  - `bretelle` : communication entre voie 1 et voie 2 (deux aiguilles), `voie` = 0,
    `pk` = milieu, `pk_voie1` / `pk_voie2` = PK de chaque aiguille ; `cote` vaut
    toujours "gauche" (la voie 2 est à gauche de la voie 1 en sens 1) ;
    `pointe_voie1` = sens qui prend l'aiguille de la voie 1 par la pointe ;
    `longueur_m` = longueur de la voie de communication.
  - `croisement` : traversée de voies à niveau (`railway=railway_crossing`), `voie` 0
    si elle est entre les voies.
- `estime` : true si l'appareil est déduit de la topologie (jonction de voies OSM
  sans tag `railway=switch`) ou incomplet.
- `voie` ∈ {0, 1, 2} ; `cote` ∈ {"gauche", "droite", null}.

### `signaux` (liste triée par PK ; vide si OSM n'en a aucun)

```json
{"pk": 3688.0, "voie": 1, "sens": 1, "type": "principal", "ref": "Z6",
 "vitesse_kmh": 30, "estime": false, "hors_axe": false, "osm_noeud": 5108167790}
```

- `sens` ∈ {1, 2} : sens de circulation auquel le signal s'adresse
  (`railway:signal:direction` combiné à l'orientation de la way OSM ; si absent :
  sens normal de la voie et `estime: true`).
- `type` ∈ {"principal", "avertissement", "limitation_vitesse", "manoeuvre",
  "inconnu"} ; `ref` et `vitesse_kmh` seulement s'ils sont dans OSM.
- Ce sont les signaux cartographiés aujourd'hui (pas forcément ceux de 2010) ;
  la couverture OSM est partielle (rien à l'est de PK ≈ 8 500).

### `stations[].configuration` (stations du prototype seulement)

Présent pour `saint_mande`, `berault`, `chateau_de_vincennes`.

```json
{
 "quais": [{"voie": 1, "cote": "droite", "pk_debut": 15737.1, "pk_fin": 15895.4,
            "longueur_m": 80.0, "emprise_m": 158.3, "source_longueur": "tag OSM length",
            "plausible": true, "representatif": true, "geometrie_osm": "surface",
            "osm_way": 1020672043, "tags_osm": {"level": "-2", "...": "..."}}],
 "longueur_quai_osm_m": 80.0,
 "longueur_quai_osm_concordante": false,
 "voies_a_quai": 2, "decalages_voies_m": [-1.7, 1.3],
 "acces_quai": [{"pk": 15897.9, "voie": 1, "type": "escalier_mecanique",
                 "distance_centre_m": 81.9, "distance_debut_quai_m": 160.8,
                 "sur_quai_representatif": true, "niveaux": "-2;0",
                 "osm_way": 1020403409, "estime": false}],
 "sorties": [{"ref": "1", "nom": "Hôpital Bégin", "pk_surface": 15713.4,
              "distance_centre_m": -102.6, "cote": "droite", "decalage_m": -8.8,
              "sortie_seule": false, "escalier_mecanique": false, "fauteuil": "yes",
              "osm_noeud": 1503878285, "rattachement": "zone d'arrêt OSM", "estime": false}],
 "tags_osm": {"wikidata": "Q1019487", "wikipedia": "fr:Bérault (métro de Paris)", "...": "..."},
 "facades_de_quai_osm": true,
 "zones_arret_osm": [7731141],
 "estime": {"longueur_quai_osm_m": true, "voies_a_quai": false, "sorties_position_quai": true},
 "methode": {"...": "..."}
}
```

- `quais[].voie` / `cote` suivent la convention de ce contrat (la numérotation
  `ref` / `description` d'OSM peut être inversée, cas de Bérault).
- `longueur_quai_osm_m` : moyenne des quais représentatifs plausibles (75–110 m),
  null sinon ; `longueur_quai_osm_concordante` : toutes les mesures OSM de la
  station (tags et emprises) à ± 15 m. `longueur_quai_m` de la station n'est
  remplacée par la valeur OSM que si elle est concordante et ≥ 90 m (train).
- `acces_quai` : débouchés sur les quais (escaliers, escaliers mécaniques,
  ascenseurs) cartographiés au niveau des quais ; `distance_centre_m` = PK − PK de
  la station ; liste vide si rien n'est cartographié.
- `sorties` : bouches en surface (`railway=subway_entrance`) ; `pk_surface` est la
  projection de la bouche sur l'axe, pas le point d'arrivée sur le quai.
- `voies_a_quai` : voies coupant le profil en travers au centre de la station.

## Ligne 6 (`M6.json`, tronçon Nation ⇄ Place d'Italie) : champs ajoutés

Même schéma version 2, avec ces différences et ajouts (additifs) :

- PK propres au tronçon : PK 0 = début de l'axe, sur la boucle, environ 84 m avant le
  centre du quai de Nation (bornes de l'axe figées, voir `AXE_BRUT_M` dans
  `construire_ligne6.py`) ; l'axe finit environ 132 m après Place d'Italie ; sens 1 =
  Nation → Place d'Italie. `troncon` décrit ce choix et les relations OSM.
- `altitude_reference_ngf_m` : `alt` (axe) et `axe.sol` (sol IGN au droit de chaque
  point, même longueur que `axe.points`) sont en m au-dessus de cette altitude NGF.
- `stations[]` : `situation` ∈ {"souterraine", "tranchee", "aerienne"},
  `profondeur_m` négative si le rail est au-dessus du sol, `altitude_rail_ngf_m`,
  `altitude_sol_ngf_m`, `terminus_ligne` (Nation seulement ; `terminus` vaut true
  aux deux bouts du tronçon), `configuration` pour les 10 stations.
- `stations_aeriennes` (sur viaduc) et `stations_air_libre` (+ tranchée).
- `sections` : liste triée couvrant tout l'axe sans trou
  `{pk_debut, pk_fin, type, longueur_m, osm_ways, layer_osm, rail_sur_sol_m:{min,max,moyen},
  estime, methode}` avec `type` ∈ {"tunnel", "tranchee", "rampe", "viaduc", "pont"} ;
  un `pont` ajoute `nom`, `franchit`, `pk_eau`, `largeur_eau_m`,
  `orientation_sens1_deg` (cap depuis le nord, sens horaire), `altitude_rail_ngf_m`,
  `altitude_eau_ngf_m`, `rail_sur_eau_m`, `osm_ouvrage`, `wikidata`.
- `boucle_nation` : quais (PK, décalage), voies de la boucle (`points` en
  coordonnées locales tous les 5 m, longueur, rayon mini, extrémités et ce qu'elles
  relient), aiguilles OSM, `remarque` sur les limites d'OSM.
- `franchissements` : rues, voies ferrées et cours d'eau croisés par l'axe hors
  tunnel `{pk, nature, nom, section}`.
- `voies_extremites` : `boucle` (Nation), `ligne_continue` et `raccord` (Place d'Italie).

### `M6_environnement.json` (compact, < 3 Mo)

Même repère que `M6.json`. `zones` (parties hors tunnel, emprise ±`rayon_m` = 250 m),
`terrain` (grilles IGN de 25 m), `batiments` (`p` emprise, `h` hauteur, `et`
étages, `he` estimée, `sol`), `rues` (`l` largeur de chaussée, `le` estimée),
`eau` (Seine découpée sur les emprises), `berges`, `espaces_verts`, `arbres`
(triplets est, nord, hauteur|null), `alignements_arbres`, `ponts`, `voies_ferrees`.
Polylignes et polygones en listes plates `[est0, nord0, est1, nord1, …]` ; le champ
`format` du fichier rappelle ces conventions.

## Règles de validation (tests `tools/data_pipeline/test_*.py`)

- 25 stations pour la ligne 1, dans l'ordre des PK croissants.
- Longueur totale entre terminus : 16,6 km à ± 2 %.
- Interstations entre 300 m et 1 500 m.
- `limites_vitesse` couvre tout l'axe sans trou ni chevauchement, valeurs ≤ 70 km/h.
- Rayons de courbe ≥ 40 m. Pentes ≤ 40 ‰ en valeur absolue.
- `cote_quai_*` ∈ {"droite", "gauche"} ; `type_quai` ∈ {"lateral", "central"}.
- Points de l'axe espacés de `pas_m` (± 0,5 m), sans saut.
- `aiguillages` : `type`, `voie`, `cote` dans les valeurs ci-dessus ; une bretelle
  a `voie` 0 et ses deux PK ; PK hors de l'axe seulement avec `hors_axe`.
- `signaux` : `voie` ∈ {1, 2}, `sens` ∈ {1, 2}.
- `configuration` présente pour les 3 stations du prototype ; sorties à moins de
  250 m du centre ; `voies_a_quai` ≥ 2.
- Ligne 6 (`test_ligne6.py`) : 10 stations dans l'ordre, 4,4–5,1 km entre Nation et
  Place d'Italie, interstations 350–900 m, sections contiguës de types admis, un
  `pont` (Pont de Bercy, Seine) entre Bercy et Quai de la Gare, Quai de la Gare /
  Chevaleret / Nationale aériennes, environnement non vide et < 3 Mo, trajets M6.
