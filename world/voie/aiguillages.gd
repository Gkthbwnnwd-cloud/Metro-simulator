class_name Aiguillages
extends RefCounted
## Aiguillages simplifiés (seulement si le champ « aiguillages » existe dans les données) :
## - « bretelle » / « communication » / « croisement » : voie diagonale complète d'une voie
##   à l'autre sur LONGUEUR m (pistes, rail central, traverses), dans le sens des PK croissants ;
## - autre type : départ d'aiguille (lames et début de diagonale sur la moitié de la longueur).
## Plus un moteur d'aiguille (boîtier) et une petite plaque blanche au pied.
## Construits par le morceau qui contient le PK de départ (ils peuvent déborder un peu).

const LONGUEUR := 32.0
const TRONCONS := 4

const C_MOTEUR := Color(0.2, 0.22, 0.2, 0.0) # UNI
const C_PLAQUE := Color(0.9, 0.9, 0.86, 0.0) # UNI


static func construire(m: MaillageMonde, plan: PlanLigne, origine: Vector3, a: float, b: float) -> void:
	for e in plan.aiguillages:
		var d: Dictionary = e
		var pk: float = float(d["pk"])
		if pk < a or pk >= b:
			continue
		var type: String = str(d["type"]).to_lower()
		var complete := type.contains("bretelle") or type.contains("communication") or type.contains("croisement")
		var depart: float = 1.0 if int(d["voie"]) == 1 else -1.0
		var fraction := 1.0 if complete else 0.5
		_diagonale(m, plan, origine, pk, depart, fraction)


## Diagonale de la voie `depart` (+1 / -1) vers l'autre, découpée en TRONCONS boîtes.
static func _diagonale(m: MaillageMonde, plan: PlanLigne, origine: Vector3, pk0: float,
		depart: float, fraction: float) -> void:
	var ligne := plan.ligne
	var demi_e := ligne.entraxe * 0.5
	var n := maxi(1, roundi(float(TRONCONS) * fraction))
	var longueur := LONGUEUR * fraction
	for i in n:
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var pa := _point(ligne, origine, pk0 + longueur * t0, depart * demi_e * (1.0 - 2.0 * t0 * fraction))
		var pb := _point(ligne, origine, pk0 + longueur * t1, depart * demi_e * (1.0 - 2.0 * t1 * fraction))
		var avant := pb - pa
		var long := avant.length()
		if long < 0.01:
			continue
		var z := avant / long
		var x := Vector3.UP.cross(z).normalized()
		var base := Basis(x, Vector3.UP, z)
		var milieu := (pa + pb) * 0.5
		var amb := plan.ambiance(pk0)
		for c in [-1.0, 1.0]:
			var cf: float = c
			# Pistes de la diagonale (lames comprises) et rails de sécurité.
			m.boite_vue(Transform3D(base, milieu + x * (cf * SectionVoie.X_PISTE) + Vector3.UP * -0.09),
					Vector3(SectionVoie.DEMI_PISTE, 0.09, long * 0.5), SectionVoie.C_PISTE, amb, 0.0)
			m.boite_vue(Transform3D(base, milieu + x * (cf * SectionVoie.X_RAIL) + Vector3.UP * -0.105),
					Vector3(0.035, 0.075, long * 0.5), SectionVoie.C_RAIL, amb, 0.0)
		# Traverses longues sous la diagonale.
		var k := 0.0
		while k < long:
			var p := pa + z * k + Vector3.UP * (SectionVoie.Y_TRAVERSE - 0.03)
			m.boite_vue(Transform3D(base, p), Vector3(1.4, 0.03, 0.11), SectionVoie.C_TRAVERSE, amb, 0.0)
			k += 1.5
	# Moteur d'aiguille et plaque au départ, à l'extérieur de la voie de départ.
	var tf := Balayage.repere_de(ligne, origine, pk0)
	var xm := depart * (demi_e + 1.6)
	var face := tf.basis.z * depart
	m.boite_vue(Transform3D(Signaletique.base_face(face), tf.origin + tf.basis.x * xm + Vector3.UP * -0.1),
			Vector3(0.3, 0.18, 0.25), C_MOTEUR, plan.ambiance(pk0), 0.0)
	m.panneau(Transform3D(Signaletique.base_face(face), tf.origin + tf.basis.x * (xm + depart * 0.25) + Vector3.UP * 0.35),
			Vector2(0.12, 0.12), C_PLAQUE, plan.ambiance(pk0), 0.0)


static func _point(ligne: LineData, origine: Vector3, pk: float, x: float) -> Vector3:
	return ligne.position_axe(pk) - origine + ligne.droite(pk) * x
