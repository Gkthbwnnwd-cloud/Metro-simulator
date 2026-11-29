# Contrat : écran de conduite (version « grande vue », manette à gauche)

Agent **Interface** (dossier `ui/driving/`). Décisions du joueur du 28/11/2026 :
la vue de cabine est la priorité numéro 1.

## Règles de disposition (paysage, iPhone 13 ≈ 750 × 390 pt utiles)

- La **vue 3D occupe tout l'écran** (rendue derrière l'interface). Les panneaux couvrent
  **au plus 15 %** de la surface ; la vue libre fait **au moins 85 %**.
- **Le centre de l'écran reste toujours libre** : aucun panneau, bouton ou texte dans le
  rectangle central (de 25 % à 75 % de la largeur, de 15 % à 80 % de la hauteur), sauf les
  fenêtres d'erreur (jeu en pause), la loupe (3 s, demandée par le joueur) et le panneau Menu.
- **En haut** : bandeau fin (≤ 10 % de la hauteur), fond noir semi-transparent :
  contre la manette, tachymètre à aiguille (demi-cadran 0–80 km/h, zone rouge au-delà de la
  limite) + vitesse en chiffres (« 25 km/h ») + limite dans un petit rond rouge ; au centre
  « Bérault · 388 m · quai à droite » ; au bord opposé, petit bouton Pause. À l'approche d'une
  station, le nom grossit dans le bandeau (jamais au centre de l'écran).
- **Manette (décision du joueur du 28/11/2026)** : une seule grande manette verticale,
  **à gauche par défaut** (réglage `main` = `gauche` : à droite, tout l'écran en miroir).
  Hauteur quasi totale de l'écran, colonne de toucher **≤ 14 % de la largeur**. Crans de type
  MP89CC (`physics/manipulateur.gd`) : **T4** (tout en haut, pleine puissance « très vite »),
  T3, T2, T1, **N**, F1, F2, F3, F4, puis **Urgence**, cran à part tout en bas (séparé par un
  espace, rouge, protégé : il faut descendre au moins jusqu'au milieu de son cran).
  Barre fine graduée (traction en vert, neutre blanc et plus long, freinage en rouge, cran
  actif en jaune) ; poignée jaune qui suit le doigt ; petit libellé à côté (« T3 », « N »,
  « F2 », « URG »). Son et vibration de cran : par la session (signal `son`).
  **Doigt levé = neutre.** Sur 390 pt de haut, 10 crans font environ 38 pt chacun : chaque
  cran a donc une **zone de maintien ≥ 44 pt** (le cran ne change pas tant que le doigt y
  reste), et la manette entière est une seule zone de toucher glissée bien plus grande que
  44 × 44 pt. Mode simple : deux boutons Avancer (= T3) / Freiner (= F2) à la même place.
- **Style de manette** (réglage `manette_style`, `core/reglages.gd`) :
  - `simulateur` (**défaut**, paysage) : à gauche, dans la partie basse, comme dans les
    simulateurs de train (dessin original, fait par code : `ui/driving/dessin_manette.gd`).
    Plaque métallique grise verticale (coins arrondis, 4 vis), fente sombre arrondie centrée
    vers **x ≈ 9 %** de la largeur, de **y ≈ 38 % à 90 %** de la hauteur ; poignée
    horizontale en T (barre cylindrique gris métal plus large que la fente, embouts foncés,
    reflet) qui suit le doigt ; graduations discrètes de chaque côté ; libellé jaune sur noir
    à côté de la poignée. Doigt levé : la poignée revient au neutre avec une petite animation.
    Les 10 crans dessinés font environ 18 pt : la **règle des 44 pt s'applique à la zone de
    toucher globale** (≥ 64 pt de large, couvre toute la plaque et déborde) **et aux zones de
    maintien** (hystérésis : le cran ne change que si le doigt dépasse sa frontière d'au moins
    0,35 cran, et chaque zone fait ≥ 44 pt). Le bandeau du haut passe alors sur toute la
    largeur ; le tableau de bord se place à côté de la plaque, sans la chevaucher.
  - `grande` : la barre pleine hauteur décrite ci-dessus (colonne ≤ 14 % de la largeur).
  - En portrait, le style `grande` est toujours utilisé.
- **En bas** : rangée fine de petits boutons à icône, **boutons de base seulement** (aucun
  autre bouton de vitesse) : Portes, Urgence, Aide, Répéter, Caméra (signal
  `camera_demandee`), Menu, et **Bien reçu**, à un emplacement fixe, visible seulement quand la
  radio attend une réponse (`montrer_bien_recu(actif)`, signal `bien_recu_donne`). Mot en tout
  petit dessous. Appui long : le mot s'affiche en grand et est dit.
- **Menu** (panneau temporaire au-dessus du bouton Menu) : Phares forts, Klaxon, Vue dégagée,
  Loupe, Fermer.
- **Tableau de bord MP89CC** : petit cadran en bas, contre la manette (hors du centre) :
  5 voyants (P portes fermées, M frein de maintien, U urgence, T traction coupée, R radio ;
  allumé = carré plein coloré, éteint = contour gris), horloge (heure du jeu) et avance /
  retard (« +0:30 » = 30 s de retard, en jaune au-delà d'une minute). La session peut fournir
  `heure_jeu_s` et `ecart_horaire_s` ; sans eux : 6 h 30 + temps écoulé, retard non affiché.
  Tailles selon `Reglages.echelle_texte()`.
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
`manette_style` (`simulateur` · `grande` ; défaut `simulateur`),
`transparence_panneaux` (`opaque` 1,0 · `legere` 0,8 · `moyenne` 0,6 · `forte` 0,4 = opacité du fond ;
défaut `legere`), `sous_titres` (bool), `main`, `mode_commande`.
