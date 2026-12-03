# Ligne 6 Nation → Place d'Italie : vérification station par station

Vérification du 03/12/2026 de `data/lines/M6.json` (construit par
`tools/data_pipeline/construire_ligne6.py`), comparé aux sources libres :

- **OSM** (API 0.6, relations 3328764 et 123912 relues le 03/12/2026, tuiles en cache
  `data/raw/osm/carte_m6_*`) : points d'arrêt des deux sens, quais (`railway=platform`),
  toitures des stations aériennes, tags `tunnel` / `bridge` / `layer` des voies ;
- **Wikipédia FR** (articles des 10 stations et « Ligne 6 du métro de Paris ») :
  configuration des quais, longueur conventionnelle, situation (souterraine, au sol, viaduc) ;
- **IDFM GTFS** : noms ;
- fiches `docs/ligne6/stations/*.md`.

Conventions : sens 1 = Nation → Place d'Italie (PK croissants), sens 2 = retour ;
circulation à droite, donc quai latéral = portes à **droite**, quai central = portes à
**gauche**, dans les deux sens. PK du jeu (pas les PK RATP) ; interstation = distance entre
centres de quais le long de l'axe.

## Tableau

| Station | Portes sens 1 / sens 2 | Type de quai | Longueur quai | Situation | PK (m) | Interstation depuis la précédente (m) |
|---|---|---|---|---|---|---|
| Nation | gauche / gauche : OK | central : OK (Wikipédia : « deux voies encadrant un quai en îlot ») | corrigé : 77,8 → 76,3 m (OSM, quai 616555532 seul) | souterraine : OK | **corrigé : 100,0 → 84,1** (OSM : quai en îlot et les 2 points d'arrêt de la ligne 6 à 84,0-84,2 ; l'ancien centre faisait la moyenne avec un quai de la **ligne 1**, à 22 m) | — |
| Picpus | droite / droite : OK | latéral : OK (Wikipédia) | 76 m (estimé) : OK | souterraine : OK | 589,0 : OK | corrigé : 489,0 → 504,9 (suite à Nation ; OSM, moyenne des points d'arrêt des 2 sens : 507) |
| Bel-Air | droite / droite : OK | latéral : OK (OSM + photos) | 76,8 m (OSM) : OK | tranchée (rail ≈ 5,9 m sous la rue) : OK, estimé, voir remarque | 1108,1 : OK (quais OSM) | 519,1 : OK (OSM : 520,7) |
| Daumesnil | droite / droite : OK | latéral : OK (Wikipédia : quais de 75 m) | 76 m (estimé) : OK | souterraine : OK | 1558,0 → 1557,7 (milieu des arrêts des 2 sens, écart négligeable) | 449,9 → 449,6 : OK (OSM : 450,8) |
| Dugommier | droite / droite : OK | latéral : OK (Wikipédia : 75 m) | 76 m (OSM 66 m non retenu, plus court que la rame) : OK | souterraine : OK | 2060,7 : OK (quais OSM) | 502,7 → 503,0 : OK (OSM : 508,3) |
| Bercy | droite / droite : OK | latéral : OK (Wikipédia) | 76 m (estimé) : OK | souterraine : OK (le tunnel commence 120 m après la station vers Quai de la Gare) | 2754,1 → 2753,9 (écart négligeable) | 693,4 → 693,2 : OK (OSM : 688,0) |
| Quai de la Gare | droite / droite : OK | latéral : OK (Wikipédia, « très légère courbe ») | 76 m (estimé) : OK | aérienne (viaduc, après le pont de Bercy) : OK | **corrigé : 3485,8 → 3454,9** (le point d'arrêt OSM du sens 1 est en **tête de train** ; milieu des arrêts des 2 sens ; toiture OSM 257636667 : 3414,6-3490,4, centre 3452,5) | **corrigé : 731,7 → 701,0** (OSM : 701,4) |
| Chevaleret | droite / droite : OK | latéral : OK (Wikipédia) | 76 m (estimé) : OK | aérienne (viaduc) : OK | **corrigé : 3902,3 → 3869,0** (même erreur de tête de train ; toiture OSM 1227159999 : 3832,4-3907,8, centre 3870,1) | 416,5 → 414,1 : OK (OSM : 414,2) |
| Nationale | droite / droite : OK | latéral : OK (OSM + Wikipédia) | 76 m (OSM 72,6 m non retenu) : OK | aérienne (viaduc) : OK | 4302,9 : OK (quais OSM) | **corrigé : 400,6 → 433,9** (suite à Chevaleret ; OSM : 437,4) |
| Place d'Italie | droite / droite : OK | latéral : OK (Wikipédia) | corrigé : 75,7 → 76 m (OSM : 73 m, non retenu) | souterraine : OK (tunnel à partir de PK 4619, place des Alpes) | **corrigé : 4819,2 → 4782,6** (OSM : quais 1123450011/12 et les 2 points d'arrêt à 4782,6 ; l'ancien centre faisait la moyenne avec le quai du terminus de la **ligne 5**, à 13 m) | **corrigé : 516,3 → 479,7** (OSM : 476,2) |

Longueur Nation → Place d'Italie (centre à centre) : 4719,2 → **4698,5 m**.

Noms (accents, traits d'union, apostrophe) : les 10 noms de `M6.json` (issus du GTFS IDFM)
sont **OK** : Nation, Picpus, Bel-Air, Daumesnil, Dugommier, Bercy, Quai de la Gare,
Chevaleret, Nationale, Place d'Italie.

## Sections (souterrain / air libre) : toutes OK, inchangées

| PK | Type | Contrôle |
|---|---|---|
| 0 – 864 | tunnel (boucle de Nation, Nation, Picpus) | OK |
| 864 – 1253,5 | tranchée (Bel-Air, franchissement de la coulée verte, courbe de 75 m de rayon) | OK (OSM `layer=-1` sans tunnel ; Wikipédia : « ultime tronçon aérien ») |
| 1253,5 – 2874,1 | tunnel (Daumesnil, Dugommier, Bercy) | OK |
| 2874,1 – 3068 | rampe (trémie de Bercy) | OK |
| 3068 – 3185 | viaduc | OK |
| 3185 – 3345 | pont de Bercy (160 m ; Wikipédia : viaduc de 171 m sur le pont) | OK |
| 3345 – 4508,6 | viaduc Vincent-Auriol (Quai de la Gare, Chevaleret, Nationale) | OK |
| 4508,6 – 4619,1 | rampe (place des Alpes) | OK |
| 4619,1 – 4915 | tunnel (Place d'Italie) | OK |

## Remarques

- **Côtés des portes** : aucune erreur trouvée. Seule Nation a un quai central (portes à
  gauche dans les deux sens) ; les 9 autres stations ont deux quais latéraux (portes à droite).
- **Longueur des quais** : Wikipédia donne 75 m (« longueur conventionnelle ») pour la
  ligne 6 ; le jeu garde 76 m (estimé) quand OSM ne donne pas de valeur au moins égale à la
  rame MP89CC de 5 voitures (75,4 m), pour que la rame tienne à quai.
- **Bel-Air** : Wikipédia dit la station « au niveau du sol » (par opposition aux tunnels et
  au viaduc), mais OSM la met en `layer=-1` avec des escaliers de 23 et 29 marches entre
  la rue et les quais (environ 4 à 4,5 m), et les photos montrent une tranchée vue d'une
  passerelle. On garde « tranchée », rail environ 5,9 m sous la rue (valeur estimée).
- **Origine des PK** : pour ne pas décaler tous les PK du jeu (signaux, aiguillages,
  environnement) ni invalider le cache d'altitudes IGN, les bornes de l'axe sont figées
  (`AXE_BRUT_M`). PK 0 est donc maintenant environ 84 m avant le centre de Nation (au lieu
  de 100 m) et l'axe continue environ 132 m après le centre de Place d'Italie.
- Repères de tête de train : les points d'arrêt OSM de Quai de la Gare et de Chevaleret sont
  à environ 31 m de part et d'autre du centre du quai ; la toiture OSM de chaque station le
  confirme.

## Corrections dans le code

- `tools/data_pipeline/stations.py` : `analyser()` accepte `ecart_max` (écart maximal
  quai ↔ voie) ; valeur par défaut inchangée (14 m), donc la ligne 1 n'est pas modifiée.
- `tools/data_pipeline/construire_ligne6.py` : `ECART_MAX_QUAI_M = 8 m` (écarte les quais
  des lignes 1 et 5) ; sans quai OSM, centre = milieu des points d'arrêt des deux sens
  (`_centre_depuis_arrets`) ; bornes de l'axe figées (`AXE_BRUT_M`) ; Nation : quai central
  confirmé (Wikipédia + OSM), plus marqué « estimé ». Le script tourne hors ligne
  (`--hors-ligne`) et reproduit `M6.json`.
