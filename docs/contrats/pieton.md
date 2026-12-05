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
- Conditions (`ReglesPieton.raison_refus`) : rame arrêtée, portes voyageurs FERMÉES, frein de
  maintien serré, pas en pause. Sinon une phrase dit pourquoi.
- Pendant la sortie : `session.cabine_active = false` (aucune traction : la rame ne part pas
  sans le conducteur), manipulateur au neutre, joystick posé sur le rectangle du manipulateur
  (`EcranPieton.place_joystick`).
- Retour : `entrer()` près de la porte de cabine (`ReglesPieton.DISTANCE_PORTE`).
- Commandes web : `{"type":"conduite","action":"sortir"|"entrer"|"marcher"|"tourner"|"infos"…}`.

## Voyageurs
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
Aucune clé existante n'est touchée ni ajoutée.
