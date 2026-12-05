# Aiguilles de la ligne 6 : recherche et choix du jeu (agent AIGUILLES, 05/12/2026)

Ce qui est **fidèle** (sourcé), ce qui est **estimé** (choix du jeu, plausible mais non
vérifié) et ce qui est **simplifié**. Les recherches web n'ont trouvé aucun règlement RATP
public décrivant pas à pas la manœuvre à la main : la procédure du jeu est une
reconstitution vraisemblable, présentée comme telle au joueur.

## Sources consultées

| Source | Ce qu'elle dit | Usage |
|---|---|---|
| [Vossloh, fiche MCEM91](https://www.vossloh.com/01_product_finder/VCO/Signaling-products/MCEM91/05fiche_mcem91_fr_BD_rev4.pdf) (vue via la recherche ; téléchargement bloqué par le réseau) | Moteur d'aiguille électromécanique cité parmi les équipements de la RATP (métro de Paris) ; **commande manuelle de secours par levier ou manivelle**, capot et trappe de sélection condamnables par serrure, axe de manœuvre manuelle | FIDÈLE dans son principe : levier de secours, verrou, boîtier fermé |
| [Vossloh, fiche MCEM91T](https://www.vossloh.com/01_product_finder/VCO/Signaling-products/MCEM91T/06fiche_mcem91t_fr_BD_rev3.pdf) | Variante du même moteur | contexte |
| [Exploitation du métro de Paris (techno-science.net)](https://www.techno-science.net/fr/definitions/exploitation-du-metro-de-paris) | Postes locaux de manœuvre aux terminus, entrées et sorties d'ateliers, départs ; remplacés peu à peu par des postes informatisés ; commande centralisée | FIDÈLE : en service normal, l'aiguille est commandée à distance (PCC / poste), pas par le conducteur |
| [Poste d'aiguillage](https://www.techno-science.net/fr/definitions/poste-d-aiguillage), [Poste à commandes individuelles](https://www.techno-science.net/fr/definitions/poste-a-commandes-individuelles) (techno-science.net) | Aiguille commandée à distance par un poste ; contrôle de position des lames ; enclenchements avec les signaux | FIDÈLE : signal fermé tant que l'aiguille n'est pas contrôlée |
| Cours « Signalisation ferroviaire » (université de Constantine, PDF vu via la recherche) | Verrou / griffe de l'aiguille le plus souvent commandé du poste ; manœuvre possible sur place par un agent autorisé | FIDÈLE dans son principe |
| [Place d'Italie (techno-science.net)](https://www.techno-science.net/fr/definitions/place-d-italie-metro-de-paris) | Complexe de voies sous la place : terminus de la ligne 5, accès à l'atelier d'Italie, raccordements 5-6 et 6-7 | FIDÈLE : raccordement de l'atelier entre Place d'Italie et Corvisart |
| [RATP, ateliers d'Italie](https://www.ratp.fr/ateliersitalie) | Atelier construit en 1906, rames de l'ancienne ligne 2 Sud (future ligne 6) puis de la ligne 5 | contexte |
| [Brochure ligne 6, 2019 (planete-tp-plus.com)](https://www.planete-tp-plus.com/fr/IMG/pdf/l06_brochure2019.pdf) (vue via la recherche ; téléchargement bloqué) | 44 positions de garage sur la ligne, dont 1 à Place d'Italie et 7 dans l'atelier d'Italie ; une voie relie la ligne à l'atelier | FIDÈLE : la ligne 6 accède à l'atelier d'Italie |
| [Ligne 6 du métro de Paris (Wikipédia)](https://fr.wikipedia.org/wiki/Ligne_6_du_m%C3%A9tro_de_Paris) | Raccordements, terminus, boucle de Nation | contexte |
| `data/lines/M6.json` (`aiguillages`, d'après OpenStreetMap, © contributeurs ODbL) | Position (pk), voie, côté, sens de la pointe des aiguilles | FIDÈLE à OSM ; aucune aiguille n'est inventée |
| OpenBVE, Metrostroi (simulateurs libres) | Idées : son du moteur puis du verrou, signaux de manœuvre, voyant de contrôle, vitesse réduite en voie déviée | inspiration seulement, rien copié |

Hôtes bloqués pendant la recherche (à autoriser dans les réglages réseau de la session pour
lire les PDF en entier) : `www.planete-tp-plus.com`, `www.techno-science.net`, `www.vossloh.com`.

## Aiguilles du jeu (data/lines/M6.json)

| Id | pk | Type | Ce qui est derrière | Dans le jeu |
|---|---|---|---|---|
| A1 | 132,4 | simple, voie 2 | inconnu (OSM, position estimée) | voie déviée courte, non dessinée au-delà |
| A2 | 372,9 | simple, voie 1 | voie de service (Nation) | idem ; la boucle de Nation reste racontée (terminus) |
| A3 | 528 | simple, voie 1, prise en talon | inconnu (estimé) | idem |
| A4 | 1492,6 | simple, voie 1 | inconnu | idem |
| A5 | 2721,1 | simple, voie 1 | raccordement ligne 14 (estimé) | idem |
| A6 | 4727,5 | **bretelle** (une pointe par voie, 13 m) | autre voie, avant Place d'Italie | **vrai changement de voie** : demi-tour |
| A7 | 4917,9 | simple, voie 2 | raccordement ligne 7 | voie déviée courte |
| A8 | 5075,5 | simple, voie 1, à droite, en pointe | voie de service : raccordement ligne 5 / **atelier d'Italie** (ESTIMÉ d'après les sources ci-dessus) | mode dépôt « Rentrer à l'atelier » |
| A9 | 5105,3 | simple, voie 1, en talon | voie de service (même raccordement) | voie déviée courte |
| A10 | 5178,2 | **bretelle** (26 m, estimée) | autre voie, Corvisart | vrai changement de voie |

Le croisement de voies à pk 5090,4 (OSM) n'est pas une aiguille : il n'est pas commandé.

## Ce que fait le jeu

- **Bouton jaune « Aiguille » du pupitre** (choix du joueur) : il agit tout de suite. Dans la
  réalité, le conducteur **ne commande pas** les aiguilles : il les demande au PCC / au poste.
  Le jeu raccourcit cette demande en un appui (ESTIMÉ / SIMPLIFIÉ) ; le temps de manœuvre du
  moteur (4 s), le signal fermé tant que l'aiguille bouge et le contrôle de position sont
  gardés (FIDÈLE dans le principe).
- **Levier à pied** (EN PLUS) : procédure de **secours**. Courant de traction coupé, appel
  radio au PCC, commande locale accordée (signaux qui protègent l'aiguille fermés), retirer le
  verrou et la cale, manœuvrer le levier (6 s), poser le verrou, rendre la commande au PCC,
  puis remonter et rétablir le courant. L'ordre exact et les mots sont ESTIMÉS (aucun
  règlement public trouvé) ; le levier de secours et le verrou condamnable sont FIDÈLES au
  moteur MCEM91. Le boîtier jaune et noir et son voyant (blanc contrôlée, orange commande
  locale, rouge déverrouillée, rouge clignotant en mouvement) sont ESTIMÉS ; chaque état est
  dit à la voix.
- **Passage réel en voie déviée** : pointe prise déviée → la rame suit la diagonale de la
  bretelle (autre voie) ou la voie de service. Aiguille prise en talon mal placée →
  talonnage (faute). Voie déviée à plus de 30 km/h → faute (ESTIMÉ ; la source de signalisation
  du projet donne 10 km/h ou la vitesse du TIV sur feu jaune de manœuvre).
- **Sons** : moteur, verrou, levier et lames recréés par synthèse (CC0) ; choc de pointe et
  de cœur au passage des roues (événement `aiguille_passage`, voir docs/contrats/trafic.md).

## Simplifications dites franchement

- L'atelier d'Italie et les raccordements ne sont pas dessinés au-delà de quelques dizaines de
  mètres : la manœuvre « atelier » se termine à l'entrée du raccordement (dit au joueur).
- Géométrie de la voie déviée : longueur et écart estimés (22 m, 2,6 m) quand le plan de voie
  ne les donne pas.
- La remise de l'aiguille en position normale après le passage est automatique (PCC).
- Pas de poste d'aiguillage local dessiné ; le PCC répond par la radio.
