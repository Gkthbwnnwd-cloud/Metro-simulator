class_name GestionnaireMorceaux
extends Node3D
## Charge les morceaux de 50 m autour du train (± `distance`), au plus PAR_IMAGE
## par appel (construction étalée), et libère ceux qui sont trop loin.

const TAILLE := ConstructeurMorceau.TAILLE
const PAR_IMAGE := 2
const BUDGET_US := 8000 # au-delà de 8 ms, on garde le second morceau pour l'image suivante

var distance := 300.0
## Portée supplémentaire devant le train (m, dans le sens `sens` : +1 PK croissants, -1
## décroissants, 0 inconnu) : à l'air libre on voit loin devant, presque rien derrière.
var bonus_devant := 0.0
var sens := 0.0
var formes_visibles := true # pictogrammes et mots des signaux (réglage formes_signaux)
var _plan: PlanLigne
var _materiau: Material
var _charges: Dictionary = {} # int → Node3D


func configurer(plan: PlanLigne, materiau: Material) -> void:
	vider()
	_plan = plan
	_materiau = materiau


func vider() -> void:
	for cle in _charges.keys():
		_liberer(int(cle))
	_charges.clear()


## Montre ou masque les formes des signaux sur les morceaux chargés et les suivants.
func regler_formes(visibles: bool) -> void:
	formes_visibles = visibles
	for cle in _charges.keys():
		var n: Node = _charges[cle]
		var f := n.get_node_or_null("Formes") as Node3D
		if f != null:
			f.visible = visibles


func morceaux() -> Array:
	return _charges.values()


func nombre() -> int:
	return _charges.size()


func charge(k: int) -> bool:
	return _charges.has(k)


func mettre_a_jour(pk: float, budget: int = PAR_IMAGE) -> void:
	if _plan == null:
		return
	var lo := pk - _portee(-1.0)
	var hi := pk + _portee(1.0)
	for cle in _charges.keys():
		var k := int(cle)
		if float(k + 1) * TAILLE < lo - TAILLE * 0.5 or float(k) * TAILLE > hi + TAILLE * 0.5:
			_liberer(k)
	var debut := Time.get_ticks_usec()
	var faits := 0
	for k in _voulus_entre(pk, lo, hi):
		if faits >= budget:
			break
		if faits > 0 and Time.get_ticks_usec() - debut > BUDGET_US:
			break
		_construire(k)
		faits += 1


## Construction immédiate (au démarrage) de tout ce qui est à moins de `rayon` m.
func charger_autour(pk: float, rayon: float) -> void:
	if _plan == null:
		return
	for k in _voulus(pk, rayon):
		_construire(k)


## Portée de chargement d'un côté (cote +1 : PK croissants) : `distance`, plus le bonus devant.
func _portee(cote: float) -> float:
	return distance + (bonus_devant if sens * cote > 0.0 else 0.0)


func _voulus(pk: float, rayon: float) -> Array[int]:
	return _voulus_entre(pk, pk - rayon, pk + rayon)


func _voulus_entre(pk: float, pk_lo: float, pk_hi: float) -> Array[int]:
	var liste: Array[int] = []
	var lo := maxf(pk_lo, _plan.pk_min)
	var hi := minf(pk_hi, _plan.pk_max)
	if hi <= lo:
		return liste
	for k in range(floori(lo / TAILLE), floori((hi - 0.001) / TAILLE) + 1):
		if not _charges.has(k):
			liste.append(k)
	# Les plus proches d'abord ; à égalité, celui de devant (PK plus grand ou plus petit peu importe).
	liste.sort_custom(func(x: int, y: int) -> bool: return _ecart(x, pk) < _ecart(y, pk))
	return liste


## Distance entre pk et l'intervalle du morceau k.
func _ecart(k: int, pk: float) -> float:
	var a := float(k) * TAILLE
	return maxf(0.0, maxf(a - pk, pk - (a + TAILLE)))


func _construire(k: int) -> void:
	var n := ConstructeurMorceau.construire(_plan, k, _materiau, formes_visibles)
	_charges[k] = n
	add_child(n)


func _liberer(k: int) -> void:
	if not _charges.has(k):
		return
	var n: Node = _charges[k]
	_charges.erase(k)
	if n.is_inside_tree():
		n.queue_free()
	else:
		n.free()
