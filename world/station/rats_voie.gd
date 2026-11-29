class_name RatsVoie
extends Node3D
## Quelques rats discrets qui trottent sur la voie, le long du nez de quai (entre la
## piste et la barre de guidage, sur les traverses) : petits maillages (≈ 40 sommets),
## animation simple dans _process (aller, pause, retour, petit sautillement).
## Peu nombreux : le style donne le nombre par station (« rats »), répartis sur les quais.

const VITESSE := 1.1 # m/s
const X_SUR_VOIE := 1.2 # m de l'axe de la voie, côté quai (entre piste et barre de guidage)
const C_PELAGE := Color(0.2, 0.17, 0.15, 0.0)
const C_QUEUE := Color(0.42, 0.33, 0.3, 0.0)

static var _maillage: ArrayMesh = null

## Un rat : [noeud, départ, direction, longueur, position, sens, attente, phase].
var _rats: Array = []
var _rng := RandomNumberGenerator.new()


static func maillage() -> ArrayMesh:
	if _maillage == null:
		var m := MaillageMonde.new()
		var amb := 0.8
		var id := Basis.IDENTITY
		m.boite_vue(Transform3D(id, Vector3(0, 0.03, 0)), Vector3(0.032, 0.028, 0.075), C_PELAGE, amb, 0.0)
		m.boite_vue(Transform3D(id, Vector3(0, 0.028, 0.095)), Vector3(0.022, 0.02, 0.032), C_PELAGE, amb, 0.0)
		for s in [-1.0, 1.0]:
			m.panneau(Transform3D(id, Vector3(float(s) * 0.016, 0.052, 0.085)), Vector2(0.008, 0.008), C_QUEUE, amb, 0.0)
		m.quad(Vector3(-0.004, 0.012, -0.07), Vector3(0.004, 0.012, -0.07), Vector3(0.003, 0.006, -0.21),
				Vector3(-0.003, 0.006, -0.21), Vector3.UP, C_QUEUE, amb, 0.0)
		_maillage = m.vers_mesh()
	return _maillage


## Ajoute les rats de la station tombant dans le morceau (nœud « Rats » s'il y en a).
static func ajouter(b: Balayage, z: Dictionary, st: Dictionary) -> RatsVoie:
	var n: int = int(st.get("rats", 0))
	if n <= 0:
		return null
	var st_id := str((z["station"] as Dictionary).get("id", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(st_id + "#rats")
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var central: bool = bool(z["central"])
	var entraxe := b.plan.ligne.entraxe
	var noeud: RatsVoie = null
	for i in n:
		var pk := pk0 + rng.randf_range(-demi + 6.0, demi - 6.0)
		var sg := 1.0 if i % 2 == 0 else -1.0 # voie 1 puis voie 2
		var longueur := rng.randf_range(2.5, 6.0)
		var graine := rng.randi()
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		var vers_quai := -sg if central else sg
		var x := sg * (entraxe * 0.5 + b.plan.ecart(pk)) + vers_quai * X_SUR_VOIE
		var depart := tf.origin + tf.basis.x * x + Vector3.UP * (SectionVoie.Y_TRAVERSE + 0.002)
		if noeud == null:
			noeud = RatsVoie.new()
			noeud.name = "Rats"
			b.ctx.racine.add_child(noeud)
		noeud._ajouter_rat(depart, -tf.basis.z, longueur, graine, b.ctx.materiau)
	return noeud


func _ajouter_rat(depart: Vector3, dir: Vector3, longueur: float, graine: int, materiau: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = maillage()
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_rng.seed = graine
	var debut := _rng.randf() * longueur
	_rats.append([mi, depart, dir.normalized(), longueur, debut, 1.0, _rng.randf_range(0.0, 2.0), _rng.randf() * TAU])
	_placer(_rats[_rats.size() - 1])


func nombre() -> int:
	return _rats.size()


func _process(delta: float) -> void:
	for r in _rats:
		var rat: Array = r
		var attente: float = rat[6]
		if attente > 0.0:
			rat[6] = attente - delta
			continue
		var pos: float = float(rat[4]) + float(rat[5]) * VITESSE * delta
		var longueur: float = rat[3]
		if pos < 0.0 or pos > longueur:
			pos = clampf(pos, 0.0, longueur)
			rat[5] = -float(rat[5])
			rat[6] = _rng.randf_range(0.6, 3.5) # pause (renifle) avant de repartir
		rat[4] = pos
		rat[7] = float(rat[7]) + delta * 24.0
		_placer(rat)


func _placer(rat: Array) -> void:
	var mi: MeshInstance3D = rat[0]
	var dir: Vector3 = rat[2]
	var avant := dir * float(rat[5])
	var bond := absf(sin(float(rat[7]))) * 0.006 if float(rat[6]) <= 0.0 else 0.0
	var p: Vector3 = rat[1] + dir * float(rat[4]) + Vector3.UP * bond
	mi.transform = Transform3D(Basis(Vector3.UP.cross(avant).normalized(), Vector3.UP, avant), p)
