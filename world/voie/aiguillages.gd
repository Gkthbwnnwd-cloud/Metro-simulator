class_name Aiguillages
extends RefCounted
## Aiguillages simplifiés (seulement si les données en ont : PlanLigne.aiguillages) :
## - « bretelle » : voie diagonale de la voie 1 (à pk_voie1) à la voie 2 (à pk_voie2) :
##   pistes, rails de sécurité, traverses longues ;
## - « simple » : départ de voie déviée sur la voie indiquée, vers le côté `cote`,
##   dans le sens de la pointe, sur LONGUEUR_DEVIEE m : la voie déviée s'écarte jusqu'à
##   disparaître dans le piédroit (départ d'un tunnel de raccordement), jamais coupée en l'air.
## Plus un moteur d'aiguille (boîtier) et une petite plaque blanche au pied.
## Construits par le morceau qui contient le PK de départ (ils peuvent déborder un peu).

const TRONCONS := 4
const LONGUEUR_DEVIEE := 22.0
const ECART_DEVIEE := 0.9 # écart minimal
const RETRAIT_BANQUETTE := 0.7 # m entre le piédroit et le bord de la banquette
const ENFOUI := 1.35 # m entre le piédroit et l'axe de la voie déviée à son bout (pistes cachées)

const C_MOTEUR := Color(0.2, 0.22, 0.2, 0.0) # UNI
const C_PLAQUE := Color(0.9, 0.9, 0.86, 0.0) # UNI
## Lames mobiles (creer_lames) : la pointe s'écarte d'environ 11 cm sur 10 m de lames.
const ANGLE_LAMES := 0.011
const LONGUEUR_LAMES := 10.0


static func construire(m: MaillageMonde, plan: PlanLigne, origine: Vector3, a: float, b: float) -> void:
	var demi_e := plan.ligne.entraxe * 0.5
	for e in plan.aiguillages:
		var d: Dictionary = e
		var type: String = str(d["type"])
		if type == "bretelle":
			var p1: float = float(d["pk_voie1"])
			var p2: float = float(d["pk_voie2"])
			if minf(p1, p2) < a or minf(p1, p2) >= b:
				continue
			_troncons(m, plan, origine, p1, demi_e, p2, -demi_e)
			_moteur(m, plan, origine, p1, 1.0)
			_moteur(m, plan, origine, p2, -1.0)
		else:
			var pk: float = float(d["pk"])
			if pk < a or pk >= b:
				continue
			var voie: float = -1.0 if int(d["voie"]) == 2 else 1.0
			var vers: float = 1.0 if str(d["cote"]) == "droite" else -1.0
			var sens: float = -1.0 if str(d["pointe"]) == "sens2" else 1.0
			var x0 := voie * (demi_e + plan.ecart(pk))
			var pk_fin := pk + sens * LONGUEUR_DEVIEE
			_troncons(m, plan, origine, pk, x0, pk_fin, x0 + vers * ecart_devie(plan, pk_fin, x0, vers),
					_mur(plan, pk_fin))
			_moteur(m, plan, origine, pk, voie)


## Écart latéral de la voie déviée à son bout : assez pour que ses deux pistes passent
## derrière le piédroit (tunnel ou voûte de station) du côté `vers`.
static func ecart_devie(plan: PlanLigne, pk_fin: float, x0: float, vers: float) -> float:
	if plan.ligne.air_libre(pk_fin):
		return ECART_DEVIEE # à l'air libre : pas de piédroit où s'enfoncer
	var z := plan.zone_a(pk_fin)
	var mur := SectionTunnel.DEMI_LARGEUR
	if not z.is_empty():
		mur = SectionStation.demi_largeur(z, plan.ligne.entraxe)
	return maxf(ECART_DEVIEE, mur - x0 * vers + ENFOUI)


## Demi-largeur du piédroit au PK (INF à l'air libre : rien où s'enfoncer).
static func _mur(plan: PlanLigne, pk: float) -> float:
	if plan.ligne.air_libre(pk):
		return INF
	var z := plan.zone_a(pk)
	if not z.is_empty():
		if not bool(z["central"]):
			# Quais latéraux : la voie déviée passe sous le quai, cachée dès son nez.
			return plan.ligne.entraxe * 0.5 + plan.ecart(pk) + PlanLigne.DEGAGEMENT + RETRAIT_BANQUETTE
		return SectionStation.demi_largeur(z, plan.ligne.entraxe)
	return SectionTunnel.DEMI_LARGEUR


## Voie droite approchée par TRONCONS boîtes entre (pk_a, x_a) et (pk_b, x_b). `mur` : ce qui
## est entièrement derrière le piédroit (|x| au-delà) n'est pas construit (il flotterait
## dans la terre, invisible).
static func _troncons(m: MaillageMonde, plan: PlanLigne, origine: Vector3, pk_a: float, x_a: float,
		pk_b: float, x_b: float, mur: float = INF) -> void:
	var ligne := plan.ligne
	var amb := plan.ambiance(pk_a)
	for i in TRONCONS:
		var t0 := float(i) / float(TRONCONS)
		var t1 := float(i + 1) / float(TRONCONS)
		var pa := _point(ligne, origine, lerpf(pk_a, pk_b, t0), lerpf(x_a, x_b, t0))
		var pb := _point(ligne, origine, lerpf(pk_a, pk_b, t1), lerpf(x_a, x_b, t1))
		var avant := pb - pa
		var longueur := avant.length()
		if longueur < 0.01:
			continue
		var z := avant / longueur
		var x := Vector3.UP.cross(z).normalized()
		var base := Basis(x, Vector3.UP, z)
		var milieu := (pa + pb) * 0.5
		var xa := lerpf(x_a, x_b, t0)
		var xb := lerpf(x_a, x_b, t1)
		var s_x := signf(x.dot(ligne.droite(lerpf(pk_a, pk_b, t0))))
		for c in [-1.0, 1.0]:
			var cf: float = c
			# Piste ou rail qui commence déjà dans la banquette ou le piédroit : omis (il
			# flotterait dans la masse, invisible) ; ceux qui y entrent restent.
			if absf(xa + s_x * cf * SectionVoie.X_PISTE) - SectionVoie.DEMI_PISTE <= mur - RETRAIT_BANQUETTE:
				m.boite_vue(Transform3D(base, milieu + x * (cf * SectionVoie.X_PISTE) + Vector3.UP * -0.09),
						Vector3(SectionVoie.DEMI_PISTE, 0.09, longueur * 0.5), SectionVoie.C_PISTE, amb, 0.0)
			if absf(xa + s_x * cf * SectionVoie.X_RAIL) - 0.035 <= mur - RETRAIT_BANQUETTE:
				m.boite_vue(Transform3D(base, milieu + x * (cf * SectionVoie.X_RAIL) + Vector3.UP * -0.105),
						Vector3(0.035, 0.075, longueur * 0.5), SectionVoie.C_RAIL, amb, 0.0)
		var k := 0.75
		while k < longueur:
			var xk := lerpf(xa, xb, k / longueur)
			if absf(xk) - 1.4 > mur - RETRAIT_BANQUETTE:
				break # traverse entièrement sous la banquette ou dans la terre
			var p := pa + z * k + Vector3.UP * (SectionVoie.Y_TRAVERSE - 0.03)
			m.boite_vue(Transform3D(base, p), Vector3(1.4, 0.03, 0.11), SectionVoie.C_TRAVERSE, amb, 0.0)
			k += 1.5


## Moteur d'aiguille et plaque blanche, à l'extérieur de la voie (+1 : voie 1, -1 : voie 2).
static func _moteur(m: MaillageMonde, plan: PlanLigne, origine: Vector3, pk: float, voie: float) -> void:
	var ligne := plan.ligne
	var tf := Balayage.repere_de(ligne, origine, pk)
	var xm := voie * (ligne.entraxe * 0.5 + 1.55)
	var base := Signaletique.base_face(tf.basis.z * voie)
	var amb := plan.ambiance(pk)
	m.boite_vue(Transform3D(base, tf.origin + tf.basis.x * xm + Vector3.UP * -0.12),
			Vector3(0.3, 0.16, 0.25), C_MOTEUR, amb, 0.0)
	m.panneau(Transform3D(base, tf.origin + tf.basis.x * (xm + voie * 0.25) + Vector3.UP * 0.3),
			Vector2(0.1, 0.1), C_PLAQUE, amb, 0.0)
	# Tige de la plaque, plantée dans le moteur.
	m.boite_vue(Transform3D(base, tf.origin + tf.basis.x * (xm + voie * 0.25) + Vector3.UP * 0.16 - base.z * 0.013),
			Vector3(0.012, 0.19, 0.012), C_MOTEUR, amb, 0.0)


static func _point(ligne: LineData, origine: Vector3, pk: float, x: float) -> Vector3:
	return ligne.position_axe(pk) - origine + ligne.droite(pk) * x


# ---------- Lames mobiles (aiguilles commandées, signaling/aiguilles.gd) ----------


## Deux lames qui pivotent autour de leur talon (côté cœur). Placées dans le repère du
## monde (le monde est à l'origine). regler(0) : position normale ; regler(1) : déviée.
class LamesAiguille:
	extends Node3D

	var pivots: Array[Node3D] = []
	var sens_ecart := 1.0
	var deviation := 0.0

	func regler(p_deviation: float) -> void:
		deviation = clampf(p_deviation, 0.0, 1.0)
		var ang := lerpf(Aiguillages.ANGLE_LAMES, -Aiguillages.ANGLE_LAMES, deviation) * sens_ecart
		for p in pivots:
			p.rotation.y = ang


## point : {voie (1|2), pk (pointe), pk_coeur, cote} (voir Aiguilles). Lames en acier poli,
## éclairées par le shader commun avec l'ambiance du lieu.
static func creer_lames(plan: PlanLigne, point: Dictionary, materiau: Material) -> LamesAiguille:
	var ligne := plan.ligne
	var pk := float(point["pk"])
	var dir := signf(float(point["pk_coeur"]) - pk)
	var x0 := (1.0 if int(point["voie"]) == 1 else -1.0) * ligne.entraxe * 0.5
	var z := (ligne.tangente(pk) * dir).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var n := LamesAiguille.new()
	n.name = "Lames_%d_%d" % [int(point["voie"]), int(pk)]
	n.sens_ecart = 1.0 if str(point.get("cote", "droite")) == "droite" else -1.0
	n.transform = Transform3D(Basis(x, Vector3.UP, z), ligne.position_axe(pk) + ligne.droite(pk) * x0)
	var amb := plan.ambiance(pk)
	var m := MaillageMonde.new()
	m.boite(Transform3D(Basis(), Vector3(0.0, SectionVoie.Y_TRAVERSE + 0.07, -LONGUEUR_LAMES * 0.5)),
			Vector3(0.03, 0.06, LONGUEUR_LAMES * 0.5), SectionVoie.C_RAIL, amb, 0.0)
	var mesh := m.vers_mesh()
	for c in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(float(c) * (SectionVoie.X_RAIL - 0.08), 0.0, LONGUEUR_LAMES)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = materiau
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		n.add_child(pivot)
		n.pivots.append(pivot)
	n.regler(0.0)
	return n
