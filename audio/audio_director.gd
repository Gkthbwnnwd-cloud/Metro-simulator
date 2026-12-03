class_name AudioDirector
extends Node
## Directeur du son de la cabine (rame MP89CC sur pneus, ligne 6).
##
## Contrat : docs/contrats/audio.md. Lecteurs NON positionnels : seuls volume_db et pitch_scale
## changent (pas d'effet de bus sur Safari) ; MixageRame calcule les cibles, _process() les
## rejoint en douceur. Variantes pré-calculées par zone ("tunnel", "station", "air_libre",
## alias "viaduc") en fondu lent, chaque zone a son ambiance stéréo. Signaux et voix jamais
## couverts : les autres couches baissent pendant une voix et pendant un son-repère.

const DOSSIER: String = "res://audio/sons/"
const CHEMIN_MANIFESTE: String = "res://audio/sons/manifest.json"
const VOLUME_MIN: float = 0.0005          # en dessous, la couche est arrêtée
const ATTENUATION_VOIX_DB: float = -12.0  # baisse des bruits pendant une voix
const ATTENUATION_REPERE_DB: float = -6.0 # baisse des bruits pendant un son-repère
const LISSAGE_RAPIDE: float = 8.0         # vitesse de convergence (1/s) des couches du train
const LISSAGE_AMBIANCE: float = 1.2       # fondu lent entre ambiances
const LISSAGE_LIEU: float = 1.5           # fondu entre variantes tunnel / station / air libre
const LISSAGE_VOIX: float = 5.0
const NB_LECTEURS_PONCTUELS: int = 8
const LIEUX: Array = ["tunnel", "station", "air_libre"]
const VOLUME_MAX_COUCHE: float = 1.5

## Couches en boucle (noms logiques, sans extension).
const COUCHES: Array = [
	"roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
	"roulement_pneus_grave", "roues_guidage", "moteur_traction",
	"moteur_traction_haut", "freinage_electrique", "freinage", "crissement_courbe",
	"compresseur", "ventilation_cabine", "ambiance_quai", "ambiance_tunnel", "ambiance_viaduc",
	"vent_tunnel",
]
## Couches pré-calculées par lieu : « nom » (tunnel), « nom_station », « nom_air_libre ».
const COUCHES_LIEU: Array = [
	"roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
	"roulement_pneus_grave", "roues_guidage", "moteur_traction",
]
## Autres noms de zone acceptés.
const ALIAS_ZONES: Dictionary = {"viaduc": "air_libre", "aerien": "air_libre", "pont": "air_libre"}
## Couches qui suivent le fondu lent.
const COUCHES_LENTES: Array = [
	"ambiance_quai", "ambiance_tunnel", "ambiance_viaduc", "compresseur", "ventilation_cabine",
]
## Catégories de volume réglables par le joueur (clé de réglage « volume_<catégorie> »).
const CATEGORIES: Dictionary = {
	"moteurs": ["moteur_traction", "moteur_traction_haut", "freinage_electrique", "compresseur"],
	"roulement": ["roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
			"roulement_pneus_grave", "roues_guidage", "freinage",
			"crissement_courbe", "joint_rail", "frein_fin_arret"],
	"ambiance": ["ambiance_quai", "ambiance_tunnel", "ambiance_viaduc", "ventilation_cabine", "vent_tunnel",
			"chuintement_air", "rame_croisee_viaduc",
			"portes_ouverture", "portes_fermeture"],
}
## Sons ponctuels secondaires : sautés plutôt que de couper un autre son (polyphonie).
const SECONDAIRES: Array = ["joint_rail", "chuintement_air", "frein_fin_arret"]
## Signaux de sécurité et d'interface (catégorie « reperes ») : jamais atténués.
const NON_ATTENUES: Array = [
	"alerte", "urgence", "bip_repere", "cran", "cran_neutre", "bouton", "radio_bip",
	"carillon_annonce", "sonnerie_fermeture", "klaxon", "test_son", "choc",
]

var _manifeste: Dictionary = {}
var _flux: Dictionary = {}          # fichier sans extension -> AudioStream (ou null)
var _lecteurs: Dictionary = {}      # fichier sans extension -> AudioStreamPlayer en boucle
var _vol_cible: Dictionary = {}     # couche -> volume visé
var _vol_actuel: Dictionary = {}    # couche -> volume courant
var _hauteur_cible: Dictionary = {} # couche -> pitch_scale visé
var _poids_lieu: Dictionary = {"tunnel": 1.0, "station": 0.0, "air_libre": 0.0}
var _lieu: String = "tunnel"
var _ponctuels: Array[AudioStreamPlayer] = []
var _prochain_ponctuel: int = 0
var _volume_general: float = 1.0
var _volumes: Dictionary = {"moteurs": 1.0, "roulement": 1.0, "ambiance": 1.0, "reperes": 1.0}
var _voix_active: bool = false
var _repere_restant: float = 0.0    # durée restante du son-repère en cours (s)
var _attenuation: float = 1.0       # facteur linéaire courant (voix, repère)
var _differes: Array = []           # [délai, nom, volume, hauteur] (2e chocs de bogie)
var _mixage: MixageRame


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


## Met à jour le mélange d'après l'état de la simulation (appelé à chaque image).
func mettre_a_jour(etat: Dictionary, delta: float) -> void:
	var zone: String = str(etat.get("zone", "tunnel"))
	zone = str(ALIAS_ZONES.get(zone, zone))
	_lieu = zone if LIEUX.has(zone) else "tunnel"
	var visees: Dictionary = _mixage.calculer(etat, delta)
	for nom in visees:
		_vol_cible[nom] = clampf(float(visees[nom][0]), 0.0, 1.0)
		_hauteur_cible[nom] = float(visees[nom][1])
	# Ambiances : quai en station, souffle du tunnel en tunnel, ville et vent sur le viaduc.
	var f_tunnel: float = float(_vol_cible["ambiance_tunnel"])
	_vol_cible["ambiance_quai"] = 1.0 if _lieu == "station" else 0.0
	var part_tunnel: float = float({"tunnel": 1.0, "station": 0.15}.get(_lieu, 0.0))
	_vol_cible["ambiance_tunnel"] = f_tunnel * part_tunnel
	_vol_cible["ambiance_viaduc"] = 1.0 if _lieu == "air_libre" else 0.0
	# Souffle de la vitesse : fort en tunnel (air poussé), plus léger en station et dehors.
	_vol_cible["vent_tunnel"] = float(_vol_cible["vent_tunnel"]) * float(
			{"tunnel": 1.0, "station": 0.45, "air_libre": 0.55}.get(_lieu, 1.0))
	for ev in _mixage.evenements:
		if float(ev[3]) > 0.0:
			_differes.append([float(ev[3]), str(ev[0]), float(ev[1]), float(ev[2])])
		else:
			_jouer_ponctuel(str(ev[0]), float(ev[1]), float(ev[2]))


## Joue un son ponctuel par son nom de fichier sans extension (ex. "sonnerie_fermeture").
func jouer(evenement: String) -> void:
	_jouer_ponctuel(evenement, 1.0, 1.0)


## Son placé dans le monde (rames croisées) : lecteur renvoyé, libéré seul à la fin
## (un son en boucle doit être arrêté par l'appelant avec queue_free()).
func jouer_spatial(nom: String, position_monde: Vector3,
		volume: float = 1.0) -> AudioStreamPlayer3D:
	var flux: AudioStream = _charger_flux(nom)
	if flux == null:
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


## Réglages volume_moteurs, volume_roulement, volume_ambiance, volume_reperes (0.0 .. 1.5,
## défaut 1.0) ; les autres clés (volume_voix…) sont ignorées ici.
func regler_volumes(v: Dictionary) -> void:
	for categorie in _volumes:
		var cle: String = "volume_" + str(categorie)
		if v.has(cle):
			_volumes[categorie] = clampf(float(v[cle]), 0.0, VOLUME_MAX_COUCHE)


func _process(delta: float) -> void:
	_repere_restant = maxf(0.0, _repere_restant - delta)
	var but: float = 1.0
	if _voix_active:
		but = db_to_linear(ATTENUATION_VOIX_DB)
	elif _repere_restant > 0.0:
		but = db_to_linear(ATTENUATION_REPERE_DB)
	_attenuation = lerpf(_attenuation, but, 1.0 - exp(-LISSAGE_VOIX * delta))
	var k_lieu: float = 1.0 - exp(-LISSAGE_LIEU * delta)
	for lieu in LIEUX:
		_poids_lieu[lieu] = lerpf(float(_poids_lieu[lieu]), 1.0 if lieu == _lieu else 0.0, k_lieu)
	for element in COUCHES:
		var nom: String = element
		var lissage: float = LISSAGE_AMBIANCE if COUCHES_LENTES.has(nom) else LISSAGE_RAPIDE
		var k: float = 1.0 - exp(-lissage * delta)
		var actuel: float = lerpf(float(_vol_actuel[nom]), float(_vol_cible[nom]), k)
		_vol_actuel[nom] = actuel
		for fichier in _fichiers_de(nom):
			var poids: float = float(_poids_lieu[_lieu_de(nom, fichier)]) if COUCHES_LIEU.has(nom) else 1.0
			_regler_lecteur(_lecteurs[fichier], fichier, nom, actuel * poids, k)
	for i in range(_differes.size() - 1, -1, -1):
		_differes[i][0] -= delta
		if _differes[i][0] <= 0.0:
			var d: Array = _differes[i]
			_differes.remove_at(i)
			_jouer_ponctuel(d[1], d[2], d[3])


func _regler_lecteur(lecteur: AudioStreamPlayer, fichier: String, nom: String, vol: float,
		k: float) -> void:
	if lecteur.stream == null:
		return
	lecteur.pitch_scale = clampf(lerpf(lecteur.pitch_scale, float(_hauteur_cible[nom]), k), 0.6, 1.6)
	if vol < VOLUME_MIN:
		if lecteur.playing:
			lecteur.stop()
		return
	lecteur.volume_db = _en_db(vol * _attenuation * _facteur(nom), fichier)
	if not lecteur.playing:
		lecteur.play()


## Fichiers d'une couche : la couche seule, ou ses trois versions de lieu.
func _fichiers_de(nom: String) -> Array:
	if COUCHES_LIEU.has(nom):
		return [nom, nom + "_station", nom + "_air_libre"]
	return [nom]


func _lieu_de(nom: String, fichier: String) -> String:
	return "tunnel" if fichier == nom else fichier.substr(nom.length() + 1)


## Volume général × volume de la catégorie du son.
func _facteur(nom: String) -> float:
	if NON_ATTENUES.has(nom):
		return _volume_general * float(_volumes["reperes"])
	for categorie in CATEGORIES:
		if (CATEGORIES[categorie] as Array).has(nom):
			return _volume_general * float(_volumes[categorie])
	return _volume_general


func _jouer_ponctuel(nom: String, volume: float, hauteur: float) -> void:
	var flux: AudioStream = _charger_flux(nom)
	if flux == null:
		return
	var lecteur: AudioStreamPlayer = _lecteur_libre(nom)
	if lecteur == null:
		return # polyphonie atteinte : un son secondaire est sauté plutôt que d'en couper un
	var facteur: float = volume * _facteur(nom)
	if NON_ATTENUES.has(nom):
		_repere_restant = maxf(_repere_restant, flux.get_length())
	else:
		facteur *= _attenuation
	lecteur.stream = flux
	lecteur.pitch_scale = hauteur
	lecteur.volume_db = _en_db(facteur, nom)
	lecteur.play()


## Lecteur libre ; sinon (polyphonie de NB_LECTEURS_PONCTUELS atteinte) : un son secondaire
## (joints, détentes d'air) est sauté (null), un son important reprend le plus ancien
## lecteur qui ne joue PAS un signal de sécurité (jamais de coupure d'une alerte).
func _lecteur_libre(nom: String = "") -> AudioStreamPlayer:
	for p in _ponctuels:
		if not p.playing:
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


func _en_db(lineaire: float, fichier: String) -> float:
	return linear_to_db(maxf(lineaire, 0.00001)) + float(_info(fichier).get("gain_db", 0.0))


## Entrée du manifeste d'un son (clé « nom.wav » ou « nom.ogg »).
func _info(nom: String) -> Dictionary:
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


## Charge un son (une seule fois) et règle la boucle d'après manifest.json.
func _charger_flux(nom: String) -> AudioStream:
	if _flux.has(nom):
		return _flux[nom]
	var chemin: String = DOSSIER + nom + (".ogg" if _manifeste.has(nom + ".ogg") else ".wav")
	var flux: AudioStream = null
	if ResourceLoader.exists(chemin):
		flux = load(chemin) as AudioStream
	else:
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
