# Charte d'accessibilité

L'accessibilité est la priorité numéro 1 du projet. **Aucune fonction n'est acceptée
si elle ne respecte pas cette charte.** L'agent « Accessibilité et ergonomie » peut
refuser toute livraison qui ne la respecte pas.

Le joueur principal est très malvoyant et joue au doigt sur un iPhone 13, surtout
à l'horizontale, dans Safari (jeu ajouté à l'écran d'accueil).

**Révision du 28/11/2026 (décision du joueur après l'essai du prototype 1A)** : la vue de
cabine devient la priorité visuelle. L'interface de conduite est **beaucoup plus petite**
(dessins petits, contraste fort), la **zone de toucher** de chaque commande reste d'au moins
**44 × 44 pt**, et **le centre de l'écran reste toujours libre**. Les menus HTML gardent tout
(VoiceOver, Zoom, texte agrandi), avec un texte moins énorme et réglable.
Voir `docs/contrats/interface_conduite.md`.

Unité : le « point » (pt) iOS. Le jeu est conçu sur une base de 390 × 390 unités
qui s'étire : sur iPhone 13, 1 unité = 1 point.

## 1. Voir

| Règle | Valeur |
|---|---|
| Zone de toucher minimale d'une commande de conduite | 44 × 44 pt (le dessin peut être plus petit) |
| Espace minimal entre deux zones de toucher | 8 pt |
| Contour des boutons | 2 pt minimum |
| Vue de cabine libre (paysage) | au moins 84 % (taille petite), 82 % (moyenne, ou sous-titres), 80 % (grande) ; centre toujours libre |
| Gros boutons de cabine | Radio bleu, Portes vert, Aiguille jaune (rectangles), Sortir carré rouge, Urgence rond rouge, ≥ 60 × 52 pt, contour 3 pt de contraste ≥ 3:1 |
| Couleurs des boutons | texte blanc `#FFFFFF` ou jaune `#FFD200` sur fond noir `#000000` |
| Contraste minimal texte / fond | 7:1 (niveau AAA) |
| Taille minimale du texte en jeu | 12 pt (réglage « Taille de l'interface » : 4 niveaux) |
| Chiffres de vitesse | 20 pt minimum ; loupe en très gros sur appui long |
| Nom de la station à l'approche | grossi dans le bandeau du haut, jamais au centre |

- Chaque bouton a **une icône et un mot**.
- Chaque information importante passe par **au moins trois canaux** :
  couleur, forme ou mot écrit, son ou voix.
- Les signaux : couleur + forme (carré = Arrêt, triangle = Attention, rond = Voie
  libre) + mot écrit + son. Les formes peuvent être désactivées.
- Le tunnel n'est jamais noir au point de cacher l'essentiel : bord de quai, repère
  d'arrêt, signaux et feux des autres trains sont toujours lumineux (émissifs).
- Aucun clignotement de plus de 3 éclairs par seconde.
- Les secousses de caméra peuvent être réduites ou coupées.

## 2. Toucher

- Gestes autorisés : **toucher** et **faire glisser le manipulateur**. Aucun pincement,
  aucun geste à plusieurs doigts, aucun appui long obligatoire.
- Un bouton s'active quand le doigt se **lève sur ce même bouton**. Si le doigt glisse
  hors du bouton avant de se lever, rien ne se passe.
- Les boutons ne bougent jamais tout seuls et **ne se cachent jamais pendant la conduite**,
  sauf quand le joueur demande la « Vue dégagée » (un toucher n'importe où les fait revenir).
- Plusieurs doigts en même temps sont gérés (tenir le manipulateur et toucher Portes).
- Doigt retiré du manipulateur : passage au **neutre** et annonce « Manipulateur relâché ».
  À l'arrêt, le frein de maintien s'applique tout seul. Le contrôle de vitesse et le
  freinage d'urgence restent toujours actifs.
- Manipulateur **toujours à gauche** (décision du joueur du 04/12/2026 : plus de choix
  droitier / gaucher). Chaque cran fait un petit son (et vibre là où le navigateur le permet :
  pas sur iPhone en web). Urgence (rond rouge) et Sortir (carré rouge) sont séparés d'au moins
  une demi-largeur d'écran.

## 3. Entendre

- Le jeu parle lui-même (synthèse vocale de l'iPhone). Il se joue **sans VoiceOver**.
- **Une seule voix à la fois.** Ordre de priorité :
  1. sécurité (urgence, survitesse) ;
  2. radio du PCC (précédée d'un bip radio) ;
  3. aide et guidage (« Fermez les portes ») ;
  4. annonces aux voyageurs (précédées d'un carillon).
  (`FileVoix.rang`, ordre demandé par le joueur le 04/12/2026 : radio et sécurité d'abord.)
- Quand une voix parle, les autres sons baissent.
- Chaque message parlé peut aussi être **écrit** (réglage « Sous-titres », désactivé par défaut
  à la demande du joueur : une ligne fine sous le bandeau du haut).
- Bouton « Répéter » : redit le dernier message.
- Au lancement : test du son et de la voix. Si le joueur n'entend rien, le jeu affiche
  en très gros quoi vérifier (volume, bouton silencieux, écouteurs Bluetooth).

## 4. Aucun piège

- Il y a **toujours** un bouton « Aide » qui dit à voix haute quoi faire maintenant.
- Après une erreur, le jeu explique simplement ce qui s'est passé et comment l'éviter,
  puis le joueur peut reprendre tout de suite.
- **Aucun menu sans bouton « Retour ».** Aucune fenêtre qui s'ouvre par surprise.
- **Aucune action importante sans confirmation** (deux gros boutons Oui / Non).
- Sauvegarde automatique. Après une mise en veille, un appel ou une fermeture,
  le joueur reprend exactement là où il était (le jeu se met en pause).
- Aucune course contre la montre sans possibilité de pause.
- Le jeu fonctionne dans les deux sens de l'écran. En vertical, il propose une fois
  de tourner le téléphone, sans jamais bloquer.

## 5. VoiceOver, Zoom, texte agrandi

- Les **menus** sont en HTML : ils restent utilisables avec VoiceOver, le Zoom et le
  texte agrandi (taille de texte iOS).
- La **conduite** se fait sans VoiceOver (VoiceOver intercepte les touchers). Réglage
  « **Désactiver VoiceOver pendant la conduite** », Oui par défaut : la page ne donne plus rien à
  lire à VoiceOver en partie (pas d'aria-live, pas de focus automatique, titre inchangé) ; on
  n'entend que la voix du jeu et la radio. Sur Non, une couche de commandes invisibles est lue
  par VoiceOver (voir `docs/contrats/pont_web.md`). Une page ne peut pas éteindre VoiceOver :
  le joueur le coupe par triple clic sur le bouton latéral.
  Au premier lancement, le jeu demande si VoiceOver est activé et, si oui, explique
  à voix haute et en très gros comment le couper pendant la partie.

## 6. Contrôle

Chaque livraison est vérifiée par :
- les tests automatiques (`tests/unit/test_charte_*.gd` : tailles, espacements, contraste) ;
- la liste de contrôle ci-dessus, relue par l'agent Accessibilité ;
- l'essai réel du joueur sur son iPhone.
