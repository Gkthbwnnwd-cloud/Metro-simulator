# Contrat : signalisation et trafic

Agent **Signalisation et trafic**. Fichiers : `signaling/signalisation.gd`,
`signaling/controle_signaux.gd`, `core/trafic.gd`, `core/trafic_rame.gd`,
`core/trafic_alerte.gd`, `trains/rame_exterieure.gd`, `game/branchement_trafic.gd`.
Tests : `tests/unit/test_signalisation.gd`, `tests/unit/test_trafic.gd`.

## Branchement dans `game/main.gd` (à faire par le chef de projet)

Ajouter ces 3 lignes à la fin de `_creer_session()` (après la création du monde) :

```gdscript
	var bt := BranchementTrafic.new()
	add_child(bt)
	bt.brancher(session, audio, monde)
```

`_arreter()` n'a pas besoin de changer si `bt` est libéré avec la session : le plus simple est
de garder `bt` dans une variable `branchement` et d'appeler `branchement.queue_free()` à côté de
`monde.queue_free()`. Le nœud se met à jour seul à chaque pas physique, **après** `main.gd`
(`process_physics_priority = 10`) ; il s'arrête quand la session est en pause ou terminée.
L'heure du trafic suit `session.heure_jeu_s`. Le trafic n'est pas sauvegardé : à la reprise,
la ligne est repeuplée.

## Cantons (`Signalisation`, RefCounted)

- Sur chaque voie (sens +1 = voie 1, sens -1 = voie 2), une borne au **signal de sortie** de
  chaque station : bout du quai + 14 m (même position que les signaux du monde,
  `PlanLigne.MARGE_SIGNAL`).
- Chaque interstation (d'une sortie de station à la suivante) est coupée en
  `n = plafond(longueur / 300 m)` cantons égaux : **2 ou 3 cantons de 200 à 260 m sur la
  ligne 6** (toujours entre 150 et 300 m ; un seul canton si l'interstation fait moins de 300 m).
- Un canton couvre aussi chaque extrémité de la ligne (sans signal d'entrée) : c'est par là
  que les rames du jeu entrent et sortent.
- Un **signal à l'entrée** de chaque autre canton. États (couleur + forme + mot, charte) :
  `ARRET` rouge carré « ARRÊT » (canton occupé ou fermé par un scénario),
  `AVERTISSEMENT` jaune triangle « AVERTISSEMENT » (canton suivant occupé),
  `VOIE_LIBRE` vert rond « VOIE LIBRE ». **Aucun feu clignotant** (pas de vert clignotant) ;
  un affichage qui clignote reste sous 3 Hz (`CLIGNOTEMENT_MAX_HZ`).

API utile à l'affichage :

```gdscript
signal aspect_change(id_signal: String, etat: int)
func liste_affichage() -> Array[Dictionary]  # {id, pk, sens, voie, etat ("arret"…), couleur, forme, mot, station}
func prochain_signal(sens: int, pk_tete: float) -> Dictionary  # copie + "distance"
func fermer_canton(indice: int, oui := true) -> void  # panne de signalisation, travaux
```

`BranchementTrafic.signaux_affichage()` renvoie la même liste (pour `world/signaux/` : le
signal de sortie de station a le même PK que `PlanLigne.signaux`).

## Joueur (`ControleSignaux`)

- Voix : « Signal fermé à 150 mètres » (plus tôt à grande vitesse : 6 s de marche + distance
  de freinage), « Signal avertissement à … mètres : le suivant est fermé, ralentissez »,
  « Signal voie libre » quand un signal annoncé fermé ou jaune s'ouvre (« Vous pouvez
  repartir » à l'arrêt). Les signaux verts ne sont pas annoncés un par un
  (`annoncer_voie_libre = true` pour le faire).
- Entrer dans un canton occupé est impossible : si le train ne peut plus s'arrêter avant un
  signal fermé (ou le franchit), **freinage d'urgence automatique** et erreur expliquée
  `signal_ferme` (via `session.signaler_erreur`).
- Mode simple : `SessionConduite.arret_impose_r` (point d'extension) fait freiner le limiteur
  pour s'arrêter 5 m avant un signal fermé.

## Trafic (`Trafic`, `RameTrafic`, `AlerteRameDevant`)

- Rames sur les deux voies, même dynamique que le joueur (`TrainDynamics`), conducteur
  automatique : limites de vitesse, signaux fermés (arrêt 6 m avant), 25 m derrière la rame
  de devant, arrêt au repère de chaque station pendant 20 s (départ seulement signal ouvert).
- Intervalles : pointe 7 h–9 h 30 et 17 h–19 h 30 : 2 min ; journée : 4 min ; soir et nuit :
  6 min ; dimanche : +50 %. Au départ, rames à quai espacées selon l'intervalle (dans le sens
  du joueur, seulement à plus de 250 m devant lui) ; ensuite une rame entre à chaque
  extrémité à chaque intervalle si le premier canton est libre.
- Perturbation : `BranchementTrafic.bloquer_rame_devant(minutes)` (ou
  `Trafic.bloquer_rame(id, minutes)`) : la rame reste arrêtée, le PCC prévient le joueur.
- Alerte de la charte : « Métro devant vous à 300 mètres », puis 200, puis 100 (une fois
  chacune, de nouveau si la rame s'éloigne au-delà de 450 m) ; à moins de 15 m en roulant :
  freinage d'urgence et erreur `rapprochement`.

## Rames visibles (`RameExterieure`)

MP89CC 5 voitures simplifiée (caisse blanche, bandeau vert, vitres, portes, phares blancs à
l'avant, feux rouges avec halo à l'arrière, contour lumineux selon le réglage `contour_trains`),
chaque voiture placée par `ligne.transform_voie(pk, sens)` (+ écart de quai central du plan du
monde), maillages partagés pour le shader commun (ambiances tunnel, station, air libre).
Son : `audio.jouer_spatial("rame_croisee_viaduc")` quand une rame approche à moins de 150 m,
puis le lecteur suit la rame, hauteur modulée par effet Doppler (0,85..1,2).

## Limites connues

- Les rames du jeu disparaissent au bout de l'axe (boucle de Nation, après Place d'Italie).
- Pas d'aiguillages dans la logique (les rames restent sur leur voie).
- Le monde 3D affiche encore ses signaux de sortie toujours verts : à brancher sur
  `aspect_change` / `liste_affichage()` par l'agent Environnement 3D.
