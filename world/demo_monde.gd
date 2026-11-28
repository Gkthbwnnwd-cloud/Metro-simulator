extends Node3D
## Démonstration du monde 3D sur la ligne de test : la cabine avance à 40 km/h.
## Arguments utilisateur (après « -- ») : r=<m> pour partir d'un point, arret pour
## rester immobile (captures), eco pour le mode économie de batterie.
## Touche Espace : pause / reprise.

const Fab := preload("res://tests/fixtures/fabrique.gd")
const VITESSE := 40.0 / 3.6

var monde: Monde
var trajet: Trajet
var r := -150.0
var en_pause := false


func _ready() -> void:
	var reglages := {"luminosite_tunnel": 1.0, "puissance_phares": 1.0,
			"economie_batterie": false, "secousses_camera": true}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("r="):
			r = arg.substr(2).to_float()
		elif arg == "arret":
			en_pause = true
		elif arg == "eco":
			reglages["economie_batterie"] = true
	trajet = Fab.trajet()
	monde = Monde.new()
	add_child(monde)
	monde.regler(reglages)
	monde.construire(trajet)


func _unhandled_input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche != null and touche.pressed and not touche.echo and touche.keycode == KEY_SPACE:
		en_pause = not en_pause


func _process(delta: float) -> void:
	var v := 0.0 if en_pause else VITESSE
	r += v * delta
	if r > trajet.r_fin() + 200.0:
		r = -150.0
	monde.mettre_a_jour(r, delta, {"vitesse_ms": v, "phares_forts": false})
