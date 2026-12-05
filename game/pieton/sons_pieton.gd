class_name SonsPieton
extends Node
## Bruits de pas fabriqués par code (aucun fichier) : un pas = talon (choc sourd, grave)
## puis semelle (bruit filtré selon le sol). Sols : carrelage / dalles des quais souterrains
## (claqué net), béton des quais aériens et des escaliers (plus mat), ballast et pistes de la
## voie (crissement de petits grains), tôle (marchepied de cabine, résonance métallique),
## caoutchouc (plancher de la rame, très mat). Quatre variantes par sol jouées en alternance
## (pied gauche / droit, jamais deux fois la même à la suite), volume fixe par sol (pas de
## saut), un peu plus fort en courant ; aucun pas à l'arrêt (le contrôleur ne les pose
## qu'en avançant, cadence liée à la vitesse).

const FREQ := 22050
const VARIANTES := 4
## Lieu du contrôleur (ControleurPieton.lieu, + quai_exterieur) → sol sonore.
const SOL_DU_LIEU := {"quai": "carrelage", "quai_exterieur": "beton", "escalier": "beton",
	"voie": "ballast", "rame": "caoutchouc", "marchepied": "tole"}
const SOLS := {
	# durée (s), filtre passe-bas de la semelle (0..1), volume (dB), grains (ballast), talon (0..1), résonance (Hz, 0 = aucune)
	"carrelage": [0.11, 0.5, -10.0, 0, 0.7, 0.0],
	"beton": [0.12, 0.3, -10.0, 0, 0.9, 0.0],
	"ballast": [0.2, 0.75, -11.0, 14, 0.5, 0.0],
	"tole": [0.28, 0.45, -12.0, 0, 0.8, 410.0],
	"caoutchouc": [0.09, 0.15, -13.0, 0, 1.0, 0.0],
}
## Bruits ponctuels : [durée (s), filtre, volume (dB), ton (Hz, 0 = aucun), nombre de chocs]
const BRUITS := {
	"porte_cabine": [0.45, 0.25, -4.0, 0.0, 1], # porte métallique qui claque, grave
	"verrou": [0.18, 0.9, -8.0, 0.0, 2], # deux clics secs (carré de cabine)
	"cafe": [3.2, 0.12, -10.0, 95.0, 0], # moteur du distributeur, ronronnement
	"chasse_eau": [2.4, 0.5, -12.0, 0.0, 0], # chasse d'eau
	"sonnerie_depart": [1.6, 0.05, -12.0, 880.0, 0], # sonnerie de départ du terminus (timbre)
}

static var _flux: Dictionary = {}

var _lecteurs: Array[AudioStreamPlayer] = []
var _suivant := 0
var _rng := RandomNumberGenerator.new()
var _bruit: AudioStreamPlayer
var _souffle: AudioStreamPlayer
var souffle_volume := 0.0 # 0..1 : courant d'air d'une rame qui arrive (lu par les tests)
var derniers_bruits: Array[String] = [] # journal (tests)
var derniers_pas: Array[String] = [] # sols des derniers pas (tests)
var _variante := 0
var _pied := 0


func _ready() -> void:
	for i in 3:
		var l := AudioStreamPlayer.new()
		add_child(l)
		_lecteurs.append(l)
	_bruit = AudioStreamPlayer.new()
	add_child(_bruit)
	_souffle = AudioStreamPlayer.new()
	_souffle.stream = flux_souffle()
	_souffle.volume_db = -80.0
	add_child(_souffle)


## Bruit ponctuel (BRUITS) : porte de cabine, verrou, café, chasse d'eau.
func jouer_bruit(nom: String) -> void:
	derniers_bruits.append(nom)
	if _bruit == null or not BRUITS.has(nom):
		return
	_bruit.stream = flux_bruit(nom)
	_bruit.volume_db = float(BRUITS[nom][2])
	_bruit.play()


## Courant d'air d'une rame qui arrive : 0 (rien) à 1 (rame qui entre à côté).
func regler_souffle(v: float) -> void:
	souffle_volume = clampf(v, 0.0, 1.0)
	if _souffle == null:
		return
	if souffle_volume < 0.02:
		if _souffle.playing:
			_souffle.stop()
		return
	_souffle.volume_db = linear_to_db(souffle_volume) - 6.0
	if not _souffle.playing:
		_souffle.play()


## Joue un pas sur le lieu `sol` (lieu du contrôleur ou nom de sol), à la vitesse v (m/s).
func jouer_pas(sol: String, v: float = ControleurPieton.VITESSE) -> void:
	var cle := sol_sonore(sol)
	derniers_pas.append(cle)
	if derniers_pas.size() > 16:
		derniers_pas.remove_at(0)
	# Variante suivante (jamais la même deux fois de suite), pied gauche / droit.
	_variante = (_variante + 1 + _rng.randi() % (VARIANTES - 1)) % VARIANTES
	_pied = 1 - _pied
	if _lecteurs.is_empty():
		return
	var l := _lecteurs[_suivant]
	_suivant = (_suivant + 1) % _lecteurs.size()
	l.stream = flux(cle, _variante)
	var course := clampf((v - ControleurPieton.VITESSE) / (ControleurPieton.VITESSE_COURSE - ControleurPieton.VITESSE), 0.0, 1.0)
	l.volume_db = volume_pas(cle, v)
	l.pitch_scale = (0.98 if _pied == 0 else 1.02) * (1.0 + 0.04 * course)
	l.play()


## Volume (dB) d'un pas : fixe pour un sol, +2,5 dB en pleine course, -3 dB à pas lents.
static func volume_pas(cle: String, v: float) -> float:
	var base := float((SOLS.get(cle, SOLS["carrelage"]) as Array)[2])
	var course := clampf((v - ControleurPieton.VITESSE) / (ControleurPieton.VITESSE_COURSE - ControleurPieton.VITESSE), 0.0, 1.0)
	var lent := clampf(1.0 - v / ControleurPieton.VITESSE, 0.0, 1.0)
	return base + 2.5 * course - 3.0 * lent


static func sol_sonore(sol: String) -> String:
	if SOLS.has(sol):
		return sol
	return str(SOL_DU_LIEU.get(sol, "carrelage"))


## Son d'un pas (mis en cache) : talon (choc grave amorti) puis semelle (bruit filtré),
## grains (ballast) ou résonance (tôle) ; attaque douce, fondu final : aucun clic.
static func flux(sol: String, variante: int = 0) -> AudioStreamWAV:
	var cle_cache := "pas_%s_%d" % [sol, variante]
	if _flux.has(cle_cache):
		return _flux[cle_cache]
	var p: Array = SOLS.get(sol, SOLS["carrelage"])
	var duree: float = float(p[0]) * (0.92 + 0.05 * variante)
	var k: float = p[1]
	var grains: int = p[3]
	var talon: float = p[4]
	var reso: float = p[5]
	var n := int(duree * FREQ)
	var brut := PackedFloat32Array()
	brut.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sol) + 7919 * variante
	var bas := 0.0
	var bas2 := 0.0
	var f_talon := 70.0 + 12.0 * variante
	var t_semelle := 0.018 + 0.004 * variante # la semelle suit le talon
	var instants: Array[float] = []
	for g in grains:
		instants.append(rng.randf_range(0.01, duree * 0.8))
	var crete := 0.0
	for i in n:
		var t := float(i) / FREQ
		var b := rng.randf_range(-1.0, 1.0)
		bas += (b - bas) * k
		bas2 += (bas - bas2) * k
		var v := talon * sin(TAU * f_talon * t) * exp(-t / 0.025) * minf(1.0, t / 0.002)
		if t >= t_semelle:
			var ts := t - t_semelle
			v += bas2 * 1.6 * exp(-ts / (duree * 0.25)) * minf(1.0, ts / 0.003)
		for t0 in instants:
			if t >= t0 and t - t0 < 0.012:
				v += b * 0.5 * exp(-(t - t0) / 0.003)
		if reso > 0.0:
			v += (sin(TAU * reso * t) * 0.5 + sin(TAU * reso * 2.71 * t) * 0.3) * exp(-t / (duree * 0.35)) * minf(1.0, t / 0.002)
		v *= clampf((duree - t) / 0.012, 0.0, 1.0)
		brut[i] = v
		crete = maxf(crete, absf(v))
	# Normalisé : toutes les variantes d'un sol ont la même force.
	var donnees := PackedByteArray()
	donnees.resize(n * 2)
	var gain := 0.8 / maxf(crete, 1e-4)
	for i in n:
		donnees.encode_s16(i * 2, int(clampf(brut[i] * gain, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = donnees
	_flux[cle_cache] = w
	return w


## Bruit ponctuel (mis en cache) : chocs filtrés, ou bruit continu avec un ton (moteur).
static func flux_bruit(nom: String) -> AudioStreamWAV:
	var cle := "bruit_" + nom
	if _flux.has(cle):
		return _flux[cle]
	var p: Array = BRUITS.get(nom, BRUITS["verrou"])
	var duree: float = p[0]
	var k: float = p[1]
	var ton: float = p[3]
	var chocs: int = p[4]
	var n := int(duree * FREQ)
	var donnees := PackedByteArray()
	donnees.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nom)
	var bas := 0.0
	for i in n:
		var t := float(i) / FREQ
		bas += (rng.randf_range(-1.0, 1.0) - bas) * k
		var v := 0.0
		var fin := clampf((duree - t) / 0.02, 0.0, 1.0) # fondu final : pas de clic
		if chocs > 0:
			for c in chocs:
				var t0 := float(c) * duree / float(chocs + 1)
				if t >= t0:
					var tc := t - t0
					v += bas * exp(-tc / (duree * 0.12)) * minf(1.0, tc / 0.002)
					if nom == "porte_cabine":
						v += sin(TAU * 70.0 * tc) * 0.6 * exp(-tc / 0.12)
		else:
			var env := minf(1.0, t / 0.15)
			v = bas * 0.6 * env
			if ton > 0.0:
				v += (sin(TAU * ton * t) * 0.35 + sin(TAU * ton * 2.0 * t) * 0.15) * env
		donnees.encode_s16(i * 2, int(clampf(v * 0.7 * fin, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.data = donnees
	_flux[cle] = w
	return w


## Souffle d'air (bruit grave filtré) en boucle de 2 s, raccord par fondu croisé (sans clic).
static func flux_souffle() -> AudioStreamWAV:
	if _flux.has("souffle"):
		return _flux["souffle"]
	var n := 2 * FREQ
	var fondu := int(FREQ * 0.1)
	var brut := PackedFloat32Array()
	brut.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bas := 0.0
	var bas2 := 0.0
	for i in n:
		bas += (rng.randf_range(-1.0, 1.0) - bas) * 0.06
		bas2 += (bas - bas2) * 0.2
		brut[i] = bas2 * 3.0
	var donnees := PackedByteArray()
	donnees.resize((n - fondu) * 2)
	for i in n - fondu:
		var v := brut[i]
		if i < fondu:
			var a := float(i) / fondu
			v = brut[i] * a + brut[n - fondu + i] * (1.0 - a)
		donnees.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.data = donnees
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n - fondu
	_flux["souffle"] = w
	return w
