class_name Exterieur
extends Node3D
## Extérieur de la ligne (ligne 6 : M6_environnement.json) : tuiles de 200 m construites
## par étapes autour de la caméra (au plus BUDGET_US par image), libérées au loin ; décor
## lointain (Seine, ponts voisins, rives) et horizon de la ville ; circulation. Caché quand
## la caméra est au fond d'un tunnel (Monde règle `actif`) : aucun coût de rendu alors.

const RAYON := 600.0
const RAYON_LIBERE := 850.0
const BUDGET_US := 4000

var donnees: DonneesExterieur
var _materiau: Material
var _tuiles := {} # Vector2i → TuileExterieur
var _chantier: TuileExterieur = null
var _horizon: MeshInstance3D
var _circulation: CirculationExterieur
var _temps := 0.0


## Prépare l'extérieur de la ligne ; renvoie faux si la ligne n'a pas de données.
func configurer(ligne: LineData, materiau: Material) -> bool:
	name = "Exterieur"
	_materiau = materiau
	donnees = DonneesExterieur.pour(ligne)
	if donnees == null:
		visible = false
		return false
	add_child(LointainExterieur.construire(donnees, materiau))
	_horizon = LointainExterieur.horizon()
	add_child(_horizon)
	_circulation = CirculationExterieur.new(donnees, materiau)
	add_child(_circulation)
	return true


## `actif` : l'air libre est visible depuis la caméra (sinon tout est caché) ;
## `charger` : l'air libre approche, les tuiles se construisent déjà (cachées).
func mettre_a_jour(camera: Vector3, actif: bool, delta: float, charger: bool = false) -> void:
	visible = actif and donnees != null
	if donnees == null or not (actif or charger):
		return
	if actif:
		_temps += delta
		LointainExterieur.materiau_eau().set_shader_parameter("temps_eau", fmod(_temps, 3600.0))
		_horizon.position = Vector3(camera.x, 0.0, camera.z)
		_circulation.mettre_a_jour(camera, delta)
	for k in _tuiles.keys():
		if _distance(k, camera) > RAYON_LIBERE:
			_liberer(k)
	if _chantier == null:
		var k := _plus_proche_manquante(camera)
		if k != Vector2i(2147483647, 0):
			_commencer(k)
	if _chantier != null and _chantier.etape(BUDGET_US):
		_chantier = null


## Construction immédiate de toutes les tuiles à moins de `rayon` m (départ, tests).
func charger_autour(camera: Vector3, rayon: float = RAYON) -> void:
	if donnees == null:
		return
	if _chantier != null:
		while not _chantier.etape(1000000):
			pass
		_chantier = null
	for k in _voulues(camera, rayon):
		_commencer(k)
		while not _chantier.etape(1000000):
			pass
		_chantier = null


func nombre_tuiles() -> int:
	return _tuiles.size()


func nombre_batiments() -> int:
	var n := 0
	for k in _tuiles:
		n += (_tuiles[k] as TuileExterieur).batiments_construits
	return n


func sommets_max_tuile() -> int:
	var n := 0
	for k in _tuiles:
		n = maxi(n, (_tuiles[k] as TuileExterieur).sommets)
	return n


func _commencer(k: Vector2i) -> void:
	var t := TuileExterieur.new(donnees, k, _materiau)
	_tuiles[k] = t
	add_child(t.noeud)
	_chantier = t


func _liberer(k: Vector2i) -> void:
	var t: TuileExterieur = _tuiles[k]
	if t == _chantier:
		_chantier = null
	_tuiles.erase(k)
	if t.noeud.is_inside_tree():
		t.noeud.queue_free()
	else:
		t.noeud.free()


static func _distance(k: Vector2i, p: Vector3) -> float:
	var taille := DonneesExterieur.TAILLE_TUILE
	var cx := (float(k.x) + 0.5) * taille
	var cz := (float(k.y) + 0.5) * taille
	var dx := maxf(absf(p.x - cx) - taille * 0.5, 0.0)
	var dz := maxf(absf(p.z - cz) - taille * 0.5, 0.0)
	return sqrt(dx * dx + dz * dz)


func _voulues(p: Vector3, rayon: float) -> Array[Vector2i]:
	var liste: Array[Vector2i] = []
	var c := DonneesExterieur.cle(p.x, p.z)
	var n := ceili(rayon / DonneesExterieur.TAILLE_TUILE) + 1
	for dj in range(-n, n + 1):
		for di in range(-n, n + 1):
			var k := c + Vector2i(di, dj)
			if not _tuiles.has(k) and donnees.tuiles.has(k) and _distance(k, p) <= rayon:
				liste.append(k)
	liste.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(a, p) < _distance(b, p))
	return liste


func _plus_proche_manquante(p: Vector3) -> Vector2i:
	var l := _voulues(p, RAYON)
	return l[0] if not l.is_empty() else Vector2i(2147483647, 0)
