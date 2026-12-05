# Contrat : conducteur à pied et voyageurs (agent PIÉTON)

## Fichiers
- `game/branchement_pieton.gd` : nœud créé par `game/main.gd` (`pieton`), relie tout.
- `game/pieton/**` : règles de sortie, contrôleur, géométrie, dangers, niches, bancs, sons,
  retard, vie de la station, pause au terminus, activités, panneau de choix.
- `passengers/**` : foule (affluence), voyageurs du quai, personne malvoyante, rendu, branchement.
- `ui/driving/joystick.gd`, `ui/driving/ecran_pieton.gd` : écran à pied.
- `core/gestion_arrets.gd` (`voyageurs`), `core/terminus.gd`, `core/terminus_boucle.gd`.

## Sortie de cabine
- Appel : `BranchementPieton.sortir() -> bool`. Le carré rouge de l'écran de conduite émet
  `ecran.sortie_demandee` ; `game/main.gd` le relie à `CommandesExternes.pieton_de(self).sortir()`.
  Quand ce signal existe, le petit bouton « Sortir » de `boutons_cabine.gd` est caché.
- Conditions (`ReglesPieton.raison_refus`, `ReglesCommandes.raison_sortie`, demande du joueur
  de décembre 2026) : **rame arrêtée** et jeu pas en pause, rien d'autre — portes ouvertes ou
  fermées, manipulateur, frein. En marche, une seule phrase : « Arrêtez la rame pour descendre. »
- En sortant : manipulateur au neutre, frein de maintien serré d'office, `session.cabine_active
  = false` (aucune traction : la rame ne part pas sans le conducteur), joystick posé sur le
  rectangle du manipulateur (`EcranPieton.place_joystick`).
- En ligne (pas de quai) : la coupure du courant est demandée d'office ; la descente se fait
  à la confirmation du PCC (le 750 V reste un vrai danger, `DangersPieton`).
- Transition sans coupure : la caméra glisse de la place du conducteur, par la porte de
  cabine, jusque derrière le personnage (`BranchementPieton.glissement`, `DUREE_SORTIE`
  0,85 s) ; retour en cabine : même chemin à l'envers (`DUREE_ENTREE` 0,7 s).
- Le pied est posé juste derrière la bande d'éveil (`ReglesPieton.point_sortie`, ≥ 0,85 m du
  bord) : pas d'alerte « bord du quai » dès la descente.
- Retour : `entrer()` près de la porte de cabine (`ReglesPieton.DISTANCE_PORTE`, 2,6 m : le
  point de descente en fait partie, une seule touche pour remonter).
- Commandes web : `{"type":"conduite","action":"sortir"|"entrer"|"marcher"|"tourner"|"infos"…}`.

## À pied
- Vue à la 3e personne par défaut (`CameraPieton`, personnage `PersonnagePieton`, gilet
  orange) ; caméra jamais dans un mur, une rame, la voûte, une trémie ou un parapet ; dos
  à une rame, elle monte et plonge (`PLONGEES_EXTRA`) ; tout contre un obstacle, elle rentre
  dans la tête (personnage caché) ; bouton « Vue » : 1re personne.
- Joystick : zone morte 6 %, pleine marche (1,4 m/s) dès la moitié de la course, course
  (3 m/s) au bord (`ControleurPieton.POUSSEE_COURSE`) ; Maj au clavier.
- Vue au doigt : immédiate, sans inertie, multitouch (`RouteurTactile` : `doigt_debut /
  doigt_glisse / doigt_fin` par index), réglage `sensibilite_vue` (0,5 à 2, défaut 1).
- Pas : un pas par foulée réellement parcourue (`ControleurPieton.foulee`, ≈ 1,9 pas/s en
  marche), sol sonore selon le lieu (`SonsPieton.SOL_DU_LIEU`).
- Lumière d'appoint à pied : `EclairageMonde.regler_appoint` (uniforme `appoint`).
- Nation (quai central) : parapets des trémies et murets d'escalier = murs
  (`GeometriePieton.parapet_central`), escaliers praticables (`hauteur_central`).

## Voyageurs
- À pied : zone libre de 1,3 m autour du conducteur (`VoyageursQuai.pieton`), voyageurs entre
  la caméra et le personnage non dessinés (`VueVoyageurs.gene_la_vue`), flâneurs immobiles
  cachés (`Voyageurs.montrer_flaneurs`).
- `session.arrets.voyageurs` : objet avec `restants_joueur() -> int`. `GestionArrets` ne dit pas
  « Vous pouvez fermer » tant qu'il en reste ; la fermeture reste permise (le conducteur décide).
- Rames du trafic : ouvertes quand `etat == QUAI`, ou selon une propriété `portes_ouvertes`
  si TRAFIC l'ajoute.

## Télémétrie (méta `pieton_etat`)
`pieton`, `pieton_lieu`, `pieton_assis`, `cabine_distance`, `cabine_direction`, `lampe`,
`niche`, `retard_pieton_s`, `pause_restant_s`, `voyageurs_quai`, `courant_coupe`.

## Bilan (`core/bilan.gd`, fichier de TRAFIC)
- `fermeture_malvoyant` : portes fermées avant la montée de la personne malvoyante.
- `retard_pieton` : conducteur trop longtemps hors de la cabine (au-delà de 90 s de retard).

## Réglages et sauvegarde
Aucune clé existante n'est touchée. Clé ajoutée : `sensibilite_vue` (nombre, défaut 1.0).
