class_name Voyageurs
extends RefCounted
## Voyageurs immobiles sur les quais (pour la vie de la station) : silhouettes low-poly
## (jambes, manteau, tête, parfois un sac), quatre variantes de couleurs, tailles variées.
## Huit par quai (la foule animée selon l'heure est dans passengers/), tirés au hasard mais toujours les mêmes (graine = station + quai).
## Un MultiMeshInstance3D par variante et par morceau : coût GPU faible, aucun sommet
## ajouté au maillage du morceau.

const PAR_QUAI := 8 # flâneurs immobiles ; la foule qui attend est animée (passengers/)
const RECUL_BORD := 1.0 # m derrière le nez du quai (bande claire et bande d'éveil)

const PEAUX := [Color(0.85, 0.66, 0.52, 0.0), Color(0.55, 0.38, 0.27, 0.0), Color(0.72, 0.55, 0.42, 0.0), Color(0.36, 0.25, 0.18, 0.0)]
const MANTEAUX := [Color(0.12, 0.14, 0.22, 0.0), Color(0.62, 0.52, 0.38, 0.0), Color(0.3, 0.3, 0.32, 0.0), Color(0.5, 0.16, 0.14, 0.0)]
const JAMBES := [Color(0.1, 0.1, 0.11, 0.0), Color(0.18, 0.24, 0.38, 0.0), Color(0.22, 0.2, 0.18, 0.0), Color(0.12, 0.12, 0.14, 0.0)]

static var _maillages: Array[ArrayMesh] = []


## Silhouette n° v (pieds à l'origine, regard vers +Z) : deux jambes et des chaussures,
## manteau un peu évasé (épaules, buste, bas), bras le long du corps avec les mains, cou,
## tête et cheveux, parfois un sac. Une quinzaine de boîtes : forme humaine lisible, coût faible.
static func maillage(v: int) -> ArrayMesh:
	if _maillages.is_empty():
		for i in PEAUX.size():
			var m := MaillageMonde.new()
			var id := Basis.IDENTITY
			var a := PlanLigne.AMB_STATION
			var jambe: Color = JAMBES[i]
			var manteau: Color = MANTEAUX[i]
			var peau: Color = PEAUX[i]
			var cheveux := Color(0.1, 0.08, 0.06, 0.0) if i % 3 != 2 else Color(0.55, 0.45, 0.3, 0.0)
			for s in [-1.0, 1.0]:
				m.boite(Transform3D(id, Vector3(s * 0.085, 0.4, 0)), Vector3(0.07, 0.4, 0.08), jambe, a, 0.0)
				m.boite(Transform3D(id, Vector3(s * 0.085, 0.04, 0.03)), Vector3(0.065, 0.04, 0.12), Color(0.05, 0.05, 0.05, 0.0), a, 0.0)
				m.boite(Transform3D(id, Vector3(s * 0.25, 1.18, 0)), Vector3(0.05, 0.27, 0.06), manteau, a, 0.0)
				m.boite(Transform3D(id, Vector3(s * 0.25, 0.86, 0)), Vector3(0.04, 0.05, 0.04), peau, a, 0.0)
			m.boite(Transform3D(id, Vector3(0, 0.88, 0)), Vector3(0.19, 0.14, 0.12), manteau, a, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.2, 0)), Vector3(0.2, 0.2, 0.12), manteau, a, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.42, 0)), Vector3(0.21, 0.04, 0.12), manteau, a, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.5, 0)), Vector3(0.045, 0.04, 0.045), peau, a, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.63, 0.01)), Vector3(0.085, 0.1, 0.095), peau, a, 0.0)
			m.boite(Transform3D(id, Vector3(0, 1.72, -0.005)), Vector3(0.09, 0.03, 0.1), cheveux, a, 0.0)
			if i % 2 == 1:
				m.boite(Transform3D(id, Vector3(0.3, 0.85, 0.0)), Vector3(0.05, 0.16, 0.15), Color(0.2, 0.15, 0.1, 0.0), a, 0.0)
			_maillages.append(m.vers_mesh())
	return _maillages[v % _maillages.size()]


## Montre ou cache les flâneurs immobiles déjà construits sous `racine` (nœuds « Voyageurs_n »).
static func montrer_flaneurs(racine: Node, oui: bool) -> void:
	if racine == null:
		return
	for n in racine.find_children("Voyageurs_*", "MultiMeshInstance3D", true, false):
		(n as Node3D).visible = oui


static func construire(b: Balayage, z: Dictionary, entraxe: float) -> void:
	var st: Dictionary = z["station"]
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var par_variante: Array = []
	for i in PEAUX.size():
		par_variante.append([])
	var n_quai := 0
	for q in SectionStation.quais(z, entraxe):
		var pq: Array = q
		var x0: float = pq[0]
		var x1: float = pq[1]
		var bords: Array = pq[2]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(st.get("id", "")) + "#" + str(n_quai))
		n_quai += 1
		for k in PAR_QUAI:
			var pk := pk0 + rng.randf_range(-demi + 4.0, demi - 4.0)
			var bd: Array = bords[rng.randi() % bords.size()]
			var xb: float = bd[0]
			var vv: float = bd[1]
			# Entre la bande d'éveil et le mur (ou le milieu du quai central).
			var lim_mur := x1 - 0.6 if vv < 0.0 else x0 + 0.6
			if bords.size() == 2:
				lim_mur = (x0 + x1) * 0.5
			var x := lerpf(xb - vv * RECUL_BORD, lim_mur, rng.randf() * 0.9)
			var lacet := rng.randf_range(-0.9, 0.9)
			var echelle := Vector3.ONE * rng.randf_range(0.93, 1.07)
			echelle.y *= rng.randf_range(0.92, 1.06)
			var v := rng.randi() % PEAUX.size()
			if pk < b.pk_a or pk >= b.pk_b or _sur_un_acces(z, entraxe, pk, x):
				continue
			var tf := b.repere(pk)
			var vers_voie := tf.basis.x * vv
			var base := Basis(Vector3.UP.cross(vers_voie), Vector3.UP, vers_voie).rotated(Vector3.UP, lacet)
			var pos := tf.origin + tf.basis.x * x + Vector3.UP * SectionStation.Y_QUAI
			(par_variante[v] as Array).append(Transform3D(base.scaled(echelle), pos))
	for v in par_variante.size():
		var liste: Array = par_variante[v]
		if liste.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = maillage(v)
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Voyageurs_%d" % v
		mmi.multimesh = mm
		mmi.material_override = b.ctx.materiau
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.ctx.racine.add_child(mmi)
		b.ctx.voyageurs += liste.size()


## Vrai si la place tombe dans une trémie ou sur un escalier / massif d'accès (style).
static func _sur_un_acces(z: Dictionary, entraxe: float, pk: float, x: float) -> bool:
	var st: Dictionary = z.get("style", {})
	if st.is_empty() or bool(st.get("historique", true)):
		return false
	if AccesStation.dans_tremie(z, st, pk, x):
		return true
	var a := SectionStation.demi_largeur(z, entraxe)
	return not bool(z["central"]) and absf(x) > a - 2.3 and AccesStation.pres_d_un_acces(z, st, pk, 0.3, signf(x))
