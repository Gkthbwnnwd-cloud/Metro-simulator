class_name AudioDirector
extends Node
## Directeur du son (rame MP89CC sur pneus, ligne 6) : la rame du joueur, la voie, les lieux
## et les rames entendues de l'extérieur.
##
## Contrat : docs/contrats/audio.md. Lecteurs NON positionnels : seuls volume_db et pitch_scale
## changent (pas d'effet de bus sur Safari) ; MixageRame calcule les cibles, _process() les
## rejoint en douceur. Lieux : variantes pré-calculées (tunnel, station, air libre) mélangées
## selon le « lieu du son » (tunnel, station, station aérienne, tranchée, rampe, viaduc), en
## fondu lent ; chocs de la voie dans la version du lieu (échos du tunnel, de la voûte, des
## immeubles et de la Seine sur le viaduc). L'auditeur est la caméra active : en cabine, ou à
## pied (la rame du joueur et celles du trafic s'entendent alors de l'extérieur, plus ou moins
## fort et étouffées selon la distance et l'endroit : bord du quai, fond, escalier).
## Signaux et voix jamais couverts. Polyphonie bornée (MAX_SONS_SIMULTANES).
## Sons du joueur : un fichier audio/sons/joueur/<nom>.wav (ou .ogg) remplace le son <nom>
## (docs/ligne6/ajouter_mes_sons.md).

const DOSSIER: String = "res://audio/sons/"
const DOSSIER_JOUEUR: String = "res://audio/sons/joueur/"
const CHEMIN_MANIFESTE: String = "res://audio/sons/manifest.json"
const CHEMIN_MANIFESTE_JOUEUR: String = "res://audio/sons/joueur/joueur.json"
const VOLUME_MIN: float = 0.0005          # en dessous, la couche est arrêtée
const ATTENUATION_VOIX_DB: float = -12.0  # baisse des bruits pendant une voix
const ATTENUATION_REPERE_DB: float = -6.0 # baisse des bruits pendant un son-repère
const LISSAGE_RAPIDE: float = 8.0         # vitesse de convergence (1/s) des couches du train
const LISSAGE_AMBIANCE: float = 1.2       # fondu lent entre ambiances
const LISSAGE_LIEU: float = 1.5           # fondu entre lieux (tunnel ↔ air libre ≈ 1,5 s)
const LISSAGE_VOIX: float = 5.0
const LISSAGE_EXTERIEUR: float = 4.0      # rames du trafic
const NB_LECTEURS_PONCTUELS: int = 12    # joints (4 chocs par joint, jamais sautés : reprise du plus ancien) + signaux
const MAX_SONS_SIMULTANES: int = 32       # tous lecteurs confondus (iPhone : pas de surcharge)
const LIEUX: Array = ["tunnel", "station", "air_libre"]
const VOLUME_MAX_COUCHE: float = 1.5
const MARGE_BRUITS_DB: float = -4.0       # marge des bruits sous le limiteur (voir _en_db)

## Couches en boucle (noms logiques, sans extension).
const COUCHES: Array = [
	"roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
	"roulement_pneus_grave", "roues_guidage", "moteur_traction",
	"moteur_traction_haut", "freinage_electrique", "freinage", "crissement_courbe",
	"compresseur", "ventilation_cabine", "ambiance_quai", "ambiance_tunnel", "ambiance_viaduc",
	"vent_tunnel", "roulement_fer", "vibration_viaduc", "grondement_survitesse",
]
## Couches pré-calculées par lieu : « nom » (tunnel), « nom_station », « nom_air_libre ».
const COUCHES_LIEU: Array = [
	"roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
	"roulement_pneus_grave", "roues_guidage", "moteur_traction",
]
## Autres noms de zone acceptés.
const ALIAS_ZONES: Dictionary = {"viaduc": "air_libre", "aerien": "air_libre", "pont": "air_libre"}
## Lieux du son → poids des trois variantes pré-calculées.
const POIDS_LIEUX: Dictionary = {
	"tunnel": {"tunnel": 1.0},
	"station": {"station": 1.0},
	"station_aerienne": {"air_libre": 0.7, "station": 0.3},  # quai sous verrière, ouvert
	"tranchee": {"air_libre": 0.85, "tunnel": 0.15},          # deux murs proches, ciel ouvert
	"rampe": {"air_libre": 0.75, "tunnel": 0.25},
	"viaduc": {"air_libre": 1.0},
	"air_libre": {"air_libre": 1.0},
}
## Lieux du son → ambiances (volume visé de chacune).
const AMBIANCES_LIEUX: Dictionary = {
	"tunnel": {"ambiance_tunnel": 1.0},
	"station": {"ambiance_quai": 1.0, "ambiance_tunnel": 0.15},
	"station_aerienne": {"ambiance_viaduc": 0.8, "ambiance_quai": 0.35},
	"tranchee": {"ambiance_viaduc": 0.6, "ambiance_tunnel": 0.35},
	"rampe": {"ambiance_viaduc": 0.8, "ambiance_tunnel": 0.2},
	"viaduc": {"ambiance_viaduc": 1.0},
	"air_libre": {"ambiance_viaduc": 1.0},
}
## Souffle de la vitesse selon le lieu (fort en tunnel : air poussé).
const VENT_LIEUX: Dictionary = {"tunnel": 1.0, "station": 0.45, "station_aerienne": 0.4,
	"tranchee": 0.75, "rampe": 0.65, "viaduc": 0.55, "air_libre": 0.55}
## Grondement du tablier métallique : viaduc et stations aériennes (sur le viaduc).
const TABLIER_LIEUX: Dictionary = {"viaduc": 1.0, "station_aerienne": 0.5}
## Version pré-calculée des chocs de la voie selon le lieu du son.
const VARIANTE_JOINT: Dictionary = {"tunnel": "tunnel", "station": "station",
	"station_aerienne": "viaduc", "tranchee": "tranchee", "rampe": "tranchee",
	"viaduc": "viaduc", "air_libre": "air_libre"}
const VARIANTE_AIGUILLE: Dictionary = {"tunnel": "tunnel", "station": "station",
	"station_aerienne": "air_libre", "tranchee": "tunnel", "rampe": "air_libre",
	"viaduc": "air_libre", "air_libre": "air_libre"}
## Couches qui suivent le fondu lent.
const COUCHES_LENTES: Array = [
	"ambiance_quai", "ambiance_tunnel", "ambiance_viaduc", "compresseur", "ventilation_cabine",
]
## Catégories de volume réglables par le joueur (clé de réglage « volume_<catégorie> »).
const CATEGORIES: Dictionary = {
	"moteurs": ["moteur_traction", "moteur_traction_haut", "freinage_electrique", "compresseur"],
	"roulement": ["roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
			"roulement_pneus_grave", "roues_guidage", "freinage",
			"crissement_courbe", "joint_rail", "frein_fin_arret", "roulement_fer",
			"vibration_viaduc", "frotteur_rampe", "joint_piste", "aiguille_choc",
			"grondement_survitesse"],
	"ambiance": ["ambiance_quai", "ambiance_tunnel", "ambiance_viaduc", "ventilation_cabine", "vent_tunnel",
			"chuintement_air", "rame_croisee_viaduc", "croisement_tunnel", "rame_ext",
			"rame_depart_quai_aerien", "rame_arrivee_quai_aerien",
			"portes_ouverture", "portes_fermeture"],
}
## Sous-catégories (nouveaux réglages, 12/2026) : volume = couche mère × sous-couche.
const SOUS_CATEGORIES: Dictionary = {
	"joints": ["joint_rail", "joint_piste", "aiguille_choc", "frotteur_rampe", "roulement_fer"],
	"courbes": ["crissement_courbe"],
	"vent": ["vent_tunnel"],
	"freins": ["freinage_electrique", "freinage", "frein_fin_arret", "chuintement_air"],
	"rames_croisees": ["rame_croisee_viaduc", "croisement_tunnel", "rame_ext",
			"rame_depart_quai_aerien", "rame_arrivee_quai_aerien"],
}
## Chocs de la voie : JAMAIS sautés (le joueur doit entendre chaque joint et chaque aiguille) ;
## sans lecteur libre, ils reprennent le lecteur du choc de voie le plus ancien (dans sa traîne).
const CHOCS_VOIE: Array = ["joint_piste", "aiguille_choc"]
## Sons ponctuels secondaires : sautés plutôt que de couper un autre son (polyphonie).
const SECONDAIRES: Array = ["joint_rail", "chuintement_air", "frein_fin_arret", "frotteur_rampe",
	"joint_piste_tunnel", "joint_piste_station", "joint_piste_air_libre", "joint_piste_viaduc",
	"joint_piste_tranchee", "aiguille_choc_tunnel", "aiguille_choc_station", "aiguille_choc_air_libre"]
## Signaux de sécurité et d'interface (catégorie « reperes ») : jamais atténués.
const NON_ATTENUES: Array = [
	"alerte", "urgence", "bip_repere", "cran", "cran_neutre", "bouton", "radio_bip",
	"carillon_annonce", "sonnerie_fermeture", "klaxon", "test_son", "choc",
]
## Couches de la rame du joueur entendues de l'intérieur seulement (baissées à pied).
const INTERIEUR: Array = ["ventilation_cabine", "moteur_traction_haut"]

var _manifeste: Dictionary = {}
var _manifeste_joueur: Dictionary = {}
var _flux: Dictionary = {}          # fichier sans extension -> AudioStream (ou null)
var _lecteurs: Dictionary = {}      # fichier sans extension -> AudioStreamPlayer en boucle
var _vol_cible: Dictionary = {}     # couche -> volume visé
var _vol_actuel: Dictionary = {}    # couche -> volume courant
var _hauteur_cible: Dictionary = {} # couche -> pitch_scale visé
var _poids_lieu: Dictionary = {"tunnel": 1.0, "station": 0.0, "air_libre": 0.0}
var _lieu: String = "tunnel"        # variante dominante (compatibilité)
var lieu_son: String = "tunnel"     # lieu du son (voir POIDS_LIEUX)
var _ponctuels: Array[AudioStreamPlayer] = []
var _prochain_ponctuel: int = 0
var _lancements: int = 0            # compteur des sons ponctuels lancés (le plus ancien est repris)
var _volume_general: float = 1.0
var _volumes: Dictionary = {"moteurs": 1.0, "roulement": 1.0, "ambiance": 1.0, "reperes": 1.0,
	"joints": 1.0, "courbes": 1.0, "vent": 1.0, "freins": 1.0, "rames_croisees": 1.0}
var _voix_active: bool = false
var _repere_restant: float = 0.0    # durée restante du son-repère en cours (s)
var _attenuation: float = 1.0       # facteur linéaire courant (voix, repère)
var _differes: Array = []           # [délai, nom, volume, hauteur] (essieux, bogies)
var _mixage: MixageRame
## Contexte de la voie (BranchementTrafic) : pk, section, station_aerienne, rames.
var _contexte: Dictionary = {}
var _exterieur := SonRamesExterieures.new()
var _voix_ext: Array = []           # [{id, clair, etouffe, vol, cible, h, et, nom_clair}]
## Auditeur : "cabine" ou "pieton", position et vitesse (lissée) de la caméra active.
var ecoute: Dictionary = {"mode": "cabine", "position": Vector3.ZERO, "vitesse": Vector3.ZERO,
	"lieu": "cabine", "hauteur": 2.05}
var _ecoute_pret: bool = false
var _facteur_rame: float = 1.0      # rame du joueur entendue de l'extérieur (à pied)


func _ready() -> void:
	_charger_manifeste()
	var refs: Dictionary = {}
	for element in COUCHES:
		var nom: String = element
		refs[nom] = float(_info(nom).get("vitesse_ref_kmh", 40.0))
		_vol_cible[nom] = 0.0
		_vol_actuel[nom] = 0.0
		_hauteur_cible[nom] = 1.0
		for fichier in _fichiers_de(nom):
			var lecteur: AudioStreamPlayer = AudioStreamPlayer.new()
			lecteur.name = "Boucle_" + fichier
			lecteur.stream = _charger_flux(fichier)
			add_child(lecteur)
			_lecteurs[fichier] = lecteur
	_mixage = MixageRame.new(refs)
	for i in NB_LECTEURS_PONCTUELS:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Ponctuel_%d" % i
		add_child(p)
		_ponctuels.append(p)
	for i in SonRamesExterieures.NB_VOIX:
		var clair := AudioStreamPlayer.new()
		clair.name = "Exterieur_%d" % i
		add_child(clair)
		var sourd := AudioStreamPlayer.new()
		sourd.name = "Exterieur_%d_etouffe" % i
		sourd.stream = _charger_flux("rame_ext_etouffee")
		add_child(sourd)
		_voix_ext.append({"id": "", "clair": clair, "etouffe": sourd, "vol": 0.0, "cible": 0.0,
			"h": 1.0, "et": 0.0, "nom_clair": ""})


## Met à jour le mélange d'après l'état de la simulation (appelé à chaque image).
func mettre_a_jour(etat: Dictionary, delta: float) -> void:
	var zone: String = str(etat.get("zone", "tunnel"))
	var e := etat.duplicate()
	if _contexte.has("pk") and not e.has("pk"):
		e["pk"] = _contexte["pk"]
	lieu_son = lieu_du_son(zone, str(_contexte.get("section", "")), bool(_contexte.get("station_aerienne", false)))
	_lieu = _variante_dominante(lieu_son)
	var visees: Dictionary = _mixage.calculer(e, delta)
	for nom in visees:
		_vol_cible[nom] = clampf(float(visees[nom][0]), 0.0, 1.0)
		_hauteur_cible[nom] = float(visees[nom][1])
	# Ambiances du lieu, souffle de la vitesse, tablier du viaduc.
	var f_tunnel: float = float(_vol_cible["ambiance_tunnel"])
	var amb: Dictionary = AMBIANCES_LIEUX[lieu_son]
	_vol_cible["ambiance_quai"] = float(amb.get("ambiance_quai", 0.0))
	_vol_cible["ambiance_tunnel"] = f_tunnel * float(amb.get("ambiance_tunnel", 0.0))
	_vol_cible["ambiance_viaduc"] = float(amb.get("ambiance_viaduc", 0.0))
	_vol_cible["vent_tunnel"] = float(_vol_cible["vent_tunnel"]) * float(VENT_LIEUX[lieu_son])
	_vol_cible["vibration_viaduc"] = float(_vol_cible["vibration_viaduc"]) * float(TABLIER_LIEUX.get(lieu_son, 0.0))
	# Rame du joueur entendue de l'extérieur quand il est à pied.
	for nom in COUCHES:
		if not str(nom).begins_with("ambiance"):
			_vol_cible[nom] = float(_vol_cible[nom]) * _facteur_rame * (0.4 if INTERIEUR.has(nom) and _facteur_rame < 1.0 else 1.0)
	# Rames du trafic (et souffle d'air d'une rame qui arrive).
	_mettre_a_jour_exterieur(delta)
	if _exterieur.souffle > float(_vol_cible["vent_tunnel"]):
		_vol_cible["vent_tunnel"] = _exterieur.souffle
		_hauteur_cible["vent_tunnel"] = 0.8
	for ev in _mixage.evenements:
		var nom_ev := nom_ponctuel(str(ev[0]), lieu_son)
		var vol_ev := float(ev[1]) * _facteur_rame
		if float(ev[3]) > 0.0:
			_differes.append([float(ev[3]), nom_ev, vol_ev, float(ev[2])])
		else:
			_jouer_ponctuel(nom_ev, vol_ev, float(ev[2]))
	for ev in _exterieur.evenements:
		_jouer_ponctuel(str(ev[0]), float(ev[1]), float(ev[2]))


## Lieu du son d'après la zone (Monde.zone), la section de la ligne (LineData.section) et le
## type de station. zone : "tunnel" | "station" | "air_libre" (alias "viaduc", "pont").
static func lieu_du_son(zone: String, section: String, station_aerienne: bool) -> String:
	if zone == "station":
		return "station_aerienne" if station_aerienne else "station"
	if zone == "tunnel" or (zone not in ["air_libre", "viaduc", "aerien", "pont"]):
		return "tunnel"
	match section:
		"viaduc", "pont":
			return "viaduc"
		"tranchee":
			return "tranchee"
		"rampe":
			return "rampe"
	return "viaduc" if zone != "air_libre" else "air_libre"


## Nom du fichier d'un son ponctuel de la voie dans la version du lieu.
static func nom_ponctuel(nom: String, lieu: String) -> String:
	if nom == "joint_piste":
		return "joint_piste_" + str(VARIANTE_JOINT.get(lieu, "tunnel"))
	if nom == "aiguille_choc":
		return "aiguille_choc_" + str(VARIANTE_AIGUILLE.get(lieu, "tunnel"))
	return nom


static func _variante_dominante(lieu: String) -> String:
	var meilleur := "tunnel"
	var p := -1.0
	var poids: Dictionary = POIDS_LIEUX[lieu]
	for v in poids:
		if float(poids[v]) > p:
			p = float(poids[v])
			meilleur = v
	return meilleur


## Contexte de la voie, donné à chaque pas par BranchementTrafic :
## {pk, section, station_aerienne, aiguilles: [{pk, pk_coeur}], rames: [... voir
##  SonRamesExterieures.calculer]}.
func regler_contexte(c: Dictionary) -> void:
	_contexte = c
	if c.has("aiguilles") and _mixage != null:
		_mixage.aiguilles = c["aiguilles"]


## Joue un son ponctuel par son nom de fichier sans extension (ex. "sonnerie_fermeture").
func jouer(evenement: String) -> void:
	_jouer_ponctuel(nom_ponctuel(evenement, lieu_son), 1.0, 1.0)


## Son placé dans le monde (compatibilité) : lecteur renvoyé, libéré seul à la fin.
## Les rames du trafic passent désormais par regler_contexte (Doppler, occlusion).
func jouer_spatial(nom: String, position_monde: Vector3,
		volume: float = 1.0) -> AudioStreamPlayer3D:
	var flux: AudioStream = _charger_flux(nom)
	if flux == null or nb_sons_actifs() >= MAX_SONS_SIMULTANES:
		return null
	var lecteur: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	lecteur.name = "Spatial_" + nom
	lecteur.stream = flux
	lecteur.unit_size = 12.0
	lecteur.max_distance = 400.0
	lecteur.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(lecteur)
	lecteur.global_position = position_monde
	lecteur.volume_db = _en_db(volume * _facteur(nom), nom)
	lecteur.finished.connect(lecteur.queue_free)
	lecteur.play()
	return lecteur


## Atténue les bruits du train et des ambiances pendant qu'une voix parle.
func baisser_pour_voix(actif: bool) -> void:
	_voix_active = actif


## Volume général du jeu (0 = muet, 1 = normal).
func regler_volume_general(lineaire: float) -> void:
	_volume_general = clampf(lineaire, 0.0, 2.0)


## Réglages volume_<catégorie> (0.0 .. 1.5, défaut 1.0) : moteurs, roulement, ambiance,
## reperes, et les sous-couches joints, courbes, vent, freins, rames_croisees ; les autres
## clés (volume_voix…) sont ignorées ici.
func regler_volumes(v: Dictionary) -> void:
	for categorie in _volumes:
		var cle: String = "volume_" + str(categorie)
		if v.has(cle):
			_volumes[categorie] = clampf(float(v[cle]), 0.0, VOLUME_MAX_COUCHE)


## Nombre de lecteurs qui jouent en ce moment (borné par MAX_SONS_SIMULTANES).
func nb_sons_actifs() -> int:
	var n := 0
	for c in get_children():
		if c is AudioStreamPlayer and _joue(c as AudioStreamPlayer):
			n += 1
		elif c is AudioStreamPlayer3D and (c as AudioStreamPlayer3D).playing:
			n += 1
	return n


## Lecture simulée (tests sans haut-parleur ni arbre) : la lecture est seulement notée.
var simulation := false


func _joue(l: AudioStreamPlayer) -> bool:
	return bool(l.get_meta("joue", false)) if simulation else l.playing


func _lancer(l: AudioStreamPlayer) -> void:
	if simulation:
		l.set_meta("joue", true)
	else:
		l.play()


func _arreter(l: AudioStreamPlayer) -> void:
	if simulation:
		l.set_meta("joue", false)
	else:
		l.stop()


func _process(delta: float) -> void:
	_suivre_ecoute(delta)
	_repere_restant = maxf(0.0, _repere_restant - delta)
	var but: float = 1.0
	if _voix_active:
		but = db_to_linear(ATTENUATION_VOIX_DB)
	elif _repere_restant > 0.0:
		but = db_to_linear(ATTENUATION_REPERE_DB)
	_attenuation = lerpf(_attenuation, but, 1.0 - exp(-LISSAGE_VOIX * delta))
	var k_lieu: float = 1.0 - exp(-LISSAGE_LIEU * delta)
	var poids_vises: Dictionary = POIDS_LIEUX.get(lieu_son, {"tunnel": 1.0})
	for lieu in LIEUX:
		_poids_lieu[lieu] = lerpf(float(_poids_lieu[lieu]), float(poids_vises.get(lieu, 0.0)), k_lieu)
	for element in COUCHES:
		var nom: String = element
		var lissage: float = LISSAGE_AMBIANCE if COUCHES_LENTES.has(nom) else LISSAGE_RAPIDE
		var k: float = 1.0 - exp(-lissage * delta)
		var actuel: float = lerpf(float(_vol_actuel[nom]), float(_vol_cible[nom]), k)
		_vol_actuel[nom] = actuel
		for fichier in _fichiers_de(nom):
			# Fondu à puissance constante entre lieux : racine des poids.
			var poids: float = sqrt(float(_poids_lieu[_lieu_de(nom, fichier)])) if COUCHES_LIEU.has(nom) else 1.0
			_regler_lecteur(_lecteurs[fichier], fichier, nom, actuel * poids, k)
	_regler_exterieur(delta)
	for i in range(_differes.size() - 1, -1, -1):
		_differes[i][0] -= delta
		if _differes[i][0] <= 0.0:
			var d: Array = _differes[i]
			_differes.remove_at(i)
			_jouer_ponctuel(d[1], d[2], d[3])


# ------------------------------------------------------------------ auditeur

## L'auditeur suit la caméra active : cabine (CameraCabine) ou piéton (autre caméra).
func _suivre_ecoute(delta: float) -> void:
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	var cab := get_tree().get_first_node_in_group("camera_cabine") as Node3D
	if cam == null:
		return
	var pos := cam.global_position
	if _ecoute_pret and delta > 0.0:
		var v := (pos - (ecoute["position"] as Vector3)) / delta
		if v.length() > 60.0: # saut de caméra (sortie de cabine) : pas une vitesse
			v = Vector3.ZERO
		ecoute["vitesse"] = (ecoute["vitesse"] as Vector3).lerp(v, 1.0 - exp(-delta * 6.0))
	ecoute["position"] = pos
	_ecoute_pret = true
	var a_pied := cab != null and cam != cab
	ecoute["mode"] = "pieton" if a_pied else "cabine"
	if not a_pied:
		ecoute["lieu"] = "cabine"
		ecoute["hauteur"] = 2.05
		_facteur_rame = 1.0
		return
	var lieu := "quai"
	var bp := get_parent().get_node_or_null("BranchementPieton") if get_parent() != null else null
	if bp != null and bp.get("pieton") is Object:
		lieu = str((bp.get("pieton") as Object).get("lieu"))
	ecoute["lieu"] = lieu
	# Hauteur au-dessus de la voie : la caméra de cabine est à 2,05 m au-dessus des pistes.
	ecoute["hauteur"] = pos.y - (cab.global_position.y - 2.05) - 1.65
	_facteur_rame = facteur_rame_a_pied(pos.distance_to(cab.global_position), lieu, float(ecoute["hauteur"]))


## Volume de la rame du joueur entendue à pied (distance à la cabine, endroit).
static func facteur_rame_a_pied(distance: float, lieu: String, hauteur: float) -> float:
	if lieu == "rame":
		return 0.8
	var o := SonRamesExterieures.occlusion(lieu, 0.0, hauteur)
	return clampf(SonRamesExterieures.gain_distance(distance) * 1.4 * float(o[0]), 0.0, 1.0)


# ------------------------------------------------------------------ rames du trafic

func _mettre_a_jour_exterieur(delta: float) -> void:
	var ec := ecoute.duplicate()
	ec["souterrain"] = lieu_son in ["tunnel", "station"]
	ec["station_aerienne"] = lieu_son == "station_aerienne"
	var voix := _exterieur.calculer(_contexte.get("rames", []), ec, delta)
	var prises: Dictionary = {}
	for v in voix:
		prises[str(v["id"])] = v
	# Les voix déjà attribuées gardent leur rame ; les autres s'éteignent puis sont reprises.
	for slot in _voix_ext:
		var id := str(slot["id"])
		if id != "" and prises.has(id):
			var v: Dictionary = prises[id]
			slot["cible"] = float(v["volume"])
			slot["h"] = float(v["hauteur"])
			slot["et"] = float(v["etouffe"])
			prises.erase(id)
		else:
			slot["cible"] = 0.0
	for id in prises:
		for slot in _voix_ext:
			if float(slot["vol"]) < VOLUME_MIN and (str(slot["id"]) == "" or float(slot["cible"]) == 0.0):
				var v: Dictionary = prises[id]
				slot["id"] = id
				slot["cible"] = float(v["volume"])
				slot["h"] = float(v["hauteur"])
				slot["et"] = float(v["etouffe"])
				var nom := "rame_ext_air_libre" if str(v["lieu"]) == "air_libre" else "rame_ext_souterrain"
				if nom != str(slot["nom_clair"]):
					slot["nom_clair"] = nom
					(slot["clair"] as AudioStreamPlayer).stream = _charger_flux(nom)
				break


func _regler_exterieur(delta: float) -> void:
	var k := 1.0 - exp(-LISSAGE_EXTERIEUR * delta)
	for slot in _voix_ext:
		slot["vol"] = lerpf(float(slot["vol"]), float(slot["cible"]), k)
		if float(slot["vol"]) < VOLUME_MIN and float(slot["cible"]) == 0.0:
			slot["id"] = ""
		var et := float(slot["et"])
		# Fondu à puissance constante entre la boucle claire et la boucle étouffée.
		_regler_lecteur_ext(slot["clair"], str(slot["nom_clair"]), float(slot["vol"]) * cos(et * PI * 0.5), float(slot["h"]), k)
		_regler_lecteur_ext(slot["etouffe"], "rame_ext_etouffee", float(slot["vol"]) * sin(et * PI * 0.5), float(slot["h"]), k)


func _regler_lecteur_ext(lecteur: AudioStreamPlayer, fichier: String, vol: float, h: float, k: float) -> void:
	if lecteur.stream == null:
		return
	lecteur.pitch_scale = clampf(lerpf(lecteur.pitch_scale, h, k), 0.6, 1.6)
	if vol < VOLUME_MIN:
		if _joue(lecteur):
			_arreter(lecteur)
		return
	lecteur.volume_db = _en_db(vol * _attenuation * _facteur("rame_ext"), fichier)
	if not _joue(lecteur) and nb_sons_actifs() < MAX_SONS_SIMULTANES:
		_lancer(lecteur)


# ------------------------------------------------------------------ lecteurs

func _regler_lecteur(lecteur: AudioStreamPlayer, fichier: String, nom: String, vol: float,
		k: float) -> void:
	if lecteur.stream == null:
		return
	lecteur.pitch_scale = clampf(lerpf(lecteur.pitch_scale, float(_hauteur_cible[nom]), k), 0.6, 1.6)
	if vol < VOLUME_MIN:
		if _joue(lecteur):
			_arreter(lecteur)
		return
	lecteur.volume_db = _en_db(vol * _attenuation * _facteur(nom), fichier)
	if not _joue(lecteur) and nb_sons_actifs() < MAX_SONS_SIMULTANES:
		_lancer(lecteur)


## Fichiers d'une couche : la couche seule, ou ses trois versions de lieu.
func _fichiers_de(nom: String) -> Array:
	if COUCHES_LIEU.has(nom):
		return [nom, nom + "_station", nom + "_air_libre"]
	return [nom]


func _lieu_de(nom: String, fichier: String) -> String:
	return "tunnel" if fichier == nom else fichier.substr(nom.length() + 1)


## Famille d'un son pour les réglages : « joint_piste_viaduc » → « joint_piste »,
## « rame_ext_etouffee » → « rame_ext », « aiguille_choc_tunnel » → « aiguille_choc ».
static func famille(nom: String) -> String:
	for prefixe in ["joint_piste", "aiguille_choc", "rame_ext"]:
		if nom.begins_with(prefixe):
			return prefixe
	return nom


## Volume général × volume de la catégorie du son × volume de sa sous-couche.
func _facteur(nom: String) -> float:
	if NON_ATTENUES.has(nom):
		return _volume_general * float(_volumes["reperes"])
	var f := famille(nom)
	var v := _volume_general
	for categorie in CATEGORIES:
		if (CATEGORIES[categorie] as Array).has(f):
			v *= float(_volumes[categorie])
			break
	for sous in SOUS_CATEGORIES:
		if (SOUS_CATEGORIES[sous] as Array).has(f):
			v *= float(_volumes[sous])
	return v


func _jouer_ponctuel(nom: String, volume: float, hauteur: float) -> void:
	if volume <= 0.0001:
		return
	var flux: AudioStream = _charger_flux(nom)
	if flux == null:
		return
	var choc := est_choc_voie(nom)
	if SECONDAIRES.has(nom) and not choc and nb_sons_actifs() >= MAX_SONS_SIMULTANES:
		return
	var lecteur: AudioStreamPlayer = _lecteur_libre(nom)
	if lecteur == null and choc:
		lecteur = _plus_ancien_choc()
	elif choc and nb_sons_actifs() >= MAX_SONS_SIMULTANES and not _joue(lecteur):
		# Polyphonie totale atteinte : on reprend un choc ancien plutôt que d'en ajouter un.
		var ancien := _plus_ancien_choc()
		if ancien != null:
			lecteur = ancien
	if lecteur == null:
		return # polyphonie atteinte : un son secondaire est sauté plutôt que d'en couper un
	var facteur: float = volume * _facteur(nom)
	if NON_ATTENUES.has(nom):
		_repere_restant = maxf(_repere_restant, flux.get_length())
	else:
		facteur *= _attenuation
	lecteur.stream = flux
	lecteur.pitch_scale = clampf(hauteur, 0.5, 2.0)
	lecteur.volume_db = _en_db(facteur, nom)
	_lancements += 1
	lecteur.set_meta("ordre", _lancements)
	_lancer(lecteur)


## Vrai pour un choc de la voie (joint, aiguille), quelle que soit sa version de lieu.
static func est_choc_voie(nom: String) -> bool:
	return CHOCS_VOIE.has(famille(nom))


## Lecteur ponctuel du choc de voie lancé il y a le plus longtemps (null s'il n'y en a pas).
func _plus_ancien_choc() -> AudioStreamPlayer:
	var meilleur: AudioStreamPlayer = null
	var ordre := 0
	for p in _ponctuels:
		var joue: String = p.stream.resource_path.get_file().get_basename() if p.stream != null else ""
		if est_choc_voie(joue) and (meilleur == null or int(p.get_meta("ordre", 0)) < ordre):
			meilleur = p
			ordre = int(p.get_meta("ordre", 0))
	return meilleur


## Lecteur libre ; sinon (polyphonie de NB_LECTEURS_PONCTUELS atteinte) : un son secondaire
## (joints, détentes d'air) est sauté (null), un son important reprend le plus ancien
## lecteur qui ne joue PAS un signal de sécurité (jamais de coupure d'une alerte).
func _lecteur_libre(nom: String = "") -> AudioStreamPlayer:
	for p in _ponctuels:
		if not _joue(p):
			return p
	if SECONDAIRES.has(nom):
		return null
	for i in _ponctuels.size():
		var p: AudioStreamPlayer = _ponctuels[(_prochain_ponctuel + i) % _ponctuels.size()]
		var joue: String = p.stream.resource_path.get_file().get_basename() if p.stream != null else ""
		if not NON_ATTENUES.has(joue):
			_prochain_ponctuel = (_prochain_ponctuel + i + 1) % _ponctuels.size()
			return p
	return null


## Volume (dB) d'un lecteur : réglages × gain du manifeste ; tous les bruits (pas les signaux)
## gardent une marge de MARGE_BRUITS_DB pour que le limiteur de la page (seuil -3 dBFS) reste
## au repos et n'écrase pas les chocs des joints.
func _en_db(lineaire: float, fichier: String) -> float:
	var marge: float = 0.0 if NON_ATTENUES.has(fichier) else MARGE_BRUITS_DB
	return linear_to_db(maxf(lineaire, 0.00001)) + float(_info(fichier).get("gain_db", 0.0)) + marge


## Entrée du manifeste d'un son (clé « nom.wav » ou « nom.ogg ») ; celle du joueur d'abord.
func _info(nom: String) -> Dictionary:
	for ext in [".wav", ".ogg"]:
		if _manifeste_joueur.has(nom + ext) and _fichier_joueur(nom) != "":
			return _manifeste_joueur[nom + ext]
	for ext in [".wav", ".ogg"]:
		if _manifeste.has(nom + ext):
			return _manifeste[nom + ext]
	return {}


func _charger_manifeste() -> void:
	var texte: String = FileAccess.get_file_as_string(CHEMIN_MANIFESTE)
	var donnees: Variant = JSON.parse_string(texte) if texte != "" else null
	if donnees is Dictionary:
		_manifeste = donnees
	else:
		push_warning("AudioDirector : manifest.json illisible, réglages par défaut.")
	if FileAccess.file_exists(CHEMIN_MANIFESTE_JOUEUR):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHEMIN_MANIFESTE_JOUEUR))
		if j is Dictionary:
			_manifeste_joueur = j


## Chemin du son du joueur qui remplace `nom` ("" s'il n'y en a pas).
func _fichier_joueur(nom: String) -> String:
	for ext in [".wav", ".ogg"]:
		if ResourceLoader.exists(DOSSIER_JOUEUR + nom + ext):
			return DOSSIER_JOUEUR + nom + ext
	return ""


## Vrai si le son `nom` vient d'un enregistrement du joueur (audio/sons/joueur/).
func vient_du_joueur(nom: String) -> bool:
	return _fichier_joueur(nom) != ""


## Charge un son (une seule fois) et règle la boucle d'après le manifeste. Un fichier du
## joueur (audio/sons/joueur/<nom>.wav|.ogg) remplace le son du jeu.
func _charger_flux(nom: String) -> AudioStream:
	if _flux.has(nom):
		return _flux[nom]
	var chemin: String = _fichier_joueur(nom)
	if chemin == "":
		chemin = DOSSIER + nom + (".ogg" if _manifeste.has(nom + ".ogg") else ".wav")
	var flux: AudioStream = null
	if ResourceLoader.exists(chemin):
		flux = load(chemin) as AudioStream
	elif _manifeste.has(nom + ".wav") or _manifeste.has(nom + ".ogg"):
		push_warning("AudioDirector : son introuvable " + chemin)
	var info: Dictionary = _info(nom)
	if flux is AudioStreamOggVorbis:
		(flux as AudioStreamOggVorbis).loop = bool(info.get("boucle", false))
	if flux is AudioStreamWAV and bool(info.get("boucle", false)):
		var wav: AudioStreamWAV = flux as AudioStreamWAV
		var echantillons: int = int(info.get("echantillons", round(wav.get_length() * wav.mix_rate)))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = echantillons
	_flux[nom] = flux
	return flux
