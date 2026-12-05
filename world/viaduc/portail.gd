class_name Portail
extends RefCounted
## Tête de tunnel (portail) entre une section souterraine et l'air libre : mur de pierre
## percé au profil du tunnel (même nombre de points que SectionTunnel.profil()), bandeau
## et chaperon en saillie, au moins aussi haut que le sol au-dessus.

const DEMI_LARGEUR := 5.2
const C_PORTAIL := Color(0.66, 0.63, 0.57, 0.125) # MACONNERIE
const C_BANDEAU := Color(0.8, 0.77, 0.7, 0.125)


## Portails de la ligne dont le PK tombe dans [a, b[ (appelé par ConstructeurMorceau).
static func construire(ctx: ContexteMorceau, plan: PlanLigne, a: float, b: float) -> void:
	for p in plan.portails:
		var pk: float = float(p["pk"])
		if pk < a or pk >= b:
			continue
		var ligne := plan.ligne
		var tf := Balayage.repere_de(ligne, ctx.origine, pk)
		var vers_ext: float = float(p["vers_ext"])
		var normale := -tf.basis.z * vers_ext # repère : +z vers les PK décroissants
		var cote_ext := pk + vers_ext * 1.0
		var sol := ligne.sol(cote_ext) - ligne.position_axe(cote_ext).y
		var haut := maxf(sol + 0.3, SectionTunnel.H_CLE + 1.3)
		var amb := plan.ambiance(cote_ext)
		# Station à l'air libre collée à la tête (Saint-Jacques) : le mur couvre toute la
		# largeur des quais, sinon on voit le ciel entre la station et le portail.
		var demi := DEMI_LARGEUR
		var z := plan.zone_a(cote_ext)
		if not z.is_empty() and bool(z["air_libre"]):
			demi = maxf(demi, SectionStation.demi_largeur(z, ligne.entraxe) + 0.3)
		_mur(ctx.m, tf, SectionTunnel.profil(), haut, normale, amb, demi)
		# Bandeau (au-dessus de la voûte) et chaperon en saillie sur toute la largeur.
		var face := tf.origin + normale * 0.15
		var base := Basis(tf.basis.x, Vector3.UP, normale)
		ctx.m.boite(Transform3D(base, face + Vector3.UP * (SectionTunnel.H_CLE + 0.45)),
				Vector3(2.2, 0.25, 0.15), C_BANDEAU, amb, 0.0)
		ctx.m.boite(Transform3D(base, face + Vector3.UP * (haut - 0.03)),
				Vector3(demi + 0.2, 0.12, 0.3), C_BANDEAU, amb, 0.0)


## Anneau plan entre le rectangle du portail et le profil intérieur du tunnel : chaque
## point du profil est relié à sa projection depuis le centre sur le bord du rectangle.
static func _mur(m: MaillageMonde, tf: Transform3D, inte: PackedVector2Array, haut: float,
		normale: Vector3, amb: float, demi: float = DEMI_LARGEUR) -> void:
	var centre := Vector2(0.0, 1.6)
	var ext := PackedVector2Array()
	for v in inte:
		ext.append(_sur_rectangle(centre, v, haut, demi))
	var n := inte.size()
	# Les pieds du profil sont sur le sol : on les ramène aux bords du portail.
	ext[0] = Vector2(-demi, SectionTunnel.Y_SOL)
	ext[n - 1] = Vector2(demi, SectionTunnel.Y_SOL)
	for j in n - 1:
		_tri(m, tf, normale, amb, [inte[j], inte[j + 1], ext[j + 1]])
		_tri(m, tf, normale, amb, [inte[j], ext[j + 1], ext[j]])
		# Passage d'un côté au haut du rectangle : le coin reste à remplir.
		var sur_cote := absf(absf(ext[j].x) - demi) < 0.01 and ext[j].y < haut - 0.01
		var sur_haut := absf(ext[j + 1].y - haut) < 0.01
		var cote2 := absf(absf(ext[j + 1].x) - demi) < 0.01 and ext[j + 1].y < haut - 0.01
		var haut1 := absf(ext[j].y - haut) < 0.01
		if (sur_cote and sur_haut) or (haut1 and cote2):
			var xs := ext[j].x if sur_cote else ext[j + 1].x
			_tri(m, tf, normale, amb, [ext[j], ext[j + 1], Vector2(signf(xs) * demi, haut)])


static func _tri(m: MaillageMonde, tf: Transform3D, normale: Vector3, amb: float, pts: Array) -> void:
	var i0 := m.sommets.size()
	for v in pts:
		var v2: Vector2 = v
		m.sommet(tf.origin + tf.basis.x * v2.x + Vector3.UP * v2.y + normale * 0.02, normale,
				C_PORTAIL, v2, amb, 0.0)
	m.indices.append_array(PackedInt32Array([i0, i0 + 1, i0 + 2]))


## Projection de p depuis c sur le bord du rectangle [-L, L] × [Y_SOL, haut].
static func _sur_rectangle(c: Vector2, p: Vector2, haut: float, demi: float = DEMI_LARGEUR) -> Vector2:
	var d := p - c
	if d.length() < 0.001:
		return Vector2(0.0, haut)
	var t := INF
	if absf(d.x) > 0.0001:
		t = minf(t, (demi * signf(d.x)) / d.x)
	if d.y > 0.0001:
		t = minf(t, (haut - c.y) / d.y)
	elif d.y < -0.0001:
		t = minf(t, (SectionTunnel.Y_SOL - c.y) / d.y)
	return c + d * t
