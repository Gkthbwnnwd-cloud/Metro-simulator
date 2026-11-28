# Problèmes connus

Légende : **bloquant** (empêche de jouer), **gênant**, **mineur**.

## Ouverts

| # | Gravité | Description | Piste |
|---|---|---|---|
| 1 | gênant | Les sons sont synthétisés : réalisme limité (traction, ambiance de quai). | Enregistrements CC0 réels à l'étape 1B. |
| 2 | gênant | Volumes relatifs des sons jamais écoutés sur iPhone. | Réglage à l'oreille après le premier essai du joueur. |
| 3 | mineur | Profil en long, limites de vitesse et profondeurs **estimés** (aucune donnée ouverte). | Voir DATA_SOURCES.md. |
| 4 | mineur | Les tests des menus et du jeu tournent dans Chromium, pas dans Safari/WebKit. | Essai réel sur iPhone. |
| 5 | gênant | À l'arrêt au repère, le panneau « STOP » est sur le côté, en partie caché par le panneau de vitesse. Le guidage vocal et la distance affichée suffisent pour s'arrêter. | Avancer le panneau ou ajouter un repère au sol (1B). |
| 6 | mineur | Luminosité des stations et halo à vérifier sur un vrai écran d'iPhone (réglée à l'œil dans Chromium). | Retour du joueur. |
| 8 | mineur | En vertical, la vue 3D est petite et le sous-titre cache la 2e ligne du panneau de la station. Le paysage reste conseillé. | Réorganiser le portrait en 1B. |
| 7 | mineur | Le nom de la station n'est pas encore écrit sur les murs dans le champ de vision à l'arrêt (il est affiché en très gros à l'écran et dit à voix haute). | 1B. |

## Corrigés

| # | Description | Correction |
|---|---|---|
| C1 | Le sous-titre de la voix couvrait toute la vue 3D (hauteur non bornée au premier affichage). | Hauteur limitée à 3 lignes, collé en bas. |
| C2 | « Limitation à … dans … mètres » répété à chaque image : la voix était saturée et le guidage arrivait trop tard. | Annonce unique par limitation (test ajouté). |
| C3 | Alerte de survitesse et freinage d'urgence presque simultanés : pas le temps de réagir à la voix. | Marges portées à +3 et +10 km/h, limite annoncée au départ. |
| C4 | Uniformes du shader créés à l'exécution : erreurs sur le web. | Déclarés dans project.godot. |
| C5 | Lecture des menus : mot et description collés (« DroitierLevier »). | Séparés par un point. |
| C6 | Fenêtres d'erreur transparentes : texte de fond visible derrière. | Fond noir opaque. |
