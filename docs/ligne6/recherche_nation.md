# Recherche : station Nation (ligne 6), éclairage et voie des stations souterraines

Agent « Nation », décembre 2026. Ce qui est **fidèle** vient d'une source citée ; ce qui
est **ressemblant / estimé** est un choix raisonnable faute de source précise.

## Sources consultées

| Source | Ce qu'on y trouve |
|---|---|
| [fr.wikipedia — Nation (métro de Paris)](https://fr.wikipedia.org/wiki/Nation_(m%C3%A9tro_de_Paris)) | quai en îlot central encadré par deux voies, seule station de Nation en alignement droit, voûte elliptique peinte en blanc, style « Mouton » à deux bandeaux, carreaux alignés uniques, entourages de trémies carrelés, cadres gris, sièges Motte blancs ; boucle terminale (arrivée sous l'avenue du Bel-Air, départ sous l'avenue Dorian) |
| [fr.wikipedia — Ligne 6](https://fr.wikipedia.org/wiki/Ligne_6_du_m%C3%A9tro_de_Paris) | exploitation de la boucle (heures de pointe : toute la boucle ; heures creuses : retournement, le tunnel Dorian-Picpus sert de garage), pistes striées |
| [fr.wikipedia — Métro sur pneumatiques](https://fr.wikipedia.org/wiki/M%C3%A9tro_sur_pneumatiques) | pistes en poutrelles d'acier (ligne 6 : surface lisse ou crénelée), rails de sécurité à écartement normal (retour du courant, appui en cas de crevaison), barres de guidage = rails latéraux verticaux qui amènent aussi le courant |
| OpenStreetMap, API (© contributeurs OSM, ODbL), emprise 2,3940–2,3990 E / 48,8473–48,8492 N | quai ligne 6 `railway=platform` way 616555532 (niveau −2) : polygone d'environ **76 × 6,4 m** ; voies 1249820122 (départ, arrêt « ref 1 ») et 1249820123 (arrivée, « ref 2 ») à environ **8,0–8,3 m** d'entraxe ; boucle way 371959798 reliée au bout ouest de la voie de départ et, par l'aiguille 5829071581, à la voie vers Picpus ; jonction (nœud 8566962341, ≈ 11 m à l'est du quai) entre la voie d'arrivée et une voie de raccordement (ways 1382742124/1382742123) vers les lignes 1/2 ; couloir `level=-1` (way 383788600) qui part au-dessus du bout est du quai vers l'ascenseur du RER ; **aucun `highway=steps` ne touche le quai ligne 6** (escaliers du quai non cartographiés) |
| Photos Commons de Chabe01 (CC BY-SA 4.0) `data/raw/references/nation/nation_01/02/04.jpg` | deux trémies descendantes au milieu du quai (parapets en carreaux beiges, main courante, intérieur en carreaux blancs) ; **escalier montant au fond du quai, dans l'axe** ; luminaires blancs séparés sous une longue poutre-goulotte noire au-dessus des bords de quai, tiges de suspension sombres ; voûte blanc cassé tachée ; sol gris foncé, bande blanche de bord de quai et bande podotactile beige ; voie très sombre (traverses, pistes et barres presque noires) ; panneaux crème à filet bleu avec flèche et pastilles « M 1 2 9 », panneaux « RER A » |

## Fidèle (source)
- Quai central entre deux voies, station droite, voûte elliptique peinte, carreaux beiges alignés, style Mouton à deux files de luminaires (Wikipédia, photos).
- Largeur du quai **6,5 m** (polygone OSM 616555532, 6,4 m ; entraxe OSM 8,0–8,3 m → 5,3–5,6 m ; on garde la mesure directe du polygone).
- Deux trémies descendantes vers la correspondance (photos) ; un escalier montant au bout est (photo nation_01 ; couloir OSM de niveau −1 au-dessus du bout est du quai).
- Boucle de retournement : les voies continuent au-delà du quai ouest (OSM 371959798) → **pas de heurtoir ni de mur de fond** au bout de Nation.
- Voie sombre : pistes d'acier, rails de sécurité Vignole à 1,435 m, barres de guidage latérales (750 V), traverses encrassées (photos, Wikipédia).

## Seulement ressemblant / estimé
- Positions exactes des trémies le long du quai (−0,42 et +0,34 du demi-quai) : **estimées sur photos** (escaliers absents d'OSM).
- Cotes de la voie : semelle de piste 23 cm, champignon 62 mm, barre de guidage 6 × 10 cm à 1,29 m de l'axe : ordre de grandeur, aucune cote officielle publique trouvée.
- Pictogrammes : pastilles rondes colorées avec le numéro et « RER » + anneau rouge, **redessinés** (aucun logo ni police officiels, police libre Atkinson Hyperlegible).
- Éclairement : réglé pour reproduire la valeur des photos (carrelage blanc ≈ gris clair, voûte blanc cassé), pas une mesure en lux.
- La voie de raccordement vers les lignes 1/2 (OSM) n'est pas dessinée au-delà du départ d'aiguille déjà présent.

## Causes communes corrigées (toutes les stations souterraines)
| Défaut vu | Cause | Correction |
|---|---|---|
| Murs et voûte presque blancs | `LUM_STATION` 1,1 × hémisphère 0,72 + reflets de Fresnel rasants + épaule à 0,8 : un carreau blanc sortait à ≈ 0,85 linéaire | `LUM_STATION` 0,62, hémisphère 0,6–1,0, reflets × 0,35, épaule à 0,62 ; phares atténués en station ; adaptation de l'œil (uniforme `exposition`) |
| Bande blanche au plafond | rampe Mouton = caisson gris clair ACIER (reflets) + ruban émissif continu, prolongée sur 35 m au-delà du quai | poutre noire mate, boîtiers, diffuseurs séparés ; luminaires seulement le long des quais |
| Vide noir à gauche, voies qui flottent | au-delà des bouts d'un quai central à trémies, le sol n'était posé que sous les voies | sol de voie continu d'un piédroit à l'autre hors des quais |
| Rails trop blancs et épais | pistes en caisson plein de 25 × 18 cm gris clair, reflet « champignon poli » fort | semelle mince claire sur âme sombre, rails et barres sombres, reflet réduit |
| ARRÊT lumineux, poteau sur la voie qui traverse le panneau | panneau émissif sans ambiance ; poteau partant du radier (Y_SOL) à 0,35 m du nez, boîte plus épaisse que le panneau | panneau mat ; console au piédroit (quai central) ou poteau posé sur le quai, derrière le panneau, ≥ 1,6 m de l'axe |
| Câbles blancs pendants | tiges de suspension de la couleur du bandeau clair | tiges sombres |
| Traverses claires d'un côté, sombres de l'autre | une seule face verticale par traverse, tournée vers le train d'une voie : l'autre voie montrait son dos | deux faces par traverse, teinte sombre |
| Plaque du nom de travers | posée suivant la normale de l'ellipse à 2,5 m (inclinée de 25°) | plaque verticale contre le piédroit |
