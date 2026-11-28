# Contrat : écran de conduite (version « grande vue »)

Agent **Interface** (dossier `ui/driving/`). Décisions du joueur du 28/11/2026 :
la vue de cabine est la priorité numéro 1.

## Règles de disposition (paysage, iPhone 13 ≈ 750 × 390 pt utiles)

- La **vue 3D occupe tout l'écran** (rendue derrière l'interface). Les panneaux couvrent
  **au plus 15 %** de la surface ; la vue libre fait **au moins 85 %**.
- **Le centre de l'écran reste toujours libre** : aucun panneau, bouton ou texte dans le
  rectangle central (de 25 % à 75 % de la largeur, de 15 % à 80 % de la hauteur), sauf les
  fenêtres d'erreur (jeu en pause), la loupe (3 s, demandée par le joueur) et le panneau Menu.
- **En haut** : bandeau fin (≤ 10 % de la hauteur), fond noir semi-transparent :
  vitesse (« 25 km/h ») · limite dans un petit rond rouge · au centre « Bérault · 388 m · quai à droite »
  · à droite petit bouton Pause. À l'approche d'une station, le nom grossit dans le bandeau
  (jamais au centre de l'écran).
- **À droite** : manipulateur compact, ≤ 12 % de la largeur : Trac. 3, 2, 1, Neutre,
  Frein 1, 2, 3, Urgence ; cran actif surligné en jaune ; crans séparés par des espaces.
  Mode simple : deux boutons compacts Avancer / Freiner à la même place.
- **En bas** : rangée fine de petits boutons à icône (Portes, Urgence, Aide, Répéter, Vue dégagée,
  Menu), mot en tout petit dessous. Appui long : le mot s'affiche en grand et est dit.
- **Plus de grande barre de sous-titres.** Les sous-titres deviennent un réglage (`sous_titres`,
  désactivé par défaut) : une ligne fine sous le bandeau du haut.

## Accessibilité (inchangé ou renforcé)

- **Zone de toucher ≥ 44 × 44 pt** pour chaque bouton et chaque cran, même si le dessin est petit.
- Contraste fort : blanc ou jaune sur noir, contour net.
- Mêmes **étiquettes** qu'avant (« Portes », « Urgence », « Aide », « Répéter », « Pause »…),
  exposées à l'accessibilité (`accessibility_name` si la version de Godot le permet).
- Toutes les annonces vocales sont conservées.
- **Vue dégagée** : masque tout, annonce « Vue dégagée activée » ; un toucher n'importe où fait
  réapparaître les panneaux (ce toucher ne déclenche rien d'autre) ; doigt sur le manipulateur
  relâché = neutre, comme d'habitude.
- **Loupe** : appui long (0,5 s) sur le bandeau du haut → vitesse, limite et distance en très gros
  pendant 3 s.

## Réglages lus (`Reglages`, voir `pont_web.md`)

`taille_interface` (`tres_petite` 0,8 · `petite` 1,0 · `moyenne` 1,25 · `grande` 1,5 ; défaut `petite`),
`transparence_panneaux` (`opaque` 1,0 · `legere` 0,8 · `moyenne` 0,6 · `forte` 0,4 = opacité du fond ;
défaut `legere`), `sous_titres` (bool), `main`, `mode_commande`.
