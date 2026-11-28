class_name AudioDirector
extends Node
## Directeur du son de la cabine (rame MP89CC sur pneus, ligne 1).
##
## Contrat : docs/contrats/audio.md. Tous les lecteurs sont des AudioStreamPlayer
## NON positionnels : on ne règle que volume_db et pitch_scale (pas d'effet de bus,
## impossible sur Safari). Les couches en boucle tournent en permanence quand elles
## sont audibles ; mettre_a_jour() fixe leurs volumes et hauteurs visés et _process()
## les rejoint en douceur (pas de saut brusque, pas de clic).

const DOSSIER: String = "res://audio/sons/"
const CHEMIN_MANIFESTE: String = "res://audio/sons/manifest.json"
const MS_VERS_KMH: float = 3.6
const VOLUME_MIN: float = 0.0005          # en dessous, la couche est arrêtée
const ATTENUATION_VOIX_DB: float = -12.0  # baisse des bruits pendant une voix
const LISSAGE_RAPIDE: float = 8.0         # vitesse de convergence (1/s) des couches du train
const LISSAGE_AMBIANCE: float = 1.2       # fondu lent entre tunnel et station
const LISSAGE_VOIX: float = 5.0
const NB_LECTEURS_PONCTUELS: int = 8
const ESPACEMENT_JOINTS_M: float = 15.0   # distance entre deux joints de barre de guidage
const EMPATTEMENT_BOGIE_M: float = 2.0    # le 2e essieu du bogie repasse sur le même joint
const COMPRESSEUR_REPOS_S: float = 45.0   # temps entre deux cycles du compresseur
const COMPRESSEUR_MARCHE_S: float = 9.0
const RAYON_CRISSEMENT_M: float = 400.0   # crissement en dessous de ce rayon
const RAYON_CRISSEMENT_MAX_M: float = 80.0  # crissement maximal à ce rayon

## Couches en boucle gérées par le directeur (noms de fichiers sans extension).
const COUCHES: Array = [
	"roulement_pneus", "roulement_pneus_grave", "moteur_traction", "moteur_traction_haut",
	"freinage", "crissement_courbe", "compresseur", "ambiance_quai", "ambiance_tunnel",
]
## Couches qui suivent le fondu lent des ambiances.
const COUCHES_LENTES: Array = ["ambiance_quai", "ambiance_tunnel", "compresseur"]
## Signaux de sécurité et d'interface : jamais atténués pendant une voix.
const NON_ATTENUES: Array = [
	"alerte", "urgence", "bip_repere", "cran", "cran_neutre", "bouton", "radio_bip",
	"carillon_annonce", "sonnerie_fermeture", "klaxon", "test_son",
]

var _manifeste: Dictionary = {}
var _flux: Dictionary = {}          # nom -> AudioStream (ou null si absent)
var _boucles: Dictionary = {}       # nom -> AudioStreamPlayer
var _vol_cible: Dictionary = {}     # nom -> volume linéaire visé
var _vol_actuel: Dictionary = {}    # nom -> volume linéaire courant
var _hauteur_cible: Dictionary = {} # nom -> pitch_scale visé
var _ponctuels: Array[AudioStreamPlayer] = []
var _prochain_ponctuel: int = 0
var _volume_general: float = 1.0
var _voix_active: bool = false
var _attenuation: float = 1.0       # facteur linéaire courant dû à la voix
var _distance_joint: float = 0.0
var _joints_en_attente: Array[float] = []   # délais (s) avant les 2e chocs de bogie
var _compresseur_attente: float = 20.0
var _compresseur_restant: float = 0.0
var _fin_arret_armee: bool = false
var _urgence_prec: bool = false
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_hasard.seed = 1989
	_charger_manifeste()
	for element in COUCHES:
		var nom: String = element
		var lecteur: AudioStreamPlayer = AudioStreamPlayer.new()
		lecteur.name = "Boucle_" + nom
		lecteur.stream = _charger_flux(nom)
		add_child(lecteur)
		_boucles[nom] = lecteur
		_vol_cible[nom] = 0.0
		_vol_actuel[nom] = 0.0
		_hauteur_cible[nom] = 1.0
	for i in NB_LECTEURS_PONCTUELS:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Ponctuel_%d" % i
		add_child(p)
		_ponctuels.append(p)


## Met à jour le mélange d'après l'état de la simulation (appelé à chaque image).
func mettre_a_jour(etat: Dictionary, delta: float) -> void:
	var v: float = maxf(0.0, float(etat.get("vitesse_ms", 0.0)))
	var kmh: float = v * MS_VERS_KMH
	var traction: float = clampf(float(etat.get("effort_traction", 0.0)), 0.0, 1.0)
	var frein: float = clampf(float(etat.get("effort_frein", 0.0)), 0.0, 1.0)
	var urgence: bool = bool(etat.get("urgence", false))
	var zone: String = str(etat.get("zone", "station"))
	var rayon: float = float(etat.get("rayon_courbe_m", 0.0))
	var arret: bool = bool(etat.get("arret", false)) or v < 0.05
	var ref_roulement: float = _vitesse_ref("roulement_pneus.wav")
	var ref_moteur: float = _vitesse_ref("moteur_traction.wav")
	var f_vitesse: float = clampf(kmh / 70.0, 0.0, 1.0)

	# Roulement : la couche principale monte avec la vitesse, la grave domine en dessous de 30 km/h.
	var r: float = kmh / ref_roulement
	var roule: float = 0.0 if arret else 1.0
	_viser("roulement_pneus", roule * smoothstep(2.0, 25.0, kmh) * (0.35 + 0.65 * f_vitesse),
			clampf(0.6 + 0.4 * r, 0.6, 1.5))
	_viser("roulement_pneus_grave", roule * smoothstep(0.3, 8.0, kmh)
			* (1.0 - 0.45 * smoothstep(30.0, 70.0, kmh)), clampf(0.75 + 0.25 * r, 0.75, 1.3))

	# Traction électrique : effort moteur, ou freinage électrique (récupération) au-dessus de 10 km/h.
	var electrique: float = maxf(traction, 0.8 * frein * smoothstep(6.0, 14.0, kmh))
	if urgence:
		electrique = 0.0
	var m: float = kmh / ref_moteur
	_viser("moteur_traction", electrique * smoothstep(0.5, 6.0, kmh) * (0.5 + 0.5 * electrique),
			clampf(m, 0.08, 2.4))
	# Porteuse des onduleurs : présente dès le démarrage, monte par paliers puis s'efface vers 40 km/h.
	var palier: float = floorf(kmh / 7.0)
	var hauteur_haut: float = 0.9 + 0.1 * palier + 0.03 * (kmh / 7.0 - palier)
	_viser("moteur_traction_haut", electrique * (1.0 - smoothstep(24.0, 42.0, kmh)),
			clampf(hauteur_haut, 0.9, 1.6))

	# Freins à friction : surtout aux basses vitesses (le freinage électrique s'efface).
	var friction: float = 1.0 if urgence else frein * (1.0 - 0.7 * smoothstep(8.0, 20.0, kmh))
	_viser("freinage", friction * smoothstep(0.3, 4.0, kmh), 0.8 + 0.4 * clampf(kmh / 40.0, 0.0, 1.0))

	# Crissement en courbe serrée.
	var courbe: float = 0.0
	if rayon > 0.0 and rayon < RAYON_CRISSEMENT_M:
		courbe = clampf((RAYON_CRISSEMENT_M - rayon) / (RAYON_CRISSEMENT_M - RAYON_CRISSEMENT_MAX_M), 0.0, 1.0)
	_viser("crissement_courbe", courbe * smoothstep(8.0, 30.0, kmh),
			0.92 + 0.16 * clampf(kmh / 50.0, 0.0, 1.0))

	# Ambiances : fondu lent selon la zone ; le tunnel gronde plus fort avec la vitesse.
	var en_tunnel: bool = zone == "tunnel"
	_viser("ambiance_quai", 0.0 if en_tunnel else 1.0, 1.0)
	_viser("ambiance_tunnel", (0.35 + 0.65 * f_vitesse) if en_tunnel else 0.12 * f_vitesse,
			0.85 + 0.3 * f_vitesse)

	_gerer_compresseur(delta)
	_gerer_joints(v, kmh, delta)

	# Grincement de fin d'arrêt : une fois par arrêt, quand le train s'immobilise en freinant.
	if v > 2.0:
		_fin_arret_armee = true
	if _fin_arret_armee and v < 0.4 and (frein > 0.05 or urgence):
		_fin_arret_armee = false
		jouer("frein_fin_arret")
	if urgence and not _urgence_prec:
		jouer("urgence")
	_urgence_prec = urgence


## Joue un son ponctuel par son nom de fichier sans extension (ex. "sonnerie_fermeture").
func jouer(evenement: String) -> void:
	_jouer_ponctuel(evenement, 1.0, 1.0)


## Atténue les bruits du train et des ambiances pendant qu'une voix parle.
func baisser_pour_voix(actif: bool) -> void:
	_voix_active = actif


## Volume général du jeu (0 = muet, 1 = normal).
func regler_volume_general(lineaire: float) -> void:
	_volume_general = clampf(lineaire, 0.0, 2.0)


func _process(delta: float) -> void:
	var but_voix: float = db_to_linear(ATTENUATION_VOIX_DB) if _voix_active else 1.0
	_attenuation = lerpf(_attenuation, but_voix, 1.0 - exp(-LISSAGE_VOIX * delta))
	for element in COUCHES:
		var nom: String = element
		var lecteur: AudioStreamPlayer = _boucles[nom]
		if lecteur.stream == null:
			continue
		var vitesse_lissage: float = LISSAGE_AMBIANCE if COUCHES_LENTES.has(nom) else LISSAGE_RAPIDE
		var k: float = 1.0 - exp(-vitesse_lissage * delta)
		var cible: float = float(_vol_cible[nom])
		var actuel: float = lerpf(float(_vol_actuel[nom]), cible, k)
		_vol_actuel[nom] = actuel
		lecteur.pitch_scale = lerpf(lecteur.pitch_scale, float(_hauteur_cible[nom]), k)
		if actuel < VOLUME_MIN and cible < VOLUME_MIN:
			if lecteur.playing:
				lecteur.stop()
			continue
		lecteur.volume_db = _en_db(actuel * _attenuation * _volume_general, nom)
		if not lecteur.playing:
			lecteur.play()
	# Seconds chocs de bogie programmés.
	for i in range(_joints_en_attente.size() - 1, -1, -1):
		_joints_en_attente[i] -= delta
		if _joints_en_attente[i] <= 0.0:
			_joints_en_attente.remove_at(i)
			_jouer_ponctuel("joint_rail", 0.8, _hasard.randf_range(0.92, 1.08))


# ------------------------------------------------------------------ interne

func _viser(nom: String, volume: float, hauteur: float) -> void:
	_vol_cible[nom] = clampf(volume, 0.0, 1.0)
	_hauteur_cible[nom] = hauteur


func _gerer_compresseur(delta: float) -> void:
	if _compresseur_restant > 0.0:
		_compresseur_restant -= delta
	else:
		_compresseur_attente -= delta
		if _compresseur_attente <= 0.0:
			_compresseur_attente = COMPRESSEUR_REPOS_S * _hasard.randf_range(0.8, 1.2)
			_compresseur_restant = COMPRESSEUR_MARCHE_S * _hasard.randf_range(0.8, 1.2)
	_viser("compresseur", 1.0 if _compresseur_restant > 0.0 else 0.0, 1.0)


func _gerer_joints(v: float, kmh: float, delta: float) -> void:
	if kmh < 3.0:
		return
	_distance_joint += v * delta
	if _distance_joint < ESPACEMENT_JOINTS_M:
		return
	_distance_joint -= ESPACEMENT_JOINTS_M
	var force: float = clampf(0.3 + kmh / 60.0, 0.3, 1.0)
	_jouer_ponctuel("joint_rail", force, _hasard.randf_range(0.9, 1.1))
	var delai: float = EMPATTEMENT_BOGIE_M / v
	if delai < 0.6:
		_joints_en_attente.append(delai)


func _jouer_ponctuel(nom: String, volume: float, hauteur: float) -> void:
	var flux: AudioStream = _charger_flux(nom)
	if flux == null:
		return
	var lecteur: AudioStreamPlayer = _lecteur_libre()
	var facteur: float = volume * _volume_general
	if not NON_ATTENUES.has(nom):
		facteur *= _attenuation
	lecteur.stream = flux
	lecteur.pitch_scale = hauteur
	lecteur.volume_db = _en_db(facteur, nom)
	lecteur.play()


func _lecteur_libre() -> AudioStreamPlayer:
	for p in _ponctuels:
		if not p.playing:
			return p
	# Tous occupés : on reprend le plus ancien (tourniquet).
	var ancien: AudioStreamPlayer = _ponctuels[_prochain_ponctuel]
	_prochain_ponctuel = (_prochain_ponctuel + 1) % _ponctuels.size()
	return ancien


func _en_db(lineaire: float, nom: String) -> float:
	var info: Dictionary = _manifeste.get(nom + ".wav", {})
	return linear_to_db(maxf(lineaire, 0.00001)) + float(info.get("gain_db", 0.0))


func _vitesse_ref(fichier: String) -> float:
	var info: Dictionary = _manifeste.get(fichier, {})
	return maxf(1.0, float(info.get("vitesse_ref_kmh", 40.0)))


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
	var chemin: String = DOSSIER + nom + ".wav"
	var flux: AudioStream = null
	if ResourceLoader.exists(chemin):
		flux = load(chemin) as AudioStream
	else:
		push_warning("AudioDirector : son introuvable " + chemin)
	var info: Dictionary = _manifeste.get(nom + ".wav", {})
	var en_boucle: bool = bool(info.get("boucle", COUCHES.has(nom)))
	if flux is AudioStreamWAV and en_boucle:
		var wav: AudioStreamWAV = flux as AudioStreamWAV
		var echantillons: int = int(info.get("echantillons", 0))
		if echantillons <= 0:
			echantillons = int(round(wav.get_length() * wav.mix_rate))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = echantillons
	_flux[nom] = flux
	return flux
