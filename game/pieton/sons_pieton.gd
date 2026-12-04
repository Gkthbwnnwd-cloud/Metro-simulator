class_name SonsPieton
extends Node
## Bruits de pas selon le sol, fabriqués par code (aucun fichier, aucun grésillement :
## enveloppe douce, bruit filtré, fondu de sortie) : quai (dalles, claqué net), escalier
## (plus sourd, un peu plus fort), voie (pistes et ballast, crissement), rame (plancher
## caoutchouc, mat). Légère variation de hauteur à chaque pas.

const FREQ := 22050
const SOLS := {
	# durée (s), filtre passe-bas (0..1, 1 = brillant), volume (dB), « crissement »
	"quai": [0.07, 0.55, -9.0, 0.0],
	"escalier": [0.09, 0.35, -7.0, 0.0],
	"voie": [0.16, 0.7, -8.0, 0.6],
	"rame": [0.06, 0.18, -12.0, 0.0],
	"quai_exterieur": [0.08, 0.75, -10.0, 0.15], # dalles à l'air libre : plus clair, un peu de sable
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


func jouer_pas(sol: String) -> void:
	if _lecteurs.is_empty():
		return
	var cle := sol if SOLS.has(sol) else "quai"
	var l := _lecteurs[_suivant]
	_suivant = (_suivant + 1) % _lecteurs.size()
	l.stream = flux(cle)
	l.volume_db = float(SOLS[cle][2]) + _rng.randf_range(-1.5, 1.0)
	l.pitch_scale = _rng.randf_range(0.9, 1.1)
	l.play()


## Son d'un pas (mis en cache) : bruit filtré, attaque de 3 ms, décroissance exponentielle.
static func flux(sol: String) -> AudioStreamWAV:
	if _flux.has(sol):
		return _flux[sol]
	var p: Array = SOLS.get(sol, SOLS["quai"])
	var duree: float = p[0]
	var k: float = p[1]
	var crisse: float = p[3]
	var n := int(duree * FREQ)
	var donnees := PackedByteArray()
	donnees.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sol)
	var bas := 0.0
	var bas2 := 0.0
	for i in n:
		var t := float(i) / FREQ
		var env := minf(1.0, t / 0.003) * exp(-t / (duree * 0.28))
		env *= clampf((duree - t) / 0.01, 0.0, 1.0) # fondu final : pas de clic
		var b := rng.randf_range(-1.0, 1.0)
		bas += (b - bas) * k
		bas2 += (bas - bas2) * k
		var v := bas2 * env
		if crisse > 0.0:
			v += b * crisse * 0.25 * exp(-t / (duree * 0.6)) * clampf((duree - t) / 0.01, 0.0, 1.0)
		donnees.encode_s16(i * 2, int(clampf(v * 0.8, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = donnees
	_flux[sol] = w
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
