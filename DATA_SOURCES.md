# Sources des données

Toutes les données géographiques du jeu sont produites par `tools/data_pipeline/`
(script principal : `python3 tools/data_pipeline/construire_ligne.py`). Les
téléchargements bruts sont mis en cache dans `data/raw/` (non versionné) ; avec
`--hors-ligne`, le script se relance à partir de ce cache, sans réseau.

## Ligne 1 — `data/lines/M1.json`

### OpenStreetMap

- **Contenu utilisé** : relations `route=subway` `ref=1` (réseau « Métro de Paris »)
  n° 3328692 (La Défense → Château de Vincennes) et 123784 (sens inverse),
  `route_master` 3328695 ; voies `railway=subway` (géométrie, tags `tunnel` /
  `bridge`), points d'arrêt (`stop_position`) et quais (`railway=platform`,
  `public_transport=platform`) des 25 stations ; voie d'accès aux ateliers de
  Fontenay au-delà de Château de Vincennes ; aiguillages (`railway=switch`,
  jonctions de voies), traversées (`railway=railway_crossing`), signaux
  (`railway=signal`), bouches (`railway=subway_entrance`), escaliers / escaliers
  mécaniques au niveau des quais et zones d'arrêt (`public_transport=stop_area`)
  des stations du prototype.
- **Accès** : API OSM 0.6, `https://api.openstreetmap.org/api/0.6/`
  (`relation/<id>/full.json`, `map.json?bbox=…` autour de chaque station et des
  terminus, et 20 tuiles `carte_interstation_*.json` de ±170 m posées par
  `reseau_voies.py` là où l'itinéraire sortait des tuiles existantes, pour avoir
  toutes les voies raccordées à la ligne). Les serveurs Overpass (overpass-api.de, overpass.kumi.systems,
  overpass.private.coffee) étaient injoignables le jour de l'extraction.
- **Date de récupération** : 28 novembre 2026.
- **Licence** : Open Database License (ODbL) 1.0 —
  « © les contributeurs d'OpenStreetMap », https://www.openstreetmap.org/copyright.
  `M1.json` est une base dérivée : elle reste sous ODbL.

### Île-de-France Mobilités (IDFM)

- **Jeu de données** : « Horaires prévus sur les lignes de transport en commun
  d'Île-de-France (GTFS Datahub) » (`offre-horaires-tc-gtfs-idfm`),
  https://data.iledefrance-mobilites.fr/explore/dataset/offre-horaires-tc-gtfs-idfm/
- **Fichier** : `https://eu.ftp.opendatasoft.com/stif/GTFS/IDFM-gtfs.zip` (145 Mo).
  Fichiers lus : `routes.txt`, `trips.txt`, `stops.txt`, `stop_times.txt`,
  `transfers.txt` ; extrait utile mis en cache dans `data/raw/idfm/desserte_ferree.json`.
- **Utilisation** : noms officiels des 25 zones d'arrêt de la ligne 1 et
  correspondances (lignes de métro, RER A–E et tramway desservant la même zone
  d'arrêt, ou une zone de même nom reliée par `transfers.txt`, ex. Châtelet ↔
  Châtelet - Les Halles). Transilien et bus exclus.
- **Date de récupération** : 28 novembre 2026.
- **Licence** : « Licence Mobilités » (indiquée sur la fiche du jeu de données IDFM).
  Pour mémoire, le « Référentiel des arrêts » IDFM est sous Licence Ouverte v2.0
  (Etalab) ; il n'a pas pu être téléchargé (connexion coupée) et n'est pas utilisé.

## Ce qui est mesuré et ce qui est ESTIMÉ (ligne 1)

Mesuré dans OSM :
- tracé en plan : axe = voie 1 OSM (itinéraire 3328692) lissée (filtre gaussien
  σ = 8 m), décalée d'un demi-entraxe vers la gauche, rééchantillonnée tous les
  5 m ; projection Lambert-93 (EPSG:2154), origine (651 000 ; 6 863 000) ;
- PK des stations : milieu des quais OSM projeté sur l'axe (ou, si les quais OSM
  sont absents ou d'emprise invraisemblable, point d'arrêt OSM : Concorde,
  Louvre - Rivoli, Saint-Paul, Château de Vincennes — marqués `estime.pk`) ;
- type de quai : position des quais par rapport aux voies (central à La Défense
  et à Esplanade de La Défense, latéral ailleurs) ;
- courbes : ajustement de cercle (moindres carrés) sur une fenêtre glissante de
  50 m (11 points), regroupement des points de même sens et de rayon ≤ 1 500 m ;
- tronçons hors tunnel (pont de Neuilly, Bastille) : tags `tunnel` / `bridge` ;
- voies au-delà des terminus : arrière-gare de La Défense (voie de l'itinéraire
  à l'ouest du quai), voie d'accès aux ateliers de Fontenay (≈ 1,85 km).

- aiguillages (`aiguillages`, 17 appareils) : graphe des voies `railway=subway`
  de toutes les tuiles ; un appareil = nœud d'une voie principale de degré ≥ 3 ou
  tagué `railway=switch`. La voie déviée est suivie : si elle rejoint l'autre voie
  principale en 12 à 160 m sans rebroussement (écart de PK ≥ 0,6 × longueur),
  c'est une bretelle ; sinon une aiguille simple, classée d'après les tags
  (`service=yard` ou nom « Atelier » → atelier, `ref` d'une autre ligne →
  raccord, `service=siding/spur/crossover` → voie de service). Bretelles à
  La Défense (arrière-gare, 2), Esplanade, Charles de Gaulle - Étoile, Château de
  Vincennes ; accès en V à l'atelier depuis Les Sablons ;
  accès aux ateliers de Porte-Maillot ; raccord M9 à Franklin D. Roosevelt.
  Aucun nœud `railway=railway_crossing` sur les voies de la ligne 1 ni entre elles. La couverture OSM est
  incomplète (nombreuses communications réelles absentes, surtout à l'est) ;
- signaux (`signaux`, 26) : nœuds `railway=signal` des deux itinéraires, sens
  d'après `railway:signal:direction` et l'orientation de la way ; tous entre
  PK ≈ 1 080 et 8 500 (aucun sur la section du prototype). État actuel d'OSM ;
- configuration des stations du prototype (`stations[].configuration`) : quais
  OSM (voie, côté, longueur), voies à quai, débouchés des escaliers au niveau
  des quais, bouches en surface (membres de la zone d'arrêt), tags wikidata /
  wikipedia / ref RATP-STIF, façades de quai (`barrier=platform_doors`).
  Longueurs de quai OSM discordantes : Saint-Mandé 104,6 m (surfaces) contre
  97–200 m (lignes) ; Bérault `length=80` contre 158 m d'emprise ; Château de
  Vincennes : quais en lignes de 261 m, non plausibles. `longueur_quai_m` reste
  donc à 90 m (estimé) pour les trois.

Estimé (champ `estime: true` et `methode` dans le JSON) :
- **limites de vitesse** : 70 km/h maximum ; en courbe v = 3,6·√(0,65·R) arrondi
  aux 5 km/h inférieurs (minimum 20) ; 30 km/h dans les zones terminus
  (quai + 50 m) ; retours à 70 km/h de moins de 60 m entre deux courbes supprimés.
  Ce ne sont PAS les vitesses réelles d'exploitation ;
- **profil en long** : niveau du rail par station (profondeurs estimées :
  -6 à -8 m pour les stations de 1900, -10 m à La Défense, -6 m à Esplanade,
  0 m à Bastille à l'air libre), +1 m sur le pont de Neuilly, paliers de 110 m
  en station, interpolation linéaire entre ces points, pentes ≤ 40 ‰ ;
- **profondeur_m** des stations (voir ci-dessus) et **style** (« terminus »,
  « aerienne » pour Bastille, « classique » ailleurs : aucune source fiable
  sur les rénovations n'a été utilisée) ;
- **longueur_quai_m** = 90 m partout (longueur d'un train MP89 ; les emprises
  des quais dans OSM, de 35 à 260 m, ne sont pas assez précises pour conclure) ;
- **type de quai de Concorde** : aucun quai de la ligne 1 cartographié dans OSM,
  quais latéraux supposés (disposition type des stations de 1900) ;
- **arrière-gare de Château de Vincennes** : longueur de voie entre le point
  d'arrêt et le début du faisceau de l'atelier (130 m), limite supposée ;
- **époque 2010** : les correspondances sont celles du GTFS actuel, retirées des
  lignes ouvertes après 2010 à ces stations (T3a/T3b à Porte de Vincennes, 2012 ;
  T3b à Porte Maillot, 2023 ; RER E à Porte Maillot et La Défense, 2024). Le
  tracé OSM est celui d'aujourd'hui (la ligne n'a pas changé de tracé depuis 1992).
  Noms : noms IDFM actuels, sauf « La Défense (Grande Arche) » et « Porte Maillot »
  (noms d'avant 2010 ; IDFM : « La Défense », « Neuilly - Porte Maillot »).
- **aiguillages non tagués** `railway=switch` (jonctions de voies seules) :
  `estime: true` (raccord M9, voie de service de Gare de Lyon, bretelle de
  Château de Vincennes) ;
- **sorties** : position de la bouche en surface projetée sur l'axe ; le chemin
  des couloirs jusqu'au quai n'est pas cartographié (`estime.sorties_position_quai`) ;
- **façades de quai** de Bérault : présentes dans OSM aujourd'hui, présence en
  2010 non vérifiée.

## Ligne 6, tronçon Nation ⇄ Place d'Italie — `data/lines/M6.json` et `M6_environnement.json`

Script : `python3 tools/data_pipeline/construire_ligne6.py [--hors-ligne]`
(ou `construire_ligne.py --ligne M6`). Tests sans réseau : `test_ligne6.py`.
Date de récupération : 28-29 novembre 2026.

### Sources

- **OpenStreetMap** (API 0.6 ; Overpass injoignable) — **ODbL 1.0**,
  « © les contributeurs d'OpenStreetMap », https://www.openstreetmap.org/copyright.
  Relations `route=subway` `ref=6` n° 3328764 (Nation → Charles de Gaulle - Étoile,
  = sens 1 du jeu) et 123912 (sens inverse), `route_master` 3328765 ; relation
  10837211 (Seine, `natural=water`) ; 18 tuiles `carte_m6_couloir_*.json` (±330 m,
  tous les 300 m le long du sens 1), `carte_m6_nation_*.json` (boucle) et
  `carte_m6_station_*.json` (±150 m). Utilisé : voies (tags `tunnel`, `bridge`,
  `layer`), quais, aiguillages, bouches, ponts (`man_made=bridge`), bâtiments
  (`height`, `building:levels`), rues, arbres, espaces verts, berges, voies ferrées.
  `M6.json` et `M6_environnement.json` sont des bases dérivées : elles restent sous ODbL.
- **IDFM GTFS** (Licence Mobilités, cache `desserte_ferree.json` déjà présent) :
  noms officiels et correspondances (M1, M2, M9, RER A à Nation ; M8 à Daumesnil ;
  M14 à Bercy ; M5, M7 à Place d'Italie).
- **IGN RGE ALTI** via le service d'altimétrie de la Géoplateforme
  (`data.geopf.fr/altimetrie`, ressource `ign_rge_alti_wld`) — **Licence Ouverte
  Etalab 2.0** : altitude du sol (NGF-IGN69) sous l'axe tous les 5 m et grilles de
  25 m autour des parties aériennes ; cache `data/raw/ign/`.

### Mesuré (OSM / IGN)

- Tracé : voie 1 OSM (quai de départ de Nation prolongé de 100 m en arrière sur la
  boucle, puis itinéraire 3328764), même traitement que la ligne 1. **PK propres au
  tronçon** : PK 0 = 100 m avant le centre du quai de Nation, Place d'Italie ≈ PK 4 819.
- Stations, côtés et longueur des quais OSM (Nation 77,8 m, Bel-Air 76,8 m,
  Place d'Italie 75,7 m ; Dugommier 66 m et Nationale 73 m mesurés mais non retenus
  car plus courts que la rame ; ailleurs pas de quai OSM exploitable → 76 m estimé).
- `sections` d'après les tags des ways : tunnel, tranchée (Bel-Air, `layer=-1` sans
  tunnel), rampes (ni tunnel ni pont ni layer), viaduc (`bridge=viaduct`), pont
  (partie du viaduc dans la surface `man_made=bridge` « Pont de Bercy » au-dessus de
  la Seine, PK 3 185–3 345, cap ≈ 231°). Stations aériennes : Quai de la Gare,
  Chevaleret, Nationale ; Bel-Air à l'air libre en tranchée (ses quais OSM portent
  `level=1`, contradictoire avec la voie `layer=-1` : à vérifier sur photo).
- Boucle de Nation (`boucle_nation`) : voies OSM 616555536 (668 m) et 371959798
  (569 m, rayon mini ≈ 36 m au raccord), quais d'arrivée et de départ côte à côte.
  La topologie OSM ne permet pas de reconstituer l'itinéraire arrivée → départ
  (le quai de départ n'y est accessible que depuis la voie 1) : décrite telle quelle.
- Appareils : raccord M14 à Bercy, bretelle et raccord M7 à Place d'Italie,
  aiguilles de la boucle, voies vers la ligne 5 au-delà. **Aucun signal** OSM sur
  le tronçon (`signaux` vide).

### ESTIMÉ (`estime: true` et `methode`)

- Profil en long : profondeurs des stations souterraines 5,5–8 m sous le sol IGN,
  tranchée de Bel-Air 5,5 m, viaduc 7,5 m au-dessus du sol lissé, rail du pont de
  Bercy 8,5 m au-dessus du tablier routier (≈ 13,5 m au-dessus de l'eau), portails
  4,5 m sous le sol ; pentes ramenées à ≤ 40 ‰ (le viaduc est donc plus bas près
  des rampes : dégagement ≈ 3 m seulement au-dessus du quai de Bercy).
- Vitesses (70 km/h maxi, formule des courbes, 30 km/h à Nation), types des
  rampes et de la tranchée, longueur de quai par défaut (76 m), hauteurs des
  bâtiments sans `height` (3,1 m × étages + 1 m, ou valeur type), largeurs de rue
  sans `width` (lanes × 3,25 m ou valeur type).
