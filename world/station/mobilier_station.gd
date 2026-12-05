class_name MobilierStation
extends RefCounted
## Mobilier des quais (sur les morceaux « quai ») : sièges (coques sur banquette carrelée,
## sièges Akiko sur poutre, bancs en bois, assis-debout), cadres d'affiches et plans
## (AffichesStation), accès (AccesStation), afficheurs « prochains passages » avec
## horloge, détails de vie (DetailsStation). Ligne sans style (ligne 1) : comportement
## historique (quai central : seulement sièges dos à dos et afficheurs).

const ESPACE_SIEGES := 15.0
const ESPACE_PUBS := 15.0

const C_SOCLE := Color(0.88, 0.87, 0.84, 0.25) # CARRELAGE (socle carrelé des sièges)
const C_PIED := Color(0.18, 0.18, 0.19, 0.5) # ACIER
const C_POUTRE := Color(0.55, 0.56, 0.58, 0.5) # ACIER brossé (Akiko, assis-debout)
const C_COUSSIN := Color(0.2, 0.22, 0.25, 0.0) # UNI (appui des assis-debout)
const C_AFFICHEUR := Color(0.03, 0.03, 0.035, 0.0)


static func construire(b: Balayage, z: Dictionary, a: float, st: Dictionary) -> void:
	var central: bool = bool(z["central"])
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var amb := PlanLigne.AMB_STATION
	var historique: bool = st["historique"]
	for pk in SectionStation.multiples_centres(b, pk0 + 3.75, ESPACE_SIEGES, demi - 9.0):
		if not historique and AccesStation.pres_d_un_acces(z, st, pk, 3.0):
			continue
		for s in [-1.0, 1.0]:
			var sg: float = s
			var x := sg * (0.45 if central else a - 0.4)
			var dos := sg * (-1.0 if central else 1.0) # direction du dossier
			_sieges(b, pk, x, dos, st, amb)
	if bool(st["assis_debout"]):
		for f in [-0.78, 0.62]:
			var pk_a: float = pk0 + float(f) * demi
			if pk_a >= b.pk_a and pk_a < b.pk_b:
				for s in [-1.0, 1.0]:
					var sg: float = s
					var x := sg * (SectionStation.demi_quai_central(z, b.plan.ligne.entraxe) - 1.4 if central else a - 0.3)
					_assis_debout(b, pk_a, x, sg * (1.0 if not central else -1.0), amb)
	_afficheurs(b, z, st)
	if central and historique:
		return
	AffichesStation.construire(b, z, a, st)
	AccesStation.construire(b, z, a, st)
	DetailsStation.construire(b, z, a, st)


## Quais sans voûte (stations aériennes) : sièges contre deux murs plans en x = ±x_mur,
## assis-debout, afficheurs et horloges, poubelles. Les affiches et plans se posent avec
## AffichesStation.dessiner_affiche / dessiner_plan sur un repère donné.
static func construire_sans_voute(b: Balayage, z: Dictionary, x_mur: float, st: Dictionary) -> void:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var amb := PlanLigne.AMB_STATION
	for pk in SectionStation.multiples_centres(b, pk0 + 3.75, ESPACE_SIEGES, demi - 9.0):
		for s in [-1.0, 1.0]:
			_sieges(b, pk, float(s) * (x_mur - 0.4), float(s), st, amb)
	if bool(st["assis_debout"]):
		for f in [-0.78, 0.62]:
			var pk_a: float = pk0 + float(f) * demi
			if pk_a >= b.pk_a and pk_a < b.pk_b:
				for s in [-1.0, 1.0]:
					_assis_debout(b, pk_a, float(s) * (x_mur - 0.3), float(s), amb)
	_afficheurs(b, z, st)
	for pk in SectionStation.multiples_centres(b, pk0 + 11.25, 15.0, demi - 5.0):
		var sg := 1.0 if roundi((pk - pk0 - 11.25) / 15.0) % 2 == 0 else -1.0
		DetailsStation.poubelle(b, pk, sg * (x_mur - 0.45), amb)


## Groupe de sièges ; `dos` : côté du dossier (+1 : vers x croissants).
static func _sieges(b: Balayage, pk: float, x: float, dos: float, st: Dictionary, amb: float) -> void:
	var tf := b.repere(pk)
	var y := SectionStation.Y_QUAI
	var avant := -tf.basis.x * dos
	var base := Basis(tf.basis.z, Vector3.UP, avant).orthonormalized()
	var c: Color = st["couleur_sieges"]
	var centre := tf.origin + tf.basis.x * x
	match str(st["sieges"]):
		"banc":
			b.m.boite_vue(Transform3D(base, centre + Vector3.UP * (y + 0.44)), Vector3(1.0, 0.03, 0.2), c, amb, 0.0)
			b.m.panneau(Transform3D(base, centre + Vector3.UP * (y + 0.72) - avant * 0.2), Vector2(1.0, 0.18), c, amb, 0.0)
			for k in [-0.8, 0.8]:
				var kf: float = k
				b.m.boite_vue(Transform3D(base, centre + tf.basis.z * kf + Vector3.UP * (y + 0.21)),
						Vector3(0.03, 0.21, 0.18), C_PIED, amb, 0.0)
		"akiko":
			# Sièges individuels sur une poutre d'acier à deux pieds (pas de banquette).
			b.m.boite_vue(Transform3D(base, centre + Vector3.UP * (y + 0.36)), Vector3(1.15, 0.04, 0.05), C_POUTRE, amb, 0.0)
			for k in [-0.95, 0.95]:
				var kf: float = k
				b.m.panneau(Transform3D(base, centre + tf.basis.z * kf + Vector3.UP * (y + 0.18)), Vector2(0.03, 0.18),
						C_POUTRE, amb, 0.0)
			for k in 4:
				var p := centre + tf.basis.z * ((float(k) - 1.5) * 0.56)
				b.m.panneau(Transform3D(Basis(tf.basis.z, avant, Vector3.UP), p + Vector3.UP * (y + 0.45) + avant * 0.04),
						Vector2(0.22, 0.21), c, amb, 0.0)
				b.m.panneau(Transform3D(base.rotated(base.x, -0.18), p + Vector3.UP * (y + 0.72) - avant * 0.16),
						Vector2(0.22, 0.25), c, amb, 0.0)
		_:
			# Coques Motte sur banquette carrelée (couleur du style).
			b.m.boite_vue(Transform3D(base, centre + Vector3.UP * (y + 0.2)), Vector3(1.1, 0.2, 0.22), st["c_socle"], amb, 0.0)
			for k in 4:
				var dz := (float(k) - 1.5) * 0.52
				var p := centre + tf.basis.z * dz
				b.m.panneau(Transform3D(Basis(tf.basis.z, avant, Vector3.UP), p + Vector3.UP * (y + 0.44)),
						Vector2(0.21, 0.2), c, amb, 0.0)
				b.m.panneau(Transform3D(base, p + Vector3.UP * (y + 0.7) - avant * 0.19), Vector2(0.21, 0.24), c, amb, 0.0)


## Assis-debout : barre rembourrée à 0,75 m sur deux montants ; `dos` vers le mur.
static func _assis_debout(b: Balayage, pk: float, x: float, dos: float, amb: float) -> void:
	var tf := b.repere(pk)
	var avant := -tf.basis.x * dos
	var base := Basis(tf.basis.z, Vector3.UP, avant).orthonormalized()
	var centre := tf.origin + tf.basis.x * x + Vector3.UP * SectionStation.Y_QUAI
	b.m.boite_vue(Transform3D(base, centre + Vector3.UP * 0.76), Vector3(0.7, 0.05, 0.07), C_COUSSIN, amb, 0.0)
	for k in [-0.55, 0.55]:
		var kf: float = k
		b.m.panneau(Transform3D(base, centre + tf.basis.z * kf + Vector3.UP * 0.36 - avant * 0.02), Vector2(0.025, 0.36),
				C_POUTRE, amb, 0.0)


## Afficheur « prochains passages » suspendu (texte ambre, deux temps), pour chaque sens,
## avec une horloge suspendue au-dessus (style ligne 6).
static func _afficheurs(b: Balayage, z: Dictionary, st: Dictionary) -> void:
	var central: bool = bool(z["central"])
	var ligne := b.plan.ligne
	var nom: String = str((z["station"] as Dictionary).get("nom", ""))
	for s in [1.0, -1.0]:
		var sens: float = s
		var pk: float = float(z["pk"]) - sens * 8.0
		if pk < b.pk_a or pk >= b.pk_b:
			continue
		var tf := b.repere(pk)
		var cote := -sens if central else sens
		var x := cote * (0.6 if central else (ligne.entraxe * 0.5 + PlanLigne.DEGAGEMENT + 1.6))
		if central and not bool(st["historique"]):
			x = cote * (SectionStation.demi_quai_central(z, ligne.entraxe) - 1.0)
		var p := tf.origin + tf.basis.x * x + Vector3.UP * 3.1
		var face := tf.basis.z * sens
		var txt := _texte_ecran(ligne, sens, st, nom)
		Signaletique.cartouche(b.ctx.racine, b.m, p, face, txt, 0.11, C_AFFICHEUR,
				Color(1.0, 0.7, 0.2), PlanLigne.AMB_STATION)
		# Boîtier de l'écran (épaisseur) derrière la face, et sa tige plantée dedans.
		var t := Vector2(Signaletique.largeur_texte(txt, 0.11) + 0.088, 0.11 * (0.5 + 1.1 * float(txt.split("\n").size())))
		var dos := p - face * 0.035
		b.m.boite_vue(Transform3D(Signaletique.base_face(face), dos), Vector3(t.x * 0.5, t.y * 0.5, 0.03),
				C_AFFICHEUR, PlanLigne.AMB_STATION, 0.0)
		b.m.panneau(Transform3D(Basis(tf.basis.x, Vector3.UP, tf.basis.z), dos + Vector3.UP * 0.5), Vector2(0.015, 0.45),
				C_PIED, PlanLigne.AMB_STATION, 0.0)
		if bool(st["horloges"]):
			Signaletique.horloge(b.m, p + Vector3.UP * 0.62 + tf.basis.z * (sens * 0.03), face, 0.2, PlanLigne.AMB_STATION)


## Texte original de l'écran : destination + deux temps (ou « terminus »).
static func _texte_ecran(ligne: LineData, sens: float, st: Dictionary, nom: String) -> String:
	var dirs: Dictionary = st["directions"]
	var dest := str(dirs.get(str(int(sens)), DecorsStation.direction(ligne, sens)))
	var temps: Array = st["temps"]
	if temps.is_empty():
		return "%s   2 min" % dest
	if dest == nom:
		return "Terminus %s\nNe montez pas" % nom
	return "%s\n%d min     %d min" % [dest, int(temps[0]), int(temps[1] if temps.size() > 1 else temps[0])]
