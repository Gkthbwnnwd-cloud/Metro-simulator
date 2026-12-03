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
}

static var _flux: Dictionary = {}

var _lecteurs: Array[AudioStreamPlayer] = []
var _suivant := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for i in 3:
		var l := AudioStreamPlayer.new()
		add_child(l)
		_lecteurs.append(l)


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
