class_name MobilierStation
extends RefCounted
## Mobilier des quais (sur les morceaux « quai ») : sièges ou bancs contre le mur,
## cadres de plans, cadres d'affiches sur la voûte, accès (couloir sombre + panneau
## « Sortie » suspendu), afficheur « prochain train » suspendu au-dessus du quai.
## Pour un quai central, seuls les sièges (dos à dos) et l'afficheur sont posés.

const ESPACE_SIEGES := 15.0
const ESPACE_PUBS := 15.0

const C_SOCLE := Color(0.88, 0.87, 0.84, 0.25) # CARRELAGE (socle carrelé des sièges)
const C_PIED := Color(0.18, 0.18, 0.19, 0.5) # ACIER
const C_CADRE := Color(0.25, 0.27, 0.26, 0.5) # ACIER (cadres)
const C_PLAN := Color(0.93, 0.92, 0.86, 0.0) # UNI (fond du plan)
const C_COULOIR := Color(0.06, 0.06, 0.065, 0.0) # UNI (couloir qui s'enfonce)
const C_SORTIE := Color(0.05, 0.22, 0.26, 0.0) # UNI (panneau original : bleu-vert sombre)
const C_AFFICHEUR := Color(0.03, 0.03, 0.035, 0.0)
const LIGNES_PLAN := [Color(0.95, 0.75, 0.1, 0.0), Color(0.2, 0.45, 0.8, 0.0), Color(0.8, 0.3, 0.5, 0.0)]
const AFFICHES := [Color(0.75, 0.55, 0.35, 0.0), Color(0.35, 0.5, 0.65, 0.0),
		Color(0.7, 0.7, 0.62, 0.0), Color(0.55, 0.3, 0.3, 0.0), Color(0.4, 0.55, 0.4, 0.0)]


static func construire(b: Balayage, z: Dictionary, a: float, decor: Dictionary) -> void:
	var central: bool = bool(z["central"])
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var amb := PlanLigne.AMB_STATION
	for pk in SectionStation.multiples_centres(b, pk0 + 3.75, ESPACE_SIEGES, demi - 9.0):
		for s in [-1.0, 1.0]:
			var sg: float = s
			var x := sg * (0.45 if central else a - 0.4)
			var dos := sg * (-1.0 if central else 1.0) # direction du dossier
			_sieges(b, pk, x, dos, decor, amb)
	_afficheurs(b, z, a)
	if central:
		return
	for pk in SectionStation.multiples_centres(b, pk0 + 7.5, ESPACE_PUBS, demi - 12.0):
		_affiche(b, pk, a, amb)
	for f in decor["plans"]:
		var pk_plan: float = pk0 + float(f) * demi
		if pk_plan >= b.pk_a and pk_plan < b.pk_b:
			for s in [-1.0, 1.0]:
				_plan(b, pk_plan, a, float(s), amb)
	for e in DecorsStation.sorties(z["station"], decor):
		var ent: Array = e
		var pk_s: float = pk0 + float(ent[0]) * demi
		if pk_s < b.pk_a or pk_s >= b.pk_b:
			continue
		var cote: String = str(ent[1])
		for s in [-1.0, 1.0]:
			var sg: float = s
			if cote == "deux" or (cote == "droite") == (sg > 0.0):
				_sortie(b, pk_s, a, sg, amb)


## Groupe de 4 sièges (coques sur socle carrelé) ou banc en bois ; `dos` : côté du dossier.
static func _sieges(b: Balayage, pk: float, x: float, dos: float, decor: Dictionary, amb: float) -> void:
	var tf := b.repere(pk)
	var y := SectionStation.Y_QUAI
	var avant := -tf.basis.x * dos
	var base := Basis(tf.basis.z, Vector3.UP, avant).orthonormalized()
	var c: Color = decor["couleur_sieges"]
	var centre := tf.origin + tf.basis.x * x
	if str(decor["sieges"]) == "banc":
		b.m.boite_vue(Transform3D(base, centre + Vector3.UP * (y + 0.44)), Vector3(1.0, 0.03, 0.2), c, amb, 0.0)
		b.m.panneau(Transform3D(base, centre + Vector3.UP * (y + 0.72) - avant * 0.2), Vector2(1.0, 0.18), c, amb, 0.0)
		for k in [-0.8, 0.8]:
			var kf: float = k
			b.m.boite_vue(Transform3D(base, centre + tf.basis.z * kf + Vector3.UP * (y + 0.21)),
					Vector3(0.03, 0.21, 0.18), C_PIED, amb, 0.0)
		return
	b.m.boite_vue(Transform3D(base, centre + Vector3.UP * (y + 0.2)), Vector3(1.1, 0.2, 0.22), C_SOCLE, amb, 0.0)
	for k in 4:
		var dz := (float(k) - 1.5) * 0.52
		var p := centre + tf.basis.z * dz
		b.m.panneau(Transform3D(Basis(tf.basis.z, avant, Vector3.UP), p + Vector3.UP * (y + 0.44)),
				Vector2(0.21, 0.2), c, amb, 0.0)
		b.m.panneau(Transform3D(base, p + Vector3.UP * (y + 0.7) - avant * 0.19), Vector2(0.21, 0.24), c, amb, 0.0)


## Cadre d'affiche (2,6 × 1,6 m) sur la voûte, au-dessus du quai, sur les deux murs.
static func _affiche(b: Balayage, pk: float, a: float, amb: float) -> void:
	var tf := b.repere(pk)
	var pose: Array = SectionStation.sur_mur(a, 2.35, 0.03)
	var p: Vector2 = pose[0]
	var n2: Vector2 = pose[1]
	for s in [-1.0, 1.0]:
		var sg: float = s
		var centre := tf.origin + tf.basis.x * (p.x * sg) + Vector3.UP * p.y
		var base := Signaletique.base_face(tf.basis.x * (n2.x * sg) + Vector3.UP * n2.y)
		var c: Color = AFFICHES[absi(roundi(pk * 0.37 + sg * 3.0)) % AFFICHES.size()] as Color
		b.m.boite_vue(Transform3D(base, centre - base.z * 0.02), Vector3(1.38, 0.88, 0.02), C_CADRE, amb, 0.0)
		b.m.panneau(Transform3D(base, centre + base.z * 0.002), Vector2(1.28, 0.78), c, amb, 0.0)


## Plan du réseau encadré (dessin original : fond clair et trois lignes colorées).
static func _plan(b: Balayage, pk: float, a: float, sg: float, amb: float) -> void:
	var tf := b.repere(pk)
	var pose: Array = SectionStation.sur_mur(a, 1.75, 0.03)
	var p: Vector2 = pose[0]
	var n2: Vector2 = pose[1]
	var centre := tf.origin + tf.basis.x * (p.x * sg) + Vector3.UP * p.y
	var base := Signaletique.base_face(tf.basis.x * (n2.x * sg) + Vector3.UP * n2.y)
	b.m.boite_vue(Transform3D(base, centre - base.z * 0.02), Vector3(0.62, 0.47, 0.02), C_CADRE, amb, 0.0)
	b.m.panneau(Transform3D(base, centre + base.z * 0.002), Vector2(0.56, 0.41), C_PLAN, amb, 0.0)
	for i in LIGNES_PLAN.size():
		var y := (float(i) - 1.0) * 0.12
		var penche := Basis(base.z, 0.25 * (float(i) - 1.0)) * base
		var couleur: Color = LIGNES_PLAN[i] as Color
		b.m.panneau(Transform3D(penche, centre + base.z * 0.004 + base.y * y), Vector2(0.45, 0.012),
				couleur, amb, 0.0)


## Accès : bouche de couloir sombre dans le mur et panneau « Sortie » suspendu,
## perpendiculaire au mur, tourné vers le train qui arrive le long de ce quai.
static func _sortie(b: Balayage, pk: float, a: float, sg: float, amb: float) -> void:
	var tf := b.repere(pk)
	var x_haut := SectionStation.x_mur(a, 3.0) - 0.05
	var centre := tf.origin + tf.basis.x * (sg * (x_haut + a) * 0.5) + Vector3.UP * (SectionStation.Y_QUAI + 1.05)
	var base := Basis(tf.basis.x, Vector3.UP, tf.basis.z)
	b.m.boite(Transform3D(base, centre), Vector3((a - x_haut) * 0.5 + 0.02, 1.05, 1.2), C_COULOIR, amb * 0.3, 0.0)
	var face := tf.basis.z * sg # quai droit : train du sens 1, qui arrive des PK plus petits
	var p := tf.origin + tf.basis.x * (sg * (a - 1.6)) + Vector3.UP * 3.2
	Signaletique.cartouche(b.ctx.racine, b.m, p, face, "Sortie", 0.2, C_SORTIE, Color(1, 1, 1), amb, Vector2(0.95, 0.34))
	b.m.panneau(Transform3D(Signaletique.base_face(-face), p - face * 0.01), Vector2(0.475, 0.17), C_SORTIE, amb, 0.0)


## Afficheur « prochain train » suspendu au milieu du quai (texte ambre), pour chaque sens.
static func _afficheurs(b: Balayage, z: Dictionary, a: float) -> void:
	var central: bool = bool(z["central"])
	var ligne := b.plan.ligne
	for s in [1.0, -1.0]:
		var sens: float = s
		var pk: float = float(z["pk"]) - sens * 8.0
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		var cote := -sens if central else sens
		var x := cote * (0.6 if central else (ligne.entraxe * 0.5 + PlanLigne.DEGAGEMENT + 1.6))
		var p := tf.origin + tf.basis.x * x + Vector3.UP * 3.1
		var face := tf.basis.z * sens
		var txt := "%s   2 min" % DecorsStation.direction(ligne, sens)
		Signaletique.cartouche(b.ctx.racine, b.m, p, face, txt, 0.11, C_AFFICHEUR,
				Color(1.0, 0.7, 0.2), PlanLigne.AMB_STATION)
		b.m.panneau(Transform3D(Basis(tf.basis.x, Vector3.UP, tf.basis.z), p + Vector3.UP * 0.55), Vector2(0.015, 0.4),
				C_PIED, PlanLigne.AMB_STATION, 0.0)
