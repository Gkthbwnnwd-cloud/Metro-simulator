class_name AccesStation
extends RefCounted
## Accès des quais : sorties et correspondances (style : « sorties », « correspondances »).
## Types : « simple » (ligne 1 : bouche sombre + panneau « Sortie »), « couloir » (débouché
## en plein cintre carrelé dans le piédroit), « escalier » (volée MONTANTE visible, le long
## du mur, vers un palier sombre sous la voûte), « tremie » (quai central : trémie au milieu
## du quai, parapets carrelés, escalier qui descend), « escalier_bout » (quai central :
## escalier MONTANT au bout du quai, dans l'axe, vers un massif percé d'une baie).
## Distributeurs verts près des accès.

const DEMI_TREMIE := 1.3 # m (largeur de la trémie : 2,6 m)
const DEMI_L_TREMIE := 4.5 # m (longueur : 9 m)
const MARCHES := 10
const GIRON := 0.3
const HAUTEUR_MARCHE := 0.17

const C_COULOIR := Color(0.06, 0.06, 0.065, 0.0) # UNI (couloir qui s'enfonce)
const C_SORTIE := Color(0.05, 0.22, 0.26, 0.0) # UNI (panneau original : bleu-vert sombre)
const C_CORRESP := Color(0.2, 0.12, 0.34, 0.0) # UNI (panneau original : violet sombre)
const C_MARCHE := Color(0.52, 0.51, 0.49, 0.75) # DALLES (nez en carborundum)
const C_MAIN := Color(0.6, 0.61, 0.63, 0.5) # ACIER (main courante)
const C_DISTRIB := Color(0.1, 0.42, 0.28, 0.0) # UNI vert (automates de vente)
const C_ECRAN := Color(0.05, 0.07, 0.1, 1.0) # EMISSIF faible (écran)


static func a_des_tremies(z: Dictionary, st: Dictionary) -> bool:
	return bool(z["central"]) and not bool(st.get("historique", true)) and not (st.get("tremies", []) as Array).is_empty()


## Trémies : [[pk_debut, pk_fin], ...] (vide si la station n'en a pas).
static func tremies(z: Dictionary, st: Dictionary) -> Array:
	var liste: Array = []
	if not a_des_tremies(z, st):
		return liste
	for f in st["tremies"]:
		var c: float = float(z["pk"]) + float(f) * float(z["demi_quai"])
		liste.append([c - DEMI_L_TREMIE, c + DEMI_L_TREMIE])
	return liste


## Escaliers montants de bout de quai central : [[pk_debut, pk_fin], ...].
static func escaliers_bout(z: Dictionary, st: Dictionary) -> Array:
	var liste: Array = []
	if not a_des_tremies(z, st):
		return liste
	for groupe in [st["sorties"], st["correspondances"]]:
		for e in groupe:
			var ac: Dictionary = e
			if str(ac["type"]) == "escalier_bout":
				var d := 1.0 if float(ac["f"]) >= 0.0 else -1.0
				var bout := float(z["pk"]) + d * float(z["demi_quai"])
				var debut := bout - d * TremiesStation.longueur_escalier_bout()
				liste.append([minf(bout, debut), maxf(bout, debut)])
	return liste


## Vrai si (pk, x) tombe dans une trémie ou un escalier de bout de quai (marge en m autour).
static func dans_tremie(z: Dictionary, st: Dictionary, pk: float, x: float, marge: float = 0.4) -> bool:
	if absf(x) > DEMI_TREMIE + TremiesStation.EP_PARAPET + marge:
		return false
	for t in tremies(z, st) + escaliers_bout(z, st):
		var tr: Array = t
		if pk > float(tr[0]) - marge and pk < float(tr[1]) + marge:
			return true
	return false


## Vrai si pk est à moins de `marge` m de l'emprise d'un accès (côté sg ; 0 = les deux).
static func pres_d_un_acces(z: Dictionary, st: Dictionary, pk: float, marge: float, sg: float = 0.0) -> bool:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	for liste in [st["sorties"], st["correspondances"]]:
		for e in liste:
			var ac: Dictionary = e
			var cote := str(ac["cote"])
			if sg != 0.0 and cote != "deux" and (cote == "droite") != (sg > 0.0):
				continue
			var c := pk0 + float(ac["f"]) * demi
			var demi_l := 3.2 if str(ac["type"]) == "escalier" else 1.5
			if absf(pk - c) < demi_l + marge:
				return true
	for t in tremies(z, st) + escaliers_bout(z, st):
		var tr: Array = t
		if pk > float(tr[0]) - marge and pk < float(tr[1]) + marge:
			return true
	return false


## Hauteur de la voûte au-dessus de l'abscisse x.
static func y_voute(a: float, x: float) -> float:
	var t := clampf(absf(x) / a, 0.0, 1.0)
	return SectionStation.Y0 + SectionStation.FLECHE * sqrt(1.0 - t * t)


static func construire(b: Balayage, z: Dictionary, a: float, st: Dictionary) -> void:
	var pk0: float = float(z["pk"])
	var demi: float = float(z["demi_quai"])
	var tr_faites := {}
	if bool(z["central"]):
		TremiesStation.escaliers_de_bout(b, z, st)
	for groupe in [[st["sorties"], C_SORTIE], [st["correspondances"], C_CORRESP]]:
		var gr: Array = groupe
		for e in gr[0]:
			var ac: Dictionary = e
			var f: float = ac["f"]
			var pk_s := pk0 + f * demi
			if pk_s < b.pk_a or pk_s >= b.pk_b:
				continue
			var fond: Color = gr[1]
			if bool(z["central"]):
				if a_des_tremies(z, st) and str(ac["type"]) == "escalier_bout":
					continue
				if a_des_tremies(z, st):
					var cle := snappedf(f, 0.01)
					TremiesStation.tremie(b, z, st, pk_s, ac, fond, tr_faites.has(cle))
					tr_faites[cle] = true
				continue
			var d := 1.0 if f >= 0.0 else -1.0
			for s in [-1.0, 1.0]:
				var sg: float = s
				var cote := str(ac["cote"])
				if cote != "deux" and (cote == "droite") != (sg > 0.0):
					continue
				match str(ac["type"]):
					"simple":
						simple(b, pk_s, a, sg, PlanLigne.AMB_STATION)
					"escalier":
						escalier(b, pk_s, a, sg, d, st, str(ac["texte"]), fond)
					_:
						couloir(b, pk_s, a, sg, st, str(ac["texte"]), fond)


## Ligne 1 : bouche de couloir sombre et panneau « Sortie » suspendu, perpendiculaire au
## mur, tourné vers le train qui arrive le long de ce quai.
static func simple(b: Balayage, pk: float, a: float, sg: float, amb: float) -> void:
	var tf := b.repere(pk)
	var x_haut := SectionStation.x_mur(a, 3.0) - 0.05
	var centre := tf.origin + tf.basis.x * (sg * (x_haut + a) * 0.5) + Vector3.UP * (SectionStation.Y_QUAI + 1.05)
	var base := Basis(tf.basis.x, Vector3.UP, tf.basis.z)
	b.m.boite(Transform3D(base, centre), Vector3((a - x_haut) * 0.5 + 0.02, 1.05, 1.2), C_COULOIR, amb * 0.3, 0.0)
	var face := tf.basis.z * sg # quai droit : train du sens 1, qui arrive des PK plus petits
	var p := tf.origin + tf.basis.x * (sg * (a - 1.6)) + Vector3.UP * 3.2
	Signaletique.cartouche(b.ctx.racine, b.m, p, face, "Sortie", 0.2, C_SORTIE, Color(1, 1, 1), amb, Vector2(0.95, 0.34))
	b.m.panneau(Transform3D(Signaletique.base_face(-face), p - face * 0.01), Vector2(0.475, 0.17), C_SORTIE, amb, 0.0)


## Débouché de couloir en plein cintre : massif carrelé plan devant le mur courbe, cadre
## coloré (style « couleur_debouche »), baie sombre, panneau suspendu, distributeur.
static func couloir(b: Balayage, pk: float, a: float, sg: float, st: Dictionary, texte: String, fond: Color) -> void:
	var amb := PlanLigne.AMB_STATION
	var tf := b.repere(pk)
	var y_q := SectionStation.Y_QUAI
	var x_f := SectionStation.x_mur(a, y_q + 2.95) - 0.05
	var vers_quai := -tf.basis.x * sg
	var base := Basis(tf.basis.z * sg, Vector3.UP, vers_quai)
	var centre := tf.origin + tf.basis.x * (sg * (x_f + a + 0.2) * 0.5) + Vector3.UP * (y_q + 1.5)
	b.m.boite_vue(Transform3D(base, centre), Vector3(1.7, 1.5, (a + 0.2 - x_f) * 0.5), st["c_carrelage"], amb, 0.0)
	var face := tf.origin + tf.basis.x * (sg * x_f) + vers_quai * 0.005
	baie(b.m, Transform3D(base, face + Vector3.UP * y_q), 1.0, 1.6, st["c_debouche"], amb)
	_panneau_acces(b, tf, a, sg, texte, fond, 0.0)
	_distributeur(b, pk - 2.6 * sg, a, sg, amb)


## Baie en plein cintre sur un plan (repère : x le long du mur, y vers le haut, z vers le
## quai, origine au pied) : cadre coloré puis ouverture sombre.
static func baie(m: MaillageMonde, t: Transform3D, demi_l: float, h_droit: float, cadre: Color, amb: float) -> void:
	var bs := t.basis
	var o := t.origin
	m.panneau(Transform3D(bs, o + bs.y * (h_droit * 0.5)), Vector2(demi_l + 0.18, h_droit * 0.5), cadre, amb, 0.0)
	m.disque(Transform3D(bs, o + bs.y * h_droit), demi_l + 0.18, 10, cadre, amb, 0.0)
	m.panneau(Transform3D(bs, o + bs.y * (h_droit * 0.5) + bs.z * 0.004), Vector2(demi_l, h_droit * 0.5), C_COULOIR,
			amb * 0.3, 0.0)
	m.disque(Transform3D(bs, o + bs.y * h_droit + bs.z * 0.004), demi_l, 10, C_COULOIR, amb * 0.3, 0.0)


## Escalier montant le long du mur du côté sg, vers les PK du signe d (bout de quai) :
## marches, contremarches, limon côté quai, main courante, palier sombre dans un massif.
static func escalier(b: Balayage, pk_s: float, a: float, sg: float, d: float, st: Dictionary, texte: String,
		fond: Color) -> void:
	var amb := PlanLigne.AMB_STATION
	var tf := b.repere(pk_s)
	var tt := -tf.basis.z * d # sens de la montée
	var xx := tf.basis.x * sg # vers le mur
	var o := tf.origin
	var x_ext := a - 0.45
	var x_int := x_ext - 1.6
	var y_q := SectionStation.Y_QUAI
	var u0 := -float(MARCHES) * GIRON * 0.5
	var c_cm: Color = st["c_socle"]
	var p := func(x: float, y: float, uu: float) -> Vector3: return o + xx * x + Vector3.UP * y + tt * uu
	for k in MARCHES:
		var y0 := y_q + float(k) * HAUTEUR_MARCHE
		var y1 := y0 + HAUTEUR_MARCHE
		var u := u0 + float(k) * GIRON
		b.m.quad(p.call(x_int, y0, u), p.call(x_ext, y0, u), p.call(x_ext, y1, u), p.call(x_int, y1, u), -tt, c_cm, amb, 0.0)
		b.m.quad(p.call(x_int, y1, u), p.call(x_ext, y1, u), p.call(x_ext, y1, u + GIRON), p.call(x_int, y1, u + GIRON),
				Vector3.UP, C_MARCHE, amb, 0.0)
		b.m.quad(p.call(x_int, y_q, u), p.call(x_int, y_q, u + GIRON), p.call(x_int, y1, u + GIRON), p.call(x_int, y1, u),
				-xx, st["c_carrelage"], amb, 0.0)
	var montee := float(MARCHES) * HAUTEUR_MARCHE
	var pente := (tt * (float(MARCHES) * GIRON) + Vector3.UP * montee)
	var bx := pente.normalized()
	var bz := -xx
	var by := bz.cross(bx).normalized()
	if by.y < 0.0:
		by = -by
	var milieu := o + xx * (x_int + 0.06) + Vector3.UP * (y_q + montee * 0.5 + 0.9)
	b.m.boite_vue(Transform3D(Basis(bx, by, bz), milieu), Vector3(pente.length() * 0.5, 0.03, 0.03), C_MAIN, amb, 0.0)
	# Massif du palier haut et baie sombre (le palier s'enfonce sous la voûte).
	var u_haut := -u0
	var x_m := (x_int - 0.1 + a + 0.3) * 0.5
	var y_m := (y_q + 4.8) * 0.5
	var base := Basis(xx, Vector3.UP, -tt)
	b.m.boite_vue(Transform3D(base, o + xx * x_m + Vector3.UP * y_m + tt * (u_haut + 0.5)),
			Vector3((a + 0.3 - x_int + 0.1) * 0.5, (4.8 - y_q) * 0.5, 0.5), st["c_carrelage"], amb, 0.0)
	var pied := o + xx * ((x_int + x_ext) * 0.5) + Vector3.UP * (y_q + montee) + tt * (u_haut - 0.005)
	baie(b.m, Transform3D(Basis(xx, Vector3.UP, -tt), pied), 0.8, 1.3, st["c_debouche"], amb)
	_panneau_acces(b, tf, a, sg, texte, fond, u0 - 1.5 if d > 0.0 else -u0 + 1.5)
	_distributeur(b, pk_s - d * (-u0 + 3.0), a, sg, amb)


## Panneau suspendu de l'accès (texte du style), tourné vers le train qui arrive le long
## du quai sg ; `du` : décalage le long de la voie (m, vers les PK croissants).
static func _panneau_acces(b: Balayage, tf: Transform3D, a: float, sg: float, texte: String, fond: Color, du: float) -> void:
	var x := a - 2.6
	var p := tf.origin + tf.basis.x * (sg * x) + Vector3.UP * 3.0 - tf.basis.z * du
	Signaletique.suspendu(b.ctx.racine, b.m, p, tf.basis.z * sg, texte, 0.15, fond, Color(1, 1, 1), PlanLigne.AMB_STATION,
			y_voute(a, x))


## Automate de vente vert contre le mur (écran sombre faiblement lumineux).
static func _distributeur(b: Balayage, pk: float, a: float, sg: float, amb: float) -> void:
	var tf := b.repere(pk)
	var vers_quai := -tf.basis.x * sg
	var base := Basis(tf.basis.z * sg, Vector3.UP, vers_quai)
	var x := SectionStation.x_mur(a, 2.0) - 0.3
	var c := tf.origin + tf.basis.x * (sg * x) + Vector3.UP * (SectionStation.Y_QUAI + 0.85)
	b.m.boite_vue(Transform3D(base, c), Vector3(0.4, 0.85, 0.28), C_DISTRIB, amb, 0.0)
	b.m.panneau(Transform3D(base, c + vers_quai * 0.285 + Vector3.UP * 0.3), Vector2(0.22, 0.16), C_ECRAN, amb, 0.6)
