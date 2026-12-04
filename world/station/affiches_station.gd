class_name AffichesStation
extends RefCounted
## Cadres publicitaires et plans de ligne sur les murs des quais.
## Ligne sans style (ligne 1) : aplats de couleur et plan schématique (historique).
## Ligne 6 : AFFICHES ORIGINALES dessinées par code (formes, couleurs, textes inventés,
## aucune marque réelle) dans des cadres métalliques posés en corde sur la voûte, et
## plans de ligne originaux (trait, points des stations, « Vous êtes ici »).

const C_CADRE := Color(0.25, 0.27, 0.26, 0.5) # ACIER (cadres historiques)
const C_CADRE_METAL := Color(0.52, 0.53, 0.54, 0.5) # ACIER gris (cadres ligne 6)
const C_PLAN := Color(0.93, 0.92, 0.86, 0.0) # UNI (fond du plan)
const C_TRAIT := Color(0.42, 0.66, 0.5, 0.0) # UNI vert doux (teinte originale du plan)
const C_ICI := Color(1.0, 0.8, 0.05, 0.0)
const LIGNES_PLAN := [Color(0.95, 0.75, 0.1, 0.0), Color(0.2, 0.45, 0.8, 0.0), Color(0.8, 0.3, 0.5, 0.0)]
const AFFICHES := [Color(0.75, 0.55, 0.35, 0.0), Color(0.35, 0.5, 0.65, 0.0),
		Color(0.7, 0.7, 0.62, 0.0), Color(0.55, 0.3, 0.3, 0.0), Color(0.4, 0.55, 0.4, 0.0)]
## Affiches inventées : fond, encre, forme, deux couleurs de forme, texte.
const ORIGINALES := [
	[Color(0.1, 0.12, 0.3, 0.0), Color(1, 0.86, 0.4), "lanternes", Color(1.0, 0.72, 0.2, 0.0), Color(0.95, 0.4, 0.2, 0.0),
		"FESTIVAL DES LANTERNES\ndu 12 au 20 mars"],
	[Color(0.98, 0.84, 0.35, 0.0), Color(0.3, 0.16, 0.05), "soleil", Color(0.95, 0.55, 0.1, 0.0), Color(0.55, 0.75, 0.3, 0.0),
		"Miel des Collines\nle goût du soleil"],
	[Color(0.12, 0.3, 0.62, 0.0), Color(1, 1, 1), "bandes", Color(0.95, 0.95, 0.9, 0.0), Color(0.9, 0.25, 0.25, 0.0),
		"LES RAILS BLEUS\nen concert samedi"],
	[Color(0.9, 0.88, 0.82, 0.0), Color(0.12, 0.12, 0.14), "cercles", Color(0.6, 0.4, 0.25, 0.0), Color(0.3, 0.3, 0.32, 0.0),
		"Exposition\nMachines d'autrefois"],
	[Color(0.2, 0.55, 0.45, 0.0), Color(1, 1, 0.9), "damier", Color(0.95, 0.9, 0.75, 0.0), Color(0.12, 0.35, 0.3, 0.0),
		"Lisez plus loin\nbibliothèques ouvertes le dimanche"],
	[Color(0.45, 0.25, 0.15, 0.0), Color(1, 0.92, 0.8), "vague", Color(0.85, 0.6, 0.35, 0.0), Color(0.95, 0.85, 0.7, 0.0),
		"Café Lumière\nl'arôme du matin"],
	[Color(0.55, 0.1, 0.25, 0.0), Color(1, 0.9, 0.95), "cercles", Color(0.95, 0.75, 0.85, 0.0), Color(0.3, 0.05, 0.12, 0.0),
		"Opéra de poche\nLa Flûte de verre"],
	[Color(0.05, 0.08, 0.15, 0.0), Color(0.85, 0.9, 1), "bandes", Color(0.3, 0.4, 0.75, 0.0), Color(0.95, 0.95, 0.6, 0.0),
		"Train de nuit\npartez en dormant"],
]


static func construire(b: Balayage, z: Dictionary, a: float, st: Dictionary) -> void:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var amb := PlanLigne.AMB_STATION
	var historique: bool = st["historique"]
	if bool(st["publicites"]):
		for pk in SectionStation.multiples_centres(b, pk0 + 7.5, MobilierStation.ESPACE_PUBS, demi - 12.0):
			for s in [-1.0, 1.0]:
				var sg: float = s
				if historique:
					_affiche(b, pk, a, sg, amb)
				elif not AccesStation.pres_d_un_acces(z, st, pk, 4.5, sg):
					affiche_originale(b, pk, a, sg, amb, absi(roundi(pk * 0.37 + sg * 3.0)))
	for f in st["plans"]:
		var pk_plan: float = pk0 + float(f) * demi
		if pk_plan >= b.pk_a and pk_plan < b.pk_b:
			for s in [-1.0, 1.0]:
				if historique:
					_plan(b, pk_plan, a, float(s), amb)
				else:
					plan_ligne(b, pk_plan, a, float(s), amb, z["station"])


## Cadre d'affiche historique (2,6 × 1,6 m) sur la voûte, aplat de couleur.
static func _affiche(b: Balayage, pk: float, a: float, sg: float, amb: float) -> void:
	var tf := b.repere(pk)
	var pose: Array = SectionStation.sur_mur(a, 2.35, 0.03)
	var p: Vector2 = pose[0]
	var n2: Vector2 = pose[1]
	var centre := tf.origin + tf.basis.x * (p.x * sg) + Vector3.UP * p.y
	var base := Signaletique.base_face(tf.basis.x * (n2.x * sg) + Vector3.UP * n2.y)
	var c: Color = AFFICHES[absi(roundi(pk * 0.37 + sg * 3.0)) % AFFICHES.size()] as Color
	b.m.boite_vue(Transform3D(base, centre - base.z * 0.02), Vector3(1.38, 0.88, 0.02), C_CADRE, amb, 0.0)
	b.m.panneau(Transform3D(base, centre + base.z * 0.002), Vector2(1.28, 0.78), c, amb, 0.0)


## Affiche originale n° k (3,2 × 2,2 m) dans un cadre métallique gris posé en corde.
static func affiche_originale(b: Balayage, pk: float, a: float, sg: float, amb: float, k: int) -> void:
	var tf := b.repere(pk)
	var pose := SectionStation.pose_corde(a, 1.5, 3.7)
	dessiner_affiche(b, SectionStation.base_corde(tf, pose, sg), 1.6, float(pose[3]), float(pose[4]), amb, k)


## Affiche n° k sur un repère quelconque (x le long du mur, y vers le haut, z vers le
## public ; origine au centre), demi-largeur dw, demi-hauteur dh ; `creux` : profondeur
## du cadre jusqu'au mur (0 sur un mur plan). Utilisable sur un mur droit (quais aériens).
static func dessiner_affiche(b: Balayage, t: Transform3D, dw: float, dh: float, creux: float, amb: float, k: int) -> void:
	var bs := t.basis
	var d: Array = ORIGINALES[k % ORIGINALES.size()]
	b.m.boite_vue(Transform3D(bs, t.origin - bs.z * (creux * 0.5)), Vector3(dw + 0.06, dh + 0.06, creux * 0.5 + 0.02),
			C_CADRE_METAL, amb, 0.0)
	var o := t.origin + bs.z * 0.025
	b.m.panneau(Transform3D(bs, o), Vector2(dw, dh), d[0], amb, 0.0)
	_formes(b.m, bs, o + bs.z * 0.003 + bs.y * (dh * 0.28), dw, dh, str(d[2]), d[3], d[4], amb)
	var txt: String = d[5]
	var h := minf(0.17, 2.6 / maxf(float(Signaletique.largeur_texte(txt, 1.0)), 1.0))
	Signaletique.texte(b.ctx.racine, Transform3D(bs, o + bs.z * 0.008 - bs.y * (dh * 0.55)), txt, h, d[1])


## Dessin de l'affiche (quelques quads ou disques) autour de `c`, dans le plan de `bs`.
static func _formes(m: MaillageMonde, bs: Basis, c: Vector3, dw: float, dh: float, forme: String,
		c1: Color, c2: Color, amb: float) -> void:
	match forme:
		"soleil":
			m.disque(Transform3D(bs, c), dh * 0.42, 10, c1, amb, 0.0)
			m.panneau(Transform3D(bs, c - bs.y * (dh * 0.48) + bs.z * 0.002), Vector2(dw * 0.95, dh * 0.12), c2, amb, 0.0)
		"bandes":
			for i in 3:
				var r := Basis(bs.z, 0.5) * bs
				m.panneau(Transform3D(r, c + bs.x * ((float(i) - 1.0) * dw * 0.45)), Vector2(0.12, dh * 0.62),
						c1 if i != 1 else c2, amb, 0.0)
		"cercles":
			for i in 3:
				var p := c + bs.x * ((float(i) - 1.0) * dw * 0.5) + bs.z * (0.001 * float(i))
				m.disque(Transform3D(bs, p), dh * (0.2 + 0.08 * float(i % 2)), 8, c1 if i % 2 == 0 else c2, amb, 0.0)
		"damier":
			for i in 6:
				var p := c + bs.x * ((float(i % 3) - 1.0) * dw * 0.4) + bs.y * ((floorf(float(i) / 3.0) - 0.5) * dh * 0.4)
				m.panneau(Transform3D(bs, p), Vector2(dw * 0.12, dh * 0.15), c1 if i % 2 == 0 else c2, amb, 0.0)
		"vague":
			for i in 4:
				var r := Basis(bs.z, 0.25 * (1.0 if i % 2 == 0 else -1.0)) * bs
				m.panneau(Transform3D(r, c + bs.x * ((float(i) - 1.5) * dw * 0.42)), Vector2(dw * 0.24, 0.06),
						c1, amb, 0.0)
			m.disque(Transform3D(bs, c + bs.y * (dh * 0.2) + bs.z * 0.002), dh * 0.16, 8, c2, amb, 0.0)
		_: # lanternes
			for i in 5:
				var p := c + bs.x * ((float(i) - 2.0) * dw * 0.36) + bs.y * (0.12 * sin(float(i) * 1.7))
				m.panneau(Transform3D(bs, p), Vector2(0.11, 0.16), c1 if i % 2 == 0 else c2, amb, 0.25) # dessin imprimé : à peine lumineux (agent Nation)


## Plan du réseau historique encadré (fond clair et trois lignes colorées).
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


## Plan de ligne original : trait horizontal, un carré par station (placé selon le PK),
## repère jaune « Vous êtes ici », titre et liste des stations (Label3D).
static func plan_ligne(b: Balayage, pk: float, a: float, sg: float, amb: float, ici: Dictionary) -> void:
	var tf := b.repere(pk)
	var pose := SectionStation.pose_corde(a, 1.2, 2.2)
	dessiner_plan(b, SectionStation.base_corde(tf, pose, sg), float(pose[3]), float(pose[4]), amb, ici)


## Plan de ligne (1,5 m de large) sur un repère quelconque (voir dessiner_affiche).
static func dessiner_plan(b: Balayage, t: Transform3D, dh: float, creux: float, amb: float, ici: Dictionary) -> void:
	var bs := t.basis
	var dw := 0.75
	b.m.boite_vue(Transform3D(bs, t.origin - bs.z * (creux * 0.5)), Vector3(dw + 0.04, dh + 0.04, creux * 0.5 + 0.02),
			C_CADRE_METAL, amb, 0.0)
	var o := t.origin + bs.z * 0.025
	b.m.panneau(Transform3D(bs, o), Vector2(dw, dh), C_PLAN, amb, 0.0)
	var stations: Array = b.plan.ligne.stations
	if stations.is_empty():
		return
	var pk_min: float = float((stations[0] as Dictionary)["pk"])
	var pk_max: float = float((stations[stations.size() - 1] as Dictionary)["pk"])
	var ligne_y := o + bs.z * 0.004 + bs.y * (dh * 0.1)
	b.m.panneau(Transform3D(bs, ligne_y), Vector2(dw * 0.88, 0.018), C_TRAIT, amb, 0.0)
	var noms := PackedStringArray()
	for e in stations:
		var s: Dictionary = e
		var u := lerpf(-dw * 0.88, dw * 0.88, (float(s["pk"]) - pk_min) / maxf(pk_max - pk_min, 1.0))
		var est_ici := str(s.get("id", "")) == str(ici.get("id", ""))
		var r := 0.035 if est_ici else 0.022
		b.m.panneau(Transform3D(bs, ligne_y + bs.z * 0.002 + bs.x * u), Vector2(r, r), C_ICI if est_ici else Color(1, 1, 1, 0.0),
				amb, 0.0)
		noms.append(str(s.get("nom", "")))
	var encre := Color(0.1, 0.1, 0.12)
	Signaletique.texte(b.ctx.racine, Transform3D(bs, o + bs.z * 0.008 + bs.y * (dh * 0.62)),
			"%s\n%s ⇄ %s" % [b.plan.ligne.nom, noms[0], noms[noms.size() - 1]], 0.06, encre)
	Signaletique.texte(b.ctx.racine, Transform3D(bs, o + bs.z * 0.008 - bs.y * (dh * 0.25)),
			" · ".join(noms.slice(0, 5)) + "\n" + " · ".join(noms.slice(5)), 0.028, encre)
	Signaletique.texte(b.ctx.racine, Transform3D(bs, o + bs.z * 0.008 - bs.y * (dh * 0.7)),
			"Vous êtes ici : %s" % str(ici.get("nom", "")), 0.045, Color(0.35, 0.25, 0.0))
