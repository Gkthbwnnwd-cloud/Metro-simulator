# Contrat : le monde 3D (tunnels, stations, rame vue de la cabine)

Agent Environnement 3D. Dossiers : `world/` (sauf `world/track/line_data.gd`, fourni),
`trains/`, `assets/textures/`.

## Contraintes

- Rendu **Compatibilité** (web, WebGL 2 sur iPhone) : pas de SSR, SSAO, SDFGI,
  brouillard volumétrique. Brouillard de profondeur et glow autorisés.
- Géométrie **générée par code** (`ArrayMesh` / `SurfaceTool`) à partir de `LineData`
  et `Trajet`. Pas de modèle importé.
- Éclairage : un shader commun `world/environment/monde.gdshader` (éclairage simulé :
  lumière ambiante par zone + phares de la rame via uniformes globaux + parties
  émissives). Peu ou pas de `Light3D` (coût et limites sur mobile).
- Performance visée : 60 images/s sur iPhone 13 dans Safari. Morceaux de 50 m,
  seulement ±400 m chargés autour du train, construits sur plusieurs images.
- **Accessibilité (charte)** : bord de quai = bande lumineuse épaisse ; repère d'arrêt =
  grand panneau lumineux bien visible ; nom de la station en très grand sur les murs ;
  le tunnel est sombre mais jamais noir (`luminosite_tunnel`).

## Interface `world/monde.gd` (`class_name Monde`, `extends Node3D`)

```gdscript
func construire(trajet: Trajet) -> void          # trajet.ligne : LineData
func mettre_a_jour(r_tete: float, delta: float, etat: Dictionary) -> void
# etat : vitesse_ms, portes_etat (Portes.Etat), portes_cote ("droite"/"gauche"), phares_forts (bool)
func regler(reglages: Dictionary) -> void        # luminosite_tunnel, puissance_phares, economie_batterie, secousses_camera
func camera_cabine() -> Camera3D
func zone(r_tete: float) -> String               # "tunnel", "station" ou "air_libre"
func definir_distance(m: float) -> void          # distance de chargement (qualité graphique)
func positions_lampes() -> PackedVector3Array    # lampes de tunnel (éclairage)
func signaux() -> Array                          # signaux posés (logique : étape 2)
```

La rame du joueur suit `trajet.transform(r)` : la tête est à `r_tete`, la caméra à la
place du conducteur (≈ 1,9 m au-dessus du rail, 1 m derrière la tête, à gauche de l'axe
de la rame comme une vraie cabine MP89). Légères oscillations de caisse selon la vitesse
et les courbes (désactivables : `secousses_camera`).

## Ce qui est attendu pour le prototype 1A

- Tunnel maçonné à deux voies (voûte), pistes de roulement + rails de sécurité + barres
  de guidage latérales (alimentation) pour le roulement sur pneus, chemins de câbles,
  lampes de tunnel régulières, niches de sécurité, panneaux de PK.
- Stations « classiques » : voûte elliptique, carrelage blanc biseauté (shader),
  quais latéraux ou central selon les données, bande lumineuse de bord de quai,
  repère d'arrêt lumineux, nom de station (police Atkinson Hyperlegible), bancs et
  sièges simples, éclairage fort.
- Terminus : fin de voie au-delà de l'arrière-gare avec heurtoir lumineux.
- Intérieur de cabine minimal : bas du pare-brise, montants, pupitre sombre.

## Ligne 6 : styles des stations souterraines (vague 2)

Données : `data/lines/M6_stations_style.json` (une entrée par station souterraine, d'après
`docs/ligne6/stations/*.md` ; `defaut` + surcharges ; `tunnel` ; `directions` des écrans).
Lecteur : `world/station/style_station.gd` (`class_name StyleStation`). Une ligne **sans**
fichier `<ligne>_stations_style.json` (ligne 1) garde exactement le décor historique
(`DecorsStation.decor()`).

```gdscript
StyleStation.pour(ligne_id: String, station: Dictionary) -> Dictionary  # style résolu (toutes les clés)
StyleStation.de_zone(ligne_id: String, z: Dictionary) -> Dictionary     # idem, mis en cache dans z["style"]
StyleStation.ajuster_plan(plan: PlanLigne) -> void   # À APPELER à la fin de PlanLigne._init (ou juste après)
StyleStation.tunnel(ligne_id: String) -> Dictionary  # {c_mur, c_radier, suintements} ou {}
```

**Demande à l'agent « tracé / morceaux »** : `M6.json` décrit Nation en `type_quai: "lateral"`
alors que la fiche (et la réalité) donne un **quai central** de 7 m. Le style le corrige :
`StyleStation.ajuster_plan(self)` en dernière ligne de `PlanLigne._init` rend la zone centrale,
règle `ecart` (3,2 m par voie) et les marges. Sans cet appel, Nation est dessinée avec deux
quais latéraux (aucune erreur). Côté conduite, `cote_quai_sens2` de Nation devrait être
« gauche » (quai central).

Cotes : voûte elliptique 14,14 m (demi-largeur 7,07 m, `demi_largeur` du style) × 5,90 m
au-dessus des pistes (naissance 1,0 m, flèche 4,9 m : profil commun avec les tympans).
Voûte « peinte » : piédroits carrelés jusqu'à `hauteur_carrelage`, enduit clair au-dessus.
Bandeaux : `classique` (ligne 1), `motte` (caisson coloré), `gaudin` (luminaire blanc qui suit
la voûte), `mouton` (rampes suspendues sous capot), `tubes` (tubes nus suspendus).

### Construire un quai sans voûte (stations aériennes)

`st` = `StyleStation.de_zone(b.plan.ligne.id, z)` ; `b` : le `Balayage` du morceau ; `z` : la zone.

```gdscript
SectionStation.construire_quais(b, z, st)          # sol, nez, bande claire, bande d'éveil, bouts
SectionStation.reperes(b, z)                       # marques et panneaux d'arrêt des deux sens
SectionStation.noms_sans_voute(b, z, x_mur, y, st) # plaques du nom sur des murs plans en ±x_mur
MobilierStation.construire_sans_voute(b, z, x_mur, st) # sièges, assis-debout, écrans + horloges, poubelles
AffichesStation.dessiner_affiche(b, t, demi_l, demi_h, creux, amb, k) # affiche originale n° k sur le repère t
AffichesStation.dessiner_plan(b, t, demi_h, creux, amb, station)      # plan de ligne original
Signaletique.suspendu(parent, m, centre, face, texte, h, fond, encre, amb, y_plafond) # panneau suspendu
Signaletique.horloge(m, centre, face, rayon, amb)
Voyageurs.construire(b, z, entraxe)
```

Repère `t` des affiches : x le long du mur, y vers le haut, z vers le public, origine au centre
(`creux` = 0 sur un mur plan). Les accès (`AccesStation`) et les détails (`DetailsStation`,
`RatsVoie`) supposent une voûte : ne pas les appeler sans voûte.

### Matériau ajouté : `MaillageMonde.CARRELAGE_ALIGNE` (COLOR.a = 1/16)

Carreaux plats carrés de 10 cm **alignés en grille** (Nation), dessinés par le shader sans
texture (joints, chanfrein, variation de teinte ; aucune texture de plus : ≤ 16 conservées).
Le shader décode désormais `COLOR.a × 16` : les matériaux existants (multiples de 1/8) gardent
leur valeur ; les valeurs impaires de 1/16 sont réservées aux matériaux ajoutés.
À reporter dans le tableau de `docs/contrats/rendu.md` (agent Rendu).

### Détails de vie (ligne 6)

Affiches originales (8 dessins inventés : formes + textes), plans de ligne originaux, panneaux
« Sortie » / « Correspondance » suspendus (texte du style), escaliers montants le long du mur
vers un palier sombre, débouchés en plein cintre (rouges à Daumesnil), trémies à parapets
carrelés au milieu du quai central de Nation, distributeurs verts, écrans « prochains passages »
(deux temps, textes originaux) avec horloge, extincteurs, poubelles, papiers, une bouteille sur la
voie et 2-3 rats par station (nœud `Rats`, `RatsVoie`, animés dans `_process`).

## Ligne 6 : air libre (viaduc, pont de Bercy, extérieur, ciel, météo) — vague 2

Agent Air libre. Dossiers : `world/viaduc/`, `world/exterieur/`, `world/environment/`
(ciel, météo, précipitations), `world/morceaux/`, `world/track/line_data.gd`.

### Données et découpage

- `LineData` lit `sections`, `franchissements`, `stations_aeriennes`, `axe.sol` :
  `section(pk) -> String` ("tunnel", "tranchee", "rampe", "viaduc", "pont" ; "tunnel" sans
  données, ligne 1), `section_a(pk) -> Dictionary`, `air_libre(pk) -> bool`, `sol(pk) -> float`.
- `PlanLigne.decouper` coupe aussi aux limites de sections. Types de pièces : `tunnel`,
  `station`, `quai` (souterrain, agent Stations), `station_aerienne` (`StationAerienne`),
  `viaduc` (`SectionViaduc`), `pont` (`PontBercy` + `PontBercyRoutier`), `tranchee` / `rampe`
  (`SectionTranchee`). Têtes de tunnel : `plan.portails` ({pk, vers_ext}), `Portail`.
  Les zones portent `air_libre` et `situation` ; pas de tympan de voûte à l'air libre.
- `StyleStation.ajuster_plan(self)` est appelé à la fin de `PlanLigne._init`.

### Éclairage (shader commun, ajouts)

`#include "res://world/environment/air_libre.gdshaderinc"` + un bloc avant le tramage :
- `UV2.x` ∈ ]1, 2] : part de lumière du jour (2 = plein air ; 1 → 2 sur 60 m dans le tunnel
  derrière une tête) ; ]2, 3] : sous un abri (2,75 verrière, 2,4 marquises de Bel-Air).
  Constantes `PlanLigne.AMB_AIR`, `AMB_ABRI`, `AMB_MARQUISE`.
- Matériau EMISSIF avec `UV2.y < 0` : lampe allumée seulement la nuit (lanternes, réverbères,
  phares des voitures, fenêtres des péniches) ; `OutilsAirLibre.LAMPE_NUIT`.
- Uniformes de matériau (pas de globaux) réglés par `MeteoMonde` sur tous les matériaux
  inscrits (`MeteoMonde.inscrire(mat)`) : soleil_dir, soleil_couleur, ciel_couleur,
  sol_couleur, brume_couleur, brume_densite, nuit, mouille, neige_sol.
- Ne pas employer `k_amb ≠ 1` dans `Balayage.ruban` à l'air libre (2,75 × 0,4 ≈ 1,1 = presque noir).

### API `Monde` ajoutée

```gdscript
func zone(r_tete) -> String            # "station" le long d'un quai, "air_libre" sur tranchée/rampe/viaduc/pont, sinon "tunnel"
func regler_meteo(heure_s: float, meteo: String) -> void  # "soleil","nuageux","pluie","neige","nuit" (nuit auto selon l'heure)
func adherence() -> float              # tête à l'air libre : 1,0 sec / 0,7 pluie / 0,5 neige ; tunnel : 1,0
func meteo() -> MeteoMonde             # nuit(), pluie(), neige(), heure_s, parametres
func exterieur() -> Exterieur
# mettre_a_jour : etat peut porter heure_jeu_s (s) et meteo (le soleil suit l'heure du jeu)
```

Défaut : 14 h, soleil. Le ciel (`ciel.gdshader`, fond `BG_SKY`) s'allume en plein air et
quand une tête de tunnel est droit devant ; fond noir sinon. Portée de la caméra 1 900 m
quand le ciel est visible. Pluie et neige : particules CPU sous la caméra et gouttes sur le
pare-brise (`Precipitations`), seulement en plein air.

### Extérieur (`world/exterieur/`)

`Exterieur` : tuiles de 200 m (`TuileExterieur`) construites par étapes (4 ms par image) à
moins de 600 m de la caméra dès que l'air libre est à moins de 900 m, libérées à 850 m ;
cachées au fond des tunnels. Contenu : sol IGN (creusé au droit des tranchées), rues et
trottoirs, espaces verts, voies ferrées, berges, réverbères, arbres (MultiMesh, 2 modèles),
immeubles (`BatimentsExterieur` → `facade.gdshader` : fenêtres, rez-de-chaussée, balcons,
toits en zinc / mansardes, fenêtres allumées la nuit). Détails visibles à 450 m, immeubles à
1 600 m. `LointainExterieur` : Seine (`eau.gdshader`) prolongée à 1,7 km, quais hauts,
rangées d'immeubles des rives, ponts voisins (silhouettes, positions approximatives),
péniches, anneau d'horizon. `CirculationExterieur` : 64 voitures, 36 piétons.

### À brancher par le chef de projet

- Physique : `monde.adherence()`.
- Heure : passer `heure_jeu_s` dans `etat` de `mettre_a_jour` (ou `regler_meteo`).
- La cabine (`trains/cabine.gd`) garde son ambiance de tunnel : à l'air libre elle reste
  sombre (à régler côté rame : `AMB` ≥ 2 quand `zone() == "air_libre"`).

