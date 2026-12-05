# Recherche : conducteur à pied, terminus, voyageurs, personne malvoyante (agent PIÉTON, 12/2026)

## Fidèle (source)

- **Nation, terminus de la ligne 6 en boucle.** Aux heures de pointe, les rames font toute la
  boucle (Nation → Picpus par les tunnels de boucle) ; aux heures creuses, une partie des
  rames est garée dans les tunnels de la boucle et les rames font demi-tour sur les deux voies
  du quai central : le changement de cabine à quai à Nation est donc réaliste en heures
  creuses. Sources : https://fr.wikipedia.org/wiki/Nation_(m%C3%A9tro_de_Paris),
  https://fr.wikipedia.org/wiki/Ligne_6_du_m%C3%A9tro_de_Paris
- **Atelier de maintenance : Italie** ; Kléber, à l'ouest, est le terminus technique de la ligne.
  Une rame « qui part au dépôt depuis Nation » n'est donc pas réaliste : le garage se fait dans
  la boucle. Ce n'est pas mis en jeu. Source : article Ligne 6 ci-dessus.
- **Guider une personne aveugle ou malvoyante** : proposer son aide sans l'imposer, se
  présenter, laisser la personne prendre le bras, ne jamais tirer ni toucher la canne, décrire
  la porte (« la porte est devant vous, une marche ») ; la personne laisse souvent descendre
  la foule avant de monter, et repère le bord de la porte avec la canne. Sources :
  - Unadev, « Savoir-être, savoir guider » : https://unadev.com/wp-content/uploads/2024/06/plaquette-unadev-savoir-etre-savoir-guider-hd.pdf
  - Fédération des Aveugles et Amblyopes de France, technique de guide :
    https://aveuglesdefrance.org/app/uploads/2026/03/FEDE-TechniqueDeGuide-A5-2025-Accessible.pdf
  - RATP, accessibilité aux voyageurs déficients visuels : https://www.ratp.fr/accessibilite/deficient-visuel
  - Fédération française des associations de chiens guides : https://www.chiensguides.fr
  - INCA (Institut national canadien pour les aveugles), guide pour les transporteurs.
- **Courant de traction 750 V continu**, coupure demandée au PCC avant de descendre sur la voie.
  Source : article Ligne 6 (alimentation) et pratiques générales du métro sur pneus.

## Seulement ressemblant / estimé

- Niches de refuge tous les 50 m, côté alterné : espacement tiré du dessin de l'agent DÉCOR,
  aucune source publique RATP trouvée.
- Affluence par station (poids de Nation 3,0 à Bel-Air 0,45) et profil horaire : estimés.
  Le jeu de données « Trafic annuel entrant par station du réseau ferré » (RATP, data.ratp.fr
  / data.gouv.fr) n'a pas pu être téléchargé (réseau bloqué).
- Débit d'une porte (1,1 voyageur/s, plus en foule), voyageurs qui retiennent une porte (35 %
  des fermetures en foule) : estimés.
- Personne malvoyante : vitesse 0,45 m/s, 2 s pour repérer la porte, 2,5 s pour monter : estimés.
- Battement au terminus (1,5 intervalle, entre 3 et 8 min), durées du café, des collègues, du
  repas (relève) : estimés. Le local du personnel n'est pas dessiné : les activités sont dites.
- Gilet, badge : dits à la voix seulement. Lampe : phares de la scène réutilisés.
- Voyageurs : maillages rigides qui oscillent en marchant, pas de vraie animation de squelette.
- Bruits (porte de cabine, verrou, café, chasse d'eau, sonnerie de départ) et annonces de quai :
  créés par le code, textes originaux, aucune voix ni aucun son officiel.

## Deuxième vague (agent PIÉTON 2, décembre 2026)

Demandes du joueur (test sur iPhone 13) : sortie de cabine simple et fluide à tout moment une
fois la rame arrêtée, vue claire à pied (rame d'en face et bas du décor noirs à Corvisart),
déplacement « façon Roblox » (petit personnage vu de dos, joystick réactif, vue au doigt),
pas réguliers, voyageurs qui ne cachent pas la vue, Nation : aller à pied sur l'autre voie.

### Fidèle (source)
| Point | Valeur retenue | Source |
|---|---|---|
| Vitesse de marche | 1,4 m/s (≈ 5 km/h) | [Wikipédia — Preferred walking speed](https://en.wikipedia.org/wiki/Preferred_walking_speed) (≈ 1,42 m/s) |
| Cadence de marche | ≈ 1,9 pas/s à 1,4 m/s (foulée 0,74 m) | 112–118 pas/min à 1,32 m/s : [PMC10884095](https://pmc.ncbi.nlm.nih.gov/articles/PMC10884095), [PMC3689417](https://pmc.ncbi.nlm.nih.gov/articles/PMC3689417/table/T2), [PMC1866234](https://pmc.ncbi.nlm.nih.gov/articles/PMC1866234/table/T1) |
| La cadence monte avec la vitesse | marche lente moins de pas, course ≈ 2,6 pas/s | mêmes études (95–101 pas/min lent, 126–141 rapide) |
| Nation : quai central entre les deux voies de la boucle | traversée du quai vers l'autre voie, deux trémies au milieu, escalier montant au bout est | [Wikipédia Nation](https://fr.wikipedia.org/wiki/Nation_(m%C3%A9tro_de_Paris)), OSM way 616555532 (voir `recherche_nation.md`) |
| Rail de guidage sous 750 V, rame qui arrive | dangers gardés à pied | [Wikipédia — Métro sur pneumatiques](https://fr.wikipedia.org/wiki/M%C3%A9tro_sur_pneumatiques) |
| Salle d'une MP89 éclairée en service | baies latérales claires vues du quai (plus de bande noire) | photos Commons des MP89CC à quai (aucune image copiée) |
| Gilet orange haute visibilité du personnel sur les voies | personnage en gilet orange à bandes réfléchissantes | règle générale des EPI ferroviaires (EN ISO 20471) |

### Seulement ressemblant / estimé
- Course à 3 m/s (joystick au bord), foulée 1,15 m : ordre de grandeur, pas de source précise.
- Caméra à la 3e personne (4 m derrière, 1,45 m de pivot, plongée 0,17 rad, champ 80°) : réglage de jeu, choisi pour que le personnage soit bien visible (≈ la moitié de la hauteur de l'écran) et que la caméra reste sous les poutres et luminaires suspendus des quais souterrains (3,15 m au-dessus des pistes ; à Nation la poutre noire à 3,5 m cachait le personnage). Trop serré (moins de 1 m) : vue depuis la tête, comme dans les jeux à la 3e personne.
- Sons de pas recréés par code (talon + semelle, grains de ballast, résonance de tôle) : ressemblants, aucune prise de son réelle.
- Lumière d'appoint à pied (0,22, portée 30 m) : choix de lisibilité pour un joueur malvoyant (pas une mesure en lux).
- Trémies de Nation : marches (12 × 18 cm) et couloir du bas suivent le décor existant ; le couloir s'arrête à une baie sombre (correspondance non dessinée).
- Sortie en ligne (sans quai) : la coupure du courant est demandée d'office et l'on descend à la confirmation (règle de sécurité réelle, délai du PCC simulé).

### Causes communes corrigées
| Défaut vu | Cause | Correction |
|---|---|---|
| Côté des rames noir la nuit à Corvisart (et aux autres stations aériennes) | `RameExterieure` / `RamePieton` arrondissaient l'ambiance à 0 / 1 / 2 : l'abri éclairé (2,75) était perdu | `RameExterieure.ambiance_maillage` : quarts de 0 à 3 (abri, marquise, portails gardés) |
| Grande bande noire le long des rames (toutes stations) | baies latérales en `C_VITRE` presque noire, à 1 m de l'œil | baies « salle éclairée » (`C_VITRE_SALLE` + émission), jupe gris anthracite |
| Bas du décor presque noir à pied | éclairage pensé pour la cabine | lumière d'appoint douce autour de l'œil quand on est à pied (`appoint`, monde.gdshader), 0 en cabine |
| Vue bizarre, voyageurs dans la caméra | 1re personne à 1,65 m, flâneurs immobiles sans collision | 3e personne qui suit sans traverser les murs ; voyageurs qui s'écartent (1,3 m) et cachés s'ils sont entre caméra et personnage ; flâneurs immobiles cachés à pied |
| Pas bizarres | un seul échantillon par sol, hauteur et volume tirés au hasard, pas posés à la distance (même en glissant) | 4 variantes alternées, volume fixe par sol, cadence liée à la vitesse réelle |
| Trou au milieu du quai de Nation | le sol du piéton ignorait les trémies du quai central | parapets (murs visibles), escaliers praticables |
