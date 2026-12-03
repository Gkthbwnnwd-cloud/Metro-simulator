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

## Exploitation et radio PCC

Agent **Exploitation et radio PCC**. Fichiers : `core/radio_pcc.gd` (`RadioPcc`),
`core/exploitation.gd` (`Exploitation`), `core/exploitation_travaux.gd` (`TravauxLigne`),
`core/exploitation_note.gd` (`NoteExploitation`), `game/branchement_exploitation.gd`
(`BranchementExploitation`). Tests : `tests/unit/test_radio_pcc.gd`, `tests/unit/test_exploitation.gd`.

### Branchement dans `game/main.gd` (à faire par le chef de projet)

1. En haut, à côté de `var trafic` :

```gdscript
var exploitation: BranchementExploitation = null
```

2. À la fin de `_creer_session()`, **après** `trafic.brancher(...)` :

```gdscript
	# Radio PCC, horaires, travaux, note d'exploitation (voir docs/contrats/trafic.md).
	exploitation = BranchementExploitation.new()
	add_child(exploitation)
	exploitation.brancher(session, ecran, trafic)
```

3. Dans `_arreter()`, à côté de `trafic.queue_free()` :

```gdscript
	if exploitation != null:
		exploitation.queue_free()
		exploitation = null
```

Le nœud se met à jour seul après `BranchementTrafic` (`process_physics_priority = 11`), pas en
pause, ni quand une erreur est affichée, ni le trajet fini. Rien n'est sauvegardé : à la reprise,
les horaires repartent de l'arrêt en cours (préparation au premier pas, donc après `depuis_dict`).

### Points d'extension de `SessionConduite`

- `signal evenement(nom, details)` : `"portes_trop_tot"` {restant_s} (Portes touché avant la
  fin du temps d'arrêt), `"traction_portes"` (traction portes ouvertes), `"survitesse"`
  {kmh, limite} (alerte), `"klaxon"`, `"erreur"` {code, titre, texte} (dès `signaler_erreur`).
- `radio`, `exploitation` (RefCounted, posés par le branchement) ; `radio_bien_recu()` (appelée
  par `CommandesExternes.accuser_reception`, bouton « Bien reçu »).
- `ecart_horaire_s` : secondes de retard (> 0) ou d'avance (< 0), `null` sans exploitation.
- `limites_temporaires: Array[Dictionary]` {r_debut, r_fin, kmh, id} en coordonnée de trajet :
  `limite_kmh()` et `prochaine_baisse(horizon)` en tiennent compte (contrôle de vitesse, bandeau,
  annonces « Limitation à 15 dans 200 mètres », limiteur du mode simple).

### Radio (`RadioPcc`)

Sortie : `parle(ids, texte, priorite)` → `Voix.dire_id(ids, priorite)` (clips du catalogue, bip
compris ; sous-titres par `Voix.sous_titre`), ou `Voix.dire(texte)` si le clip n'existe pas
encore (synthèse ; le clip est pris automatiquement dès qu'il existe avec ce texte exact).
Priorité 2, cris 0. Le branchement passe par `Voix.file.demander(…, cle "")` (même effet que
`dire_id`) pour que deux messages radio à la suite ne se remplacent pas dans la file. `attente_reponse(actif)` → `ecran.montrer_bien_recu(actif)`.

- Consignes avec « Bien reçu » attendu : prise de service (autorisation de départ), retenue à
  quai (30 s si en avance de plus de 40 s, sinon 1 ou 2 min au hasard : le temps d'arrêt est
  allongé, Portes refusé jusqu'à la fin ; « fin de retenue » ensuite), travaux, vent, appel radio.
  Sans réponse : relance au bout de 20 s (« répondez quand le PCC vous appelle » + message),
  puis oubli noté au bilan 20 s plus tard.
- Informations : rame arrêtée à moins de 500 m devant (une fois par rame), vent sur le pont de
  Bercy (35 % des passages × fréquence : 40 km/h entre Bercy et Quai de la Gare), pluie sur le
  viaduc, intervalle réduit en pointe, retard de 90 à 180 s, arrêt long au signal fermé. Au plus
  une information toutes les 70 s / facteur de fréquence.
- Rappels à l'ordre (45 s mini entre deux identiques, notés au bilan) : portes fermées trop tôt
  (« restez à quai » pendant une retenue), traction portes ouvertes, traction au signal fermé,
  survitesse (alerte puis urgence), station brûlée, signal abordé trop vite, pas de klaxon
  à l'entrée des travaux.
- Cris (`faute_grave(code)`, codes `voies`, `cabine`, `courant`, `signal`, `portes`, `stop`) :
  cri + « C'est inacceptable ! … c'est compris ? », réponse attendue. Appelé aussi pour un
  signal fermé franchi et un rapprochement. L'agent Piéton appelle `session.radio.faute_grave("voies")`.
- Réglage `radio_frequence` ∈ {"rare", "normale", "frequente"} (défaut "normale") : facteur 0,4 /
  1 / 2 sur les informations et les retenues. **À documenter dans `pont_web.md`.**

### Horaires, séquence d'arrêt, note

- Temps de parcours type : distance / 10,5 m/s + 22 s (× 1,2 en notation indulgente). Temps
  d'arrêt : temps du trajet × 1,6 en pointe (× 0,8 soir et nuit) × 1,35 à Nation, Daumesnil,
  Bercy, Place d'Italie. Départ prévu = début + temps d'arrêt. Une retenue de régulation décale
  les horaires (pas de retard compté).
- Écart : à l'ouverture (arrivée), à la fermeture des portes (départ), et en direct dès qu'une
  arrivée ou un départ prévus sont dépassés.
- Annonces voyageurs (priorité 3, clips) : « Prochaine station : … » au départ, nom de la
  station à l'ouverture, « Terminus » à la fin.
- Note (`Bilan`, rubrique « Note d'exploitation ») : ponctualité (100 jusqu'à 30 s d'écart,
  0 à 180 s), précision des arrêts, confort (−10 par à-coup : frein fort moins d'1 s après une
  traction forte, Freinage 4 au-dessus de 20 km/h ; −20 par freinage d'urgence), consignes
  radio (−10 par rappel, −15 par « Bien reçu » oublié, −30 par faute grave).

### Zones de travaux (`TravauxLigne`)

Tirées au premier pas : nuit (22 h–5 h 30) 2 zones, journée 1, pointe 0 ; mode simple 1 au plus,
notation stricte +1. 60 à 160 m, à plus de 120 m des quais, une voie au hasard. Les mêmes zones
restent pour le trajet retour. Limite **15 km/h** sous tout le train ; klaxon attendu à l'entrée.

`BranchementExploitation.zones_travaux()` (ou `exploitation.travaux.liste_affichage()`) renvoie
pour le monde 3D (barrières, panneaux) :

```
[{id, pk_debut, pk_fin (pk_debut < pk_fin), kmh: 15, sens (+1/-1), voie (1/2),
  pk_entree, pk_sortie (panneau de début / de fin dans le sens de marche),
  stations: [id_a, id_b], entre: [nom_a, nom_b]}]
```

## Limites connues

- Les rames du jeu disparaissent au bout de l'axe (boucle de Nation, après Place d'Italie).
- Pas d'aiguillages dans la logique (les rames restent sur leur voie).
- Le monde 3D affiche encore ses signaux de sortie toujours verts : à brancher sur
  `aspect_change` / `liste_affichage()` par l'agent Environnement 3D.
- Les zones de travaux ne sont pas encore dessinées (panneaux, barrières) : à brancher sur
  `zones_travaux()` par l'agent Environnement 3D. Radio et horaires ne sont pas sauvegardés.
