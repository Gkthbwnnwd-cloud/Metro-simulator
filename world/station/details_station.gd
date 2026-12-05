class_name DetailsStation
extends RefCounted
## Détails de vie des quais (style « details ») : extincteurs, poubelles à sac transparent,
## papiers et prospectus au sol, bouteille et papiers sur la voie, rats (RatsVoie).
## Tirage au hasard fixe par station (graine = id), filtré sur le morceau construit.

const C_EXTINCTEUR := Color(0.78, 0.06, 0.05, 0.0) # UNI rouge
const C_NOIR := Color(0.05, 0.05, 0.05, 0.0)
const C_ANNEAU := Color(0.16, 0.32, 0.22, 0.5) # ACIER peint vert sombre
const C_SAC := Color(0.8, 0.82, 0.84, 0.0) # UNI : sac plastique clair
const C_BOUTEILLE := Color(0.18, 0.42, 0.25, 0.0)
const PAPIERS := [Color(0.95, 0.95, 0.92, 0.0), Color(0.9, 0.85, 0.6, 0.0), Color(0.75, 0.82, 0.9, 0.0),
		Color(0.9, 0.6, 0.55, 0.0)]


static func construire(b: Balayage, z: Dictionary, a: float, st: Dictionary) -> void:
	if not bool(st["details"]):
		return
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var central: bool = bool(z["central"])
	var amb := PlanLigne.AMB_STATION
	var entraxe := b.plan.ligne.entraxe
	# Extincteurs près des deux bouts de quai.
	for f in [-0.9, 0.9]:
		var pk: float = pk0 + float(f) * demi
		if pk >= b.pk_a and pk < b.pk_b:
			for s in [-1.0, 1.0]:
				_extincteur(b, pk, a, float(s), central, amb)
	# Poubelles entre les groupes de sièges, en alternance d'un côté à l'autre.
	for pk in SectionStation.multiples_centres(b, pk0 + 11.25, 15.0, demi - 5.0):
		var sg := 1.0 if roundi((pk - pk0 - 11.25) / 15.0) % 2 == 0 else -1.0
		if AccesStation.pres_d_un_acces(z, st, pk, 1.0, sg):
			continue
		var x := sg * (AccesStation.DEMI_TREMIE + 0.45 if central else a - 0.45)
		poubelle(b, pk, x, amb)
	# Papiers au sol (quais) et sur la voie, bouteille sur une traverse.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str((z["station"] as Dictionary).get("id", "")) + "#details")
	for i in 14:
		var pk := pk0 + rng.randf_range(-demi + 2.0, demi - 2.0)
		var sg := 1.0 if rng.randf() < 0.5 else -1.0
		var sur_voie := i >= 9
		var x: float
		var y: float
		if sur_voie:
			x = sg * (entraxe * 0.5 + b.plan.ecart(pk)) + rng.randf_range(-0.45, 0.45)
			y = SectionVoie.Y_SOL + 0.012
		elif central:
			var h := SectionStation.demi_quai_central(z, entraxe)
			x = rng.randf_range(-h + 0.9, h - 0.9)
			y = SectionStation.Y_QUAI + 0.006
			if AccesStation.dans_tremie(z, st, pk, x, 0.3):
				continue
		else:
			x = sg * rng.randf_range(entraxe * 0.5 + PlanLigne.DEGAGEMENT + 0.9, a - 0.7)
			y = SectionStation.Y_QUAI + 0.006
		# Tous les tirages AVANT le filtre du morceau : la suite reste la même partout.
		var angle := rng.randf() * TAU
		var c: Color = PAPIERS[rng.randi() % PAPIERS.size()] as Color
		var taille := Vector2(rng.randf_range(0.05, 0.11), rng.randf_range(0.04, 0.08))
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		var sol := Basis(Vector3.UP, angle) * Basis(tf.basis.x, -tf.basis.z, Vector3.UP)
		b.m.panneau(Transform3D(sol, tf.origin + tf.basis.x * x + Vector3.UP * y), taille, c,
				amb * (0.7 if sur_voie else 1.0), 0.0)
		if i == 12:
			var pb := tf.origin + tf.basis.x * (x + 0.3) + Vector3.UP * (SectionVoie.Y_TRAVERSE + 0.035)
			var base := Basis(Vector3.UP, angle) * Basis(Vector3.UP, tf.basis.x, Vector3.UP.cross(tf.basis.x))
			b.m.boite_vue(Transform3D(base.orthonormalized(), pb), Vector3(0.035, 0.035, 0.13), C_BOUTEILLE, amb * 0.7, 0.0)
	RatsVoie.ajouter(b, z, st)


## Extincteur rouge sur le mur (ou sur un petit poteau au milieu d'un quai central),
## avec son étiquette « Extincteur ».
static func _extincteur(b: Balayage, pk: float, a: float, sg: float, central: bool, amb: float) -> void:
	var tf := b.repere(pk)
	var y := SectionStation.Y_QUAI
	var x := sg * (SectionStation.x_mur(a, 1.6) - 0.1)
	var vers_quai := -tf.basis.x * sg
	if central:
		x = sg * 0.12
		vers_quai = tf.basis.x * sg
		b.m.boite_vue(Transform3D(Basis(-tf.basis.z, Vector3.UP, vers_quai), tf.origin + Vector3.UP * (y + 0.8)),
				Vector3(0.06, 0.8, 0.06), Signaletique.C_POTEAU, amb, 0.0)
	var base := Basis(tf.basis.z * sg, Vector3.UP, vers_quai)
	var c := tf.origin + tf.basis.x * x + Vector3.UP * (y + 0.75)
	b.m.boite_vue(Transform3D(base, c), Vector3(0.08, 0.26, 0.08), C_EXTINCTEUR, amb, 0.0)
	b.m.boite_vue(Transform3D(base, c + Vector3.UP * 0.3), Vector3(0.04, 0.04, 0.04), C_NOIR, amb, 0.0)
	var plaque := c + Vector3.UP * 0.55
	Signaletique.cartouche(b.ctx.racine, b.m, plaque, vers_quai, "Extincteur", 0.05, C_EXTINCTEUR, Color(1, 1, 1), amb)


## Poubelle : anneau vert sur pied, sac transparent clair.
static func poubelle(b: Balayage, pk: float, x: float, amb: float) -> void:
	var tf := b.repere(pk)
	var base := Basis(tf.basis.z, Vector3.UP, -tf.basis.x * signf(x))
	var pied := tf.origin + tf.basis.x * x + Vector3.UP * SectionStation.Y_QUAI
	b.m.boite_vue(Transform3D(base, pied + Vector3.UP * 0.45), Vector3(0.17, 0.3, 0.17), C_SAC, amb, 0.0)
	b.m.boite_vue(Transform3D(base, pied + Vector3.UP * 0.77), Vector3(0.2, 0.03, 0.2), C_ANNEAU, amb, 0.0)
	b.m.panneau(Transform3D(base, pied + Vector3.UP * 0.41 - base.z * 0.19), Vector2(0.025, 0.41), C_ANNEAU, amb, 0.0)
