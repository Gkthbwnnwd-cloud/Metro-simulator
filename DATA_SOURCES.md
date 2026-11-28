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
