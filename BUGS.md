# Problèmes connus

Légende : **bloquant** (empêche de jouer), **gênant**, **mineur**.

## Ouverts

| # | Gravité | Description | Piste |
|---|---|---|---|
| 1 | gênant | Les sons sont synthétisés : réalisme limité (traction, ambiance de quai). | Enregistrements CC0 réels à l'étape 1B. |
| 2 | gênant | Volumes relatifs des sons jamais écoutés sur iPhone (nouvelles couches : joints, aiguilles, tablier du viaduc, rames croisées, décembre 2026). | Réglage à l'oreille après le premier essai du joueur. |
| 3 | mineur | Profil en long, limites de vitesse et profondeurs **estimés** (aucune donnée ouverte). | Voir DATA_SOURCES.md. |
| 4 | mineur | Les tests des menus et du jeu tournent dans Chromium, pas dans Safari/WebKit. | Essai réel sur iPhone. |
| 5 | mineur | Repère d'arrêt : marque au sol au point exact + panneau « ARRÊT » 7 m devant, visible à l'arrêt. À valider par le joueur. | Retour du joueur. |
| 6 | mineur | Luminosité des stations et halo à vérifier sur un vrai écran d'iPhone (réglée à l'œil dans Chromium). | Retour du joueur. |
| 8 | mineur | En vertical, le menu et le manipulateur couvrent une partie de la vue. Le paysage reste conseillé. | 1B. |
| 7 | mineur | Décor des trois stations (couleur des sièges et des frises) supposé, faute de source ouverte. | Photos du joueur. |
| 9 | mineur | La qualité « Automatique » n'a pas pu être mesurée sur un vrai iPhone (le navigateur de test n'a pas de carte graphique : il descend en Économie). | Essai du joueur. |
| 10 | mineur | Signaux du prototype toujours verts (aucun signal OSM sur cette section ; logique à l'étape 2). | Étape 2. |

## Corrigés

| # | Description | Correction |
|---|---|---|
| C13 | Plantage en conduite sur iPhone (retour au menu d'accueil) : mémoire des voix décodées jamais libérée. | Voix en flux, qualité auto plafonnée sur téléphone (test ajouté). |
| C14 | Erreur de script à chaque image pendant un demi-tour au terminus partiel. | Indices bornés au trajet tronqué (tests ajoutés). |
| C15 | Deux voix en même temps (clip + synthèse) et textes répétés. | File unique, chien de garde sûr, dédoublonnage (tests ajoutés). |
| C16 | Attente imposée aux portes et fautes liées aux voyageurs. | Supprimées à la demande du joueur. |
| C17 | Rame immobile sans un mot au cran T1 dans la rampe de 39 ‰ (Bercy → Quai de la Gare). | Le jeu dit de prendre un cran plus fort (test ajouté). |
| C12 | Départ de Nation : aplat brun sur la moitié gauche de la vue (massif de l'escalier de bout de quai trop large). | Massif réduit à la largeur de l'escalier ; test de vue cabine dégagée à chaque arrêt souterrain, deux sens. |
| C1 | Le sous-titre de la voix couvrait toute la vue 3D (hauteur non bornée au premier affichage). | Hauteur limitée à 3 lignes, collé en bas. |
| C2 | « Limitation à … dans … mètres » répété à chaque image : la voix était saturée et le guidage arrivait trop tard. | Annonce unique par limitation (test ajouté). |
| C3 | Alerte de survitesse et freinage d'urgence presque simultanés : pas le temps de réagir à la voix. | Marges portées à +3 et +10 km/h, limite annoncée au départ. |
| C4 | Uniformes du shader créés à l'exécution : erreurs sur le web. | Déclarés dans project.godot. |
| C5 | Lecture des menus : mot et description collés (« DroitierLevier »). | Séparés par un point. |
| C6 | Fenêtres d'erreur transparentes : texte de fond visible derrière. | Fond noir opaque. |
| C7 | Image floue : la 3D était calculée dans une petite vue puis agrandie 3 fois. | Rendu en pleine résolution dans la fenêtre principale. |
| C8 | Panneaux couvrant 80 % de l'écran. | Interface compacte : vue libre ≥ 85 % (testé). |
| C9 | Tunnel carrelé et éclairé comme une station. | Maçonnerie, tunnel noir, phares et lampes. |
| C10 | Carrelage de station « brûlé » en blanc pur. | Épaule douce dans le shader, halo réservé aux feux. |
| C11 | Station invisible au loin (fondu au noir avant la limite d'affichage). | Surfaces lumineuses épargnées, distance ≥ 300 m. |
