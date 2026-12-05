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
  de devant, arrêt au repère de chaque station avec la **séquence des portes** :
  déverrouillage 1 s, ouverture 2,5 s, échange des voyageurs (`RameTrafic.temps_echange_s` :
  pointe 30 s, journée 20 s, soir et nuit 15 s, × 1,3 à Nation, Daumesnil, Bercy, Place
  d'Italie, Denfert-Rochereau), sonnerie 2 s, fermeture 2,5 s, départ 1,5 s après (signal
  ouvert seulement). Portes du côté du quai (`cote_quai_sens1/2` de la station).
- Intervalles (`Trafic.intervalle_s`, sources dans `docs/ligne6/recherche_trafic.md`) : pointe
  7 h 30–9 h 30 et 16 h 30–19 h 30 : 2 min ; journée : 4 min ; soir (19 h 30–22 h) : 6 min ;
  extrême soirée (22 h–0 h 30) : 8 min ; fin de service : 10 min ; dimanche : +50 %. Service
  voyageurs de 5 h 30 à 1 h 15 (`service_voyageurs`).
- Types de rames (`Trafic.type_entree(heure, tirage)`) : `voyageurs`, `hors_service` (rentrée
  au garage ou à l'atelier, sortie de l'atelier : fin de pointe, fin de service, avant 5 h 30 ;
  ne s'arrête pas, 40 km/h au plus le long des quais, girouette « HORS SERVICE », rame vide ;
  sur la voie 1 elle quitte la ligne au raccordement de l'**atelier d'Italie**,
  `Trafic.PK_ATELIER_ITALIE` = 5090,4) et `travaux` (de 1 h 25 à 5 h seulement : train de
  travaux jaune, gyrophares, 30 km/h, un toutes les 20 min).
- Au départ, rames à quai espacées selon l'intervalle (dans le sens du joueur, seulement à plus
  de 250 m devant lui) ; ensuite une rame entre à chaque extrémité à chaque intervalle si le
  premier canton est libre.
- Courant traction coupé (`Trafic.couper_courant(oui)`, perturbation) : les rames freinent et
  restent sur place, aucune n'entre ; rétabli : tout repart.

### État des rames (pour le son, la vue à pied, la télémétrie)

`BranchementTrafic.etat_rames()` (= `Trafic.etat_rames()`, une entrée par rame, mise à jour à
chaque pas physique) :

```
[{id, type ("voyageurs" | "hors_service" | "travaux"), sens (+1/-1), voie (1/2),
  pk_tete, pk_queue, longueur (m), vitesse_ms, vitesse_kmh,
  etat ("roule" | "quai" | "bloquee"), a_quai (bool), station (id de la station où elle est
  à quai, "" sinon),
  portes ("fermees" | "deverrouillage" | "ouverture" | "ouvertes" | "sonnerie" | "fermeture" | "depart"),
  portes_ouvertes (bool), ouverture_portes (0..1), cote_portes ("droite" | "gauche", dans le
  sens de marche), hors_service (bool), travaux (bool), voyageurs (bool),
  phares (toujours vrai : feux blancs à l'avant), feux_arriere (toujours vrai : rouges)}]
```

Son (agent Son) : la sonnerie de fermeture d'une rame d'en face = passage de `portes` à
`"sonnerie"` ; ouverture = passage à `"ouverture"` ; départ = passage de `etat` de `"quai"`
à `"roule"`. Les objets `RameTrafic` restent lisibles directement (`trafic.trafic.rames`),
avec `phase_portes`, `ouverture_portes`, `cote_portes`, `station_quai`, `type`.
`Trafic.rames_a_station(id)` : rames à quai à une station (écrans du quai).

- Perturbation : `BranchementTrafic.bloquer_rame_devant(minutes)` (ou
  `Trafic.bloquer_rame(id, minutes)`) : la rame reste arrêtée, le PCC prévient le joueur.
- Alerte de la charte : « Métro devant vous à 300 mètres », puis 200, puis 100 (une fois
  chacune, de nouveau si la rame s'éloigne au-delà de 450 m) ; à moins de 15 m en roulant :
  freinage d'urgence et erreur `rapprochement`.

## Rames visibles (`RameExterieure`)

Portes animées côté quai (`regler_portes(ouverture, cote)`, 4 pas d'ouverture, maillages
partagés : intérieur éclairé et vantaux écartés), rame hors service (`RameExterieure.new(livree,
"hors_service")` : girouette « HORS SERVICE » orange avant et arrière, portes jamais
ouvertes), train de travaux (`"travaux"` : deux locotracteurs jaunes à chevrons noirs, trois
wagons plats chargés, gyrophares orange à 1 Hz). Créées et mises à jour par
`BranchementTrafic`.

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

### Perturbations (`Perturbations`, `core/exploitation_perturbation.gd`)

Créées par `BranchementExploitation` (`exploitation.perturbations`). Mode lu dans
`main.options_depart["perturbation"]` (champ facultatif ajouté par le menu web ; absent = `"normal"`) :

| mode | effet |
|---|---|
| `normal` (défaut, anciens départs) | 5 % de chances par départ de station, 1 incident au plus |
| `hasard` | 35 % par départ, 3 incidents au plus |
| `interruption`, `signal_panne`, `rame_panne`, `malaise`, `signal_alarme`, `colis_suspect`, `coupure_courant` | cet incident au premier départ |

API : `declencher(type) -> bool`, `actif()`, `avancer(dt)`, `sur_depart(i)`, `sur_ouverture(i)`,
`limites_r()` (ajoutées aux limites temporaires), `texte_ecran(id_station)` (écrans de quai),
`lignes_bilan()` (partie « Incidents : N sur M bien gérés »), `historique`, `journal`,
signal `annonce(ids, priorite)` (relayé à la file des voix ; clip manquant → `Voix.dire(texte_clip(id))`).

Procédures : voir `docs/ligne6/recherche_trafic.md`. Points d'accroche ajoutés (minimes) :
`RadioPcc.intercepteur_appel` (le bouton Radio répond à l'incident en cours),
`SessionConduite.courant_traction` (coupure : plus de traction),
`Signalisation.autoriser_franchissement(id)` / `consommer_autorisation(id)` (franchissement
d'un signal fermé sur autorisation du PCC, sans faute), `Trafic.couper_courant(oui)`,
`Trafic.fermer_station(id, oui)` (les rames du jeu ne s'arrêtent plus).

### Retournements (`Retournements`, `core/trafic_retournement.gd`)

Seules stations où une rame peut faire demi-tour entre Nation et Denfert-Rochereau, d'après
les communications de voie de `data/lines/M6.json` (OSM) : **Place d'Italie** (bretelle pk
4727,5) et **Corvisart** (communication pk 5178,2). Denfert-Rochereau n'a aucune aiguille de
la ligne 6 à moins de 600 m : le jeu le dit à la radio et coupe la ligne à Corvisart.
Avant-gare : le trajet s'arrête à la station (`dernier`, `terminus_partiel`), le `Terminus`
existant fait le changement de cabine. Arrière-gare : arrêt virtuel après la communication
(`arriere_gare: true`, 20 km/h), puis `session.terminer()`. Trajets retour ajoutés dans
`data/trajets.json` : `place_italie_denfert_rochereau`, `corvisart_nation`,
`corvisart_denfert_rochereau`.

### Écrans de quai (`BranchementExploitation.EcransQuai`)

Panneaux des deux prochaines stations : « Direction … », temps d'attente (ou « À quai »)
et, pendant un incident, le message de `texte_ecran()` (ex. « STATION FERMÉE »).

## Limites connues

- Les rames du jeu disparaissent au bout de l'axe (boucle de Nation, après Place d'Italie).
- Pas d'aiguillages dans la logique (les rames restent sur leur voie).
- Le monde 3D affiche encore ses signaux de sortie toujours verts : à brancher sur
  `aspect_change` / `liste_affichage()` par l'agent Environnement 3D.
- Les zones de travaux ne sont pas encore dessinées (panneaux, barrières) : à brancher sur
  `zones_travaux()` par l'agent Environnement 3D. Radio et horaires ne sont pas sauvegardés.
- Perturbations non sauvegardées ; les autres rames du jeu ne sont pas touchées par une
  interruption ; le retour à quai après l'arrière-gare est instantané (limite du `Terminus`).

## Terminus, cabines et aiguilles (agent Terminus)

Fichiers : `core/terminus.gd`, `core/terminus_boucle.gd`, `signaling/aiguilles.gd`,
`world/voie/aiguillages.gd` (lames animées ajoutées, dessin existant gardé),
`trains/cabine.gd`, `trains/camera_cabine.gd`, `ui/driving/boutons_contextuels.gd`,
`game/branchement_terminus.gd`. Tests : `tests/unit/test_terminus.gd`, `tests/unit/test_aiguilles.gd`.
Points d'extension ajoutés à `SessionConduite` : `cabine_active` (clé retirée : pas de traction),
`intercepteur_fin` (appelé par `terminer()` ; vrai = la session continue), `terminer(force)`,
`terminus` (WeakRef vers le Terminus), `trajets_faits`, `changer_trajet(t)`.

### Branchement dans `game/main.gd` (à faire par le chef de projet)

```gdscript
var terminus: BranchementTerminus = null   # avec les autres variables (nom lu par game/pieton/liaisons_pieton.gd)

# à la fin de _creer_session(), APRÈS le bloc du trafic :
	terminus = BranchementTerminus.new()
	add_child(terminus)
	terminus.brancher(session, audio, monde, ecran, trajets, trafic, self)

# dans _arreter(), à côté de trafic.queue_free() :
	if terminus != null:
		terminus.queue_free()
		terminus = null
```

`brancher` met à jour `main.trajet_id` et vide `options_depart["station_depart"]` au changement
de sens (sinon la sauvegarde tronquerait le trajet retour). Aide (à ajouter en tête de
`Conseiller.conseil`, `accessibility/conseiller.gd`) :

```gdscript
	var tm: Variant = s.terminus.get_ref() if s.terminus != null else null
	if tm != null and tm.actif():
		return tm.conseil()
```

Couche VoiceOver (page web, facultatif) : `{"type":"conduite","action":"terminus"}` (étape
suivante, = bouton principal), `"terminer_service"`, `"demander_aiguille"` ; lues directement
par `BranchementTerminus` (CommandesExternes les ignore). La télémétrie peut ajouter
`terminus.libelle()` pour un bouton VoiceOver.

### Terminus (`Terminus`, RefCounted)

À l'arrivée au dernier arrêt (portes ouvertes, « Terminus … »), si `data/trajets.json` a un
trajet inverse (même ligne, sens opposé, qui part de cette station), la voix propose :
« Changer de cabine pour repartir vers … » ou « Terminer ». Un seul bouton contextuel, toujours
au même endroit, fait l'étape suivante ; « Terminer » reste affiché jusqu'au départ :
1. Vérifier la rame : annonce « Cette rame ne prend plus de voyageurs », 8 s ;
2. Fermer les portes ; 3. Retirer la clé (pupitre éteint, traction impossible) ;
4. Marcher vers l'autre cabine : la vue longe le quai le long de la rame (6 s,
   `CameraCabine.commencer_marche`) ; point d'entrée **`commencer_marche_vers_autre_cabine()`**
   (agent Piéton : `marche_automatique = false`, puis `arrivee_autre_cabine()`) ;
   à l'arrivée, la session passe sur le trajet inverse (`changer_trajet`), portes fermées ;
5. Mettre la clé (pupitre qui s'allume, 2 s) ; 6. Essais : portes, frein, radio (PCC
   « cinq sur cinq » ; `session.radio.essai_radio()` si la radio PCC l'a), vigilance ;
7. **Changer de sens** : portes ouvertes au quai de départ, les voyageurs montent ; même
   horloge, notes et erreurs cumulées, bilan « Aller puis Retour ».
Pendant une action, le bouton dit « Patientez ». Notes dites à l'arrivée : Place d'Italie
n'est pas un vrai terminus (la ligne continue : terminus partiel pour le jeu) ; à Nation, la
vraie ligne fait demi-tour par une boucle.

**Réglage `retournement_nation`** (`core/reglages.gd`, à lister dans `pont_web.md`) :
`"changement_cabine"` (défaut) ou `"boucle"`. Boucle (`TerminusBoucle`, à Nation seulement) :
vérifier la rame, fermer les portes, « Partir dans la boucle » : marche à vue 15 km/h,
automatique, rame vide ; longueur d'après `boucle_nation` (40 + 569 + 41 ≈ 650 m) ; sons de
joints et des deux aiguilles ; temps ×4 à l'écran mais horloge du jeu au temps réel
(≈ 2 min 36 s) ; puis « Ouvrir les portes » au quai de départ (même cabine, sens 1).
⚠️ Simplifiée : l'itinéraire exact n'est pas reconstituable depuis OSM, la boucle n'est
pas dessinée en 3D (la vue reste au quai).

### Aiguilles commandées (`Aiguilles`, RefCounted)

D'après `aiguillages` de M6.json (hors `hors_axe` et croisements) : A1…A10 (A6 = bretelle
avant Place d'Italie, A10 = bretelle de Corvisart, une pointe par voie). Position `normale`
ou `deviee` ; champs ajoutés (agent AIGUILLES, 05/12/2026) : `commande` (`pcc` / `locale`),
`verrouillee`, `duree`, `vers`, `ligne_raccord`. `bien_placee(a)` = normale **et**
`controlee(a)` (immobile, verrouillée, commande PCC). Tant qu'une aiguille n'est pas bien
placée, le canton qui la contient est **fermé** (`Signalisation.fermer_canton`) ; le joueur
qui a lui-même mis l'aiguille déviée reçoit l'autorisation de franchir ce signal
(`autoriser_franchissement`). Manœuvre PCC 4 s (`demander`, refusée en commande locale),
manœuvre à la main 6 s (`passer_en_local`, `deverrouiller`, `manoeuvrer_main`,
`verrouiller`, `rendre_au_pcc`, utilisées par `ManoeuvreLevier`). Scénarios :
`branchement_terminus.aiguilles.forcer(id, "deviee")`. Lames : `Aiguillages.creer_lames()`.

**Bouton jaune « Aiguille »** (pupitre, décision du joueur) : agit tout de suite sur
l'aiguille devant (≤ 150 m, 300 m en mode dépôt) ; états `aucune` / `devier` / `remettre` /
`manoeuvre` / `locale` (`ReglesCommandes.ETATS_AIGUILLE`) ; appui long = état dit. Refus si
la rame roule à moins de 25 m de l'aiguille. Commandes web : `demander_aiguille`,
`confirmer_aiguille`, `manoeuvrer_aiguille` (levier à pied).

**Itinéraire réel** (`ItineraireVoie`, `core/terminus_itineraire.gd`, `Trajet.itineraire`) :
pointe prise déviée → la rame suit la diagonale (bretelle : autre voie) ou la voie de
service (décalage latéral dans `Trajet.transform`). Départ à contre-voie après le changement
de cabine à Place d'Italie / Corvisart (`preparer_depart_inverse`). Le piéton suit via
`EmpriseRame.x_rame(pk)`.

**Événements de passage (pour le son, agent SON)** : `BranchementTerminus.passage_aiguille(evt)`
et `session.evenement.emit("aiguille_passage", evt)`, un par élément franchi par la tête :
`{id, element: "pointe"|"coeur", en_pointe, deviee, talonnee, non_controlee, pk, type:
"simple"|"bretelle", vers, position, vitesse_kmh}`. `audio.jouer("joint_rail")` reste joué.
Fautes : `aiguille_talonnee`, `aiguille_mal_placee` (talon mal placé), `aiguille_en_manoeuvre`
(pointe non contrôlée), `aiguille_deviee_vite` (> 30 km/h), `itineraire_errone`.

**Sons du levier** : `audio/sons/aiguilles/{moteur,verrou,levier,lames}_aiguille.wav`
(AudioStreamPlayer3D au boîtier ; à défaut `joint_rail`).

**Mode Garage et dépôt** : trajet de `data/trajets.json` avec `"manoeuvre": {type: "atelier"
| "demi_tour", aiguille_pk, titre, consigne}` → `ManoeuvreDepot` ; meta de session
`mode_depot` = `{type, aiguille, reussi}`. `Terminus.trouver_inverse` ignore ces trajets.

### Cabines (`Cabine`, `CameraCabine`)

Pupitre MP89CC dans la bande basse (≈ 6 % de l'écran) : manipulateur à gauche, clé (visible
seulement cabine allumée), tachymètre à aiguille (0–80 km/h), 6 voyants (couleur + place
fixe), écran d'aide, boutons-poussoirs, radio et combiné. Deux maillages : tunnel/station et
air libre (`UV2.x = 3`, jour à l'abri : la cabine n'est plus noire sur le viaduc), choisis
chaque image selon la position de la caméra. Deux cabines (tête et queue), chacune allumée
ou éteinte (`etat_cabines()`, `allumer_cabine()`), échangées par `finir_marche()`.

### Limites connues

- `Monde` n'a pas de `changer_trajet(t)` : `BranchementTerminus` remplace `monde.trajet`,
  `monde.plan` et reconfigure les morceaux (lampes de tunnel du premier trajet gardées).
  L'agent Environnement peut ajouter `Monde.changer_trajet(t)`, appelé en priorité.
- Le changement de cabine au terminus reste instantané ; depuis 12/2026, à Place d'Italie et
  Corvisart, la rame repart à contre-voie et passe vraiment sur l'autre voie par la bretelle
  déviée. Ailleurs (Denfert-Rochereau, Nation) elle est remise sur la voie du sens ; les rames
  du jeu qui chevaucheraient sa place sont retirées. ⚠️ Les rames du trafic ne voient pas la
  rame du joueur à contre-voie.
- L'état du terminus n'est pas sauvegardé (une reprise en pleine séquence repart à quai).
