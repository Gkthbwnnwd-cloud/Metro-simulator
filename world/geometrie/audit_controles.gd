class_name AuditControles
extends RefCounted
## Contrôles du décor sur toute la ligne, à partir d'un AuditDecor. Chaque contrôle renvoie
## la liste des défauts (texte lisible, PK compris), regroupés par tronçon continu.

const GABARIT_DEMI := 1.2 # MP89 : 2,45 m de large
const GABARIT_BAS := 0.4 # au-dessus des pistes (barres de guidage : 0,18 m)
const GABARIT_HAUT := 3.4
const Y_NEZ_QUAI := 1.0 # m : haut du nez de quai (plancher des rames)
const BOUT_LIGNE := 12.0 # heurtoirs et murs de fond : permis dans le gabarit

## Vrai : les stations souterraines (voûte, quais, mobilier : agent Stations) sont laissées
## de côté ; faux pour tout auditer.
static var hors_stations := true


## Vrai si pk est dans la zone d'une station souterraine (voûte de station).
static func souterraine(a: AuditDecor, pk: float) -> bool:
	var z := a.plan.zone_a(pk)
	return not z.is_empty() and not bool(z["air_libre"])


## Rien dans le gabarit du train (rectangle autour de l'axe de chaque voie), tous les 0,5 m.
static func gabarit(a: AuditDecor, pas: float = 0.5, pk_a: float = -INF, pk_b: float = INF) -> Array[String]:
	var defauts := []
	var fin := minf(a.ligne.longueur() - BOUT_LIGNE, pk_b)
	var pk := maxf(maxf(a.plan.pk_min, BOUT_LIGNE), pk_a)
	var hw := GABARIT_DEMI
	while pk < minf(a.plan.pk_max, fin):
		if hors_stations and souterraine(a, pk):
			pk += pas
			continue
		var en_zone := not a.plan.zone_a(pk).is_empty()
		for s in [-1.0, 1.0]:
			var sg: float = s
			var xv := a.x_voie(pk, sg)
			var xv2 := a.x_voie(pk + pas, sg)
			var segs := []
			for y in [0.45, 0.9, 1.5, 2.2, 2.9, 3.4]:
				segs.append([a.point(pk, xv - hw, y), a.point(pk, xv + hw, y)])
			for dx in [-hw, -0.6, 0.0, 0.6, hw]:
				segs.append([a.point(pk, xv + dx, GABARIT_BAS), a.point(pk, xv + dx, GABARIT_HAUT)])
			for dx in [-hw, 0.0, hw]:
				for y in [0.45, 1.5, 2.5, 3.4]:
					segs.append([a.point(pk, xv + dx, y), a.point(pk + pas, xv2 + dx, y)])
			for sgm in segs:
				var r := a.toucher(sgm[0], sgm[1])
				if not r.is_empty():
					var lp: Vector3 = r["position"] - a.ligne.position_axe(pk)
					var lx := lp.dot(a.ligne.droite(pk))
					# Nez de quai à hauteur du plancher, au ras du gabarit : normal en station.
					if en_zone and lp.y <= Y_NEZ_QUAI and absf(lx - xv) >= hw - 0.06:
						continue
					defauts.append([pk, "voie %d : %s, %s en x %.2f y %.2f" % [1 if sg > 0 else 2, r["nom"],
							AuditDecor.decrire(r["couleur"]), lx, lp.y]])
					break
		pk += pas
	return regrouper(defauts, "dans le gabarit du train")


## Caméra de cabine jamais dans une paroi : rien entre l'axe de la voie et les yeux, rien à
## moins de 0,4 m autour, ni à moins de 4 m droit devant. `pas` en m de trajet.
static func camera(a: AuditDecor, t: Trajet, pas: float = 1.0) -> Array[String]:
	var defauts := []
	var r := 0.0
	while r <= t.r_fin():
		var c: Array = a.camera(t, r)
		var oeil: Vector3 = c[0]
		var axe: Vector3 = c[1]
		var avant: Vector3 = c[2]
		var pk := t.pk_de_r(r - CameraCabine.RECUL)
		var dr := avant.cross(Vector3.UP).normalized()
		var tests := [[axe, oeil, "entre l'axe et les yeux"], [oeil, oeil + avant * 4.0, "droit devant (4 m)"]]
		for d in [dr, -dr, Vector3.UP, Vector3.DOWN * 0.5]:
			tests.append([oeil, oeil + (d as Vector3) * 0.4, "à moins de 0,4 m"])
		for tst in tests:
			var h := a.toucher(tst[0], tst[1])
			if not h.is_empty():
				if not (hors_stations and souterraine(a, pk)):
					defauts.append([pk, "%s (%s) : %s, %s" % [t.id, tst[2], h["nom"],
							AuditDecor.decrire(h["couleur"])]])
				break
		r += pas
	return regrouper(defauts, "caméra dans une paroi")


## Trous : en tunnel, tout rayon (hors axe de la voie) partant du milieu d'une voie touche une
## paroi à moins de 40 m, et jamais une maille de l'extérieur (sol, herbe, immeuble) ;
## à l'air libre, les rayons vers le bas touchent quelque chose à moins de 60 m.
static func trous(a: AuditDecor, pas: float = 2.0, pk_a: float = -INF, pk_b: float = INF) -> Array[String]:
	var defauts := []
	var pk := maxf(a.plan.pk_min + 1.0, pk_a)
	while pk < minf(a.plan.pk_max - 1.0, pk_b):
		var tunnel := not a.ligne.air_libre(pk)
		var dr := a.ligne.droite(pk)
		var tg := a.ligne.tangente(pk)
		if hors_stations and souterraine(a, pk):
			pk += pas
			continue
		for s in [-1.0, 1.0]:
			var sg: float = s
			var o := a.point(pk, a.x_voie(pk, sg), 2.0)
			for lacet in [-150.0, -110.0, -70.0, -30.0, 30.0, 70.0, 110.0, 150.0]:
				for tangage in ([-40.0, 0.0, 40.0, 75.0] if tunnel else [-35.0, -70.0]):
					var la := deg_to_rad(lacet)
					var ta := deg_to_rad(tangage)
					var d: Vector3 = (tg * cos(la) + dr * sin(la)) * cos(ta) + Vector3.UP * sin(ta)
					var longueur := 40.0 if tunnel else 60.0
					var h := a.toucher(o, o + d * longueur)
					if h.is_empty():
						# Rayon pile sur une arête entre deux morceaux : on le décale d'un cheveu.
						h = a.toucher(o, o + (d + Vector3(0.003, 0.002, -0.003)).normalized() * longueur)
					if not h.is_empty() and bool(h["exterieur"]):
						if a.ligne.air_libre(pk_proche(a, h["position"], pk)):
							h = {"exterieur": false} # vu à travers la tête de tunnel : normal
					var quoi := ""
					if h.is_empty() and not (tunnel and _sort_au_jour(a, o, d, longueur, pk)) \
							and not _sort_par_le_bout(a, o, d, longueur, pk):
						quoi = "rien sur %d m (lacet %d°, tangage %d°)" % [int(longueur), int(lacet), int(tangage)]
					elif not h.is_empty() and tunnel and bool(h["exterieur"]):
						quoi = "extérieur dans le tunnel : %s, %s" % [h["nom"], AuditDecor.decrire(h["couleur"])]
					if quoi != "":
						defauts.append([pk, "voie %d : %s" % [1 if sg > 0 else 2, quoi]])
						break
				if not defauts.is_empty() and float(defauts[-1][0]) == pk:
					break
		pk += pas
	return regrouper(defauts, "trou ou intrusion")


## Vrai si le rayon quitte la ligne par un de ses bouts (boucle de Nation : les voies
## continuent dans le noir, le tunnel n'y est pas fermé ; ailleurs un mur de fond l'arrête).
static func _sort_par_le_bout(a: AuditDecor, o: Vector3, d: Vector3, longueur: float, pk0: float) -> bool:
	var pk := pk0
	var k := 0.5
	while k <= longueur:
		pk = pk_proche(a, o + d * k, pk)
		if pk <= a.plan.pk_min + 0.3 or pk >= a.plan.pk_max - 0.3:
			return true
		k += 0.5
	return false


## Vrai si le rayon sort à l'air libre par une tête de tunnel (au-dessus des pistes, sur une
## section à ciel ouvert) : il voit le ciel, comme en vrai.
static func _sort_au_jour(a: AuditDecor, o: Vector3, d: Vector3, longueur: float, pk0: float) -> bool:
	var pk := pk0
	var k := 0.5
	while k <= longueur:
		var q := o + d * k
		pk = pk_proche(a, q, pk)
		if a.ligne.air_libre(pk) and q.y - a.ligne.position_axe(pk).y > -0.3:
			return true
		k += 0.5
	return false


## Herbe (teinte verte) dans un morceau en tunnel (hors feux émissifs).
static func herbe_tunnel(a: AuditDecor) -> Array[String]:
	var defauts := []
	for b in a.blocs:
		if bool(b["exterieur"]):
			continue
		var f: PackedVector3Array = b["faces"]
		var c: PackedColorArray = b["couleurs"]
		for i in c.size():
			var col := c[i]
			if col.a > 0.97 or not (col.g > col.r + 0.04 and col.g > col.b + 0.04):
				continue
			var centre := (f[i * 3] + f[i * 3 + 1] + f[i * 3 + 2]) / 3.0
			var pk := pk_proche(a, centre, float(b["morceau"]) * ConstructeurMorceau.TAILLE + 25.0)
			if not a.ligne.air_libre(pk - 0.5) and not a.ligne.air_libre(pk + 0.5) and a.plan.zone_a(pk).is_empty():
				defauts.append([pk, "%s : %s" % [b["nom"], AuditDecor.decrire(col)]])
	return regrouper(defauts, "herbe dans un tunnel")


## PK le plus proche d'un point (projection sur l'axe, quelques itérations).
static func pk_proche(a: AuditDecor, p: Vector3, depart: float) -> float:
	var pk := depart
	for i in 4:
		var t := a.ligne.tangente(pk)
		pk = clampf(pk + (p - a.ligne.position_axe(pk)).dot(t), 0.0, a.ligne.longueur())
	return pk


## Regroupe [pk, texte] en tronçons continus (écart ≤ 3 m) : « PK a–b : texte (n cas) ».
static func regrouper(defauts: Array, titre: String) -> Array[String]:
	var res: Array[String] = []
	defauts.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var i := 0
	while i < defauts.size():
		var a0: float = defauts[i][0]
		var j := i
		while j + 1 < defauts.size() and float(defauts[j + 1][0]) - float(defauts[j][0]) <= 3.0:
			j += 1
		var textes := []
		for k in range(i, j + 1):
			if not str(defauts[k][1]) in textes and textes.size() < 3:
				textes.append(str(defauts[k][1]))
		res.append("%s : PK %.1f–%.1f : %s (%d cas)" % [titre, a0, float(defauts[j][0]), " | ".join(textes), j - i + 1])
		i = j + 1
	return res


## Objets flottants : chaque objet d'un morceau (faces reliées par des sommets communs) doit
## toucher autre chose (sol, mur, voûte, autre objet) à moins de `tol` m, ou le traverser.
static func flottants(a: AuditDecor, tol: float = 0.08, depuis: int = 0) -> Array[String]:
	var defauts := []
	for ib in range(depuis, a.blocs.size()):
		var b: Dictionary = a.blocs[ib]
		if bool(b["exterieur"]):
			continue
		var f: PackedVector3Array = b["faces"]
		var comp := composantes(f)
		var groupes := {}
		for i in comp.size():
			if not groupes.has(comp[i]):
				groupes[comp[i]] = PackedInt32Array()
			var l: PackedInt32Array = groupes[comp[i]]
			l.append(i)
			groupes[comp[i]] = l
		for g in groupes.values():
			var faces: PackedInt32Array = g
			if not _appuye(a, ib, f, comp, faces, tol):
				var c := Vector3.ZERO
				for i in faces:
					c += f[i * 3]
				c /= float(faces.size())
				var pk := pk_proche(a, c, float(b["morceau"]) * ConstructeurMorceau.TAILLE + 25.0)
				var x := (c - a.ligne.position_axe(pk)).dot(a.ligne.droite(pk))
				var y := c.y - a.ligne.position_axe(pk).y
				if not (hors_stations and souterraine(a, pk)):
					defauts.append([pk, "objet de %d faces en x %.2f y %.2f, %s" % [faces.size(), x, y,
							AuditDecor.decrire((b["couleurs"] as PackedColorArray)[faces[0]])]])
	return regrouper(defauts, "objet flottant")


## Numéro de composante (faces reliées par un sommet commun, au mm près) de chaque face.
static func composantes(f: PackedVector3Array) -> PackedInt32Array:
	var n := f.size() / 3
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	var vus := {}
	for i in f.size():
		var v := f[i]
		var cle := Vector3i(roundi(v.x * 500.0), roundi(v.y * 500.0), roundi(v.z * 500.0))
		var face := i / 3
		if vus.has(cle):
			var ra := _racine(parent, face)
			var rb := _racine(parent, int(vus[cle]))
			if ra != rb:
				parent[ra] = rb
		else:
			vus[cle] = face
	for i in n:
		parent[i] = _racine(parent, i)
	return parent


static func _racine(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _appuye(a: AuditDecor, ib: int, f: PackedVector3Array, comp: PackedInt32Array, faces: PackedInt32Array,
		tol: float) -> bool:
	var c := Vector3.ZERO
	var pts := PackedVector3Array()
	for i in faces:
		for k in 3:
			pts.append(f[i * 3 + k])
			c += f[i * 3 + k]
	c /= float(pts.size())
	var moi := comp[faces[0]]
	var pk := pk_proche(a, c, 0.0 if a.blocs[ib]["morceau"] < 0 else float(a.blocs[ib]["morceau"]) * 50.0 + 25.0)
	var dr := a.ligne.droite(pk)
	var tg := dr.cross(Vector3.UP)
	var dirs: Array[Vector3] = [Vector3.DOWN, dr, -dr, tg, -tg, Vector3.UP]
	# Sommets extrêmes dans chaque direction, puis quelques autres répartis.
	var choix := PackedVector3Array()
	for d in dirs:
		var meilleur := pts[0]
		for p in pts:
			if p.dot(d) > meilleur.dot(d):
				meilleur = p
		choix.append(meilleur)
	var pas := maxi(1, pts.size() / 8)
	for i in range(0, pts.size(), pas):
		choix.append(pts[i])
	# Axes de la boîte englobante (une potence qui entre dans une lanterne) ; objet enterré
	# (massif de fondation sous le sol de la ville) : rien à voir, donc rien qui flotte.
	var boite := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		boite = boite.expand(p)
	var bc := boite.get_center()
	var e := boite.size * 0.55
	for ax in [Vector3(e.x, 0, 0), Vector3(0, e.y, 0), Vector3(0, 0, e.z)]:
		if _touche_autre(a, ib, comp, moi, bc - ax, bc + ax):
			return true
	# Objet enfermé dans un autre (ampoule dans son abat-jour).
	var enferme := true
	for d in [dr, -dr, tg, -tg]:
		if not _touche_autre(a, ib, comp, moi, bc, bc + d * 0.6):
			enferme = false
			break
	if enferme:
		return true
	var bas_haut := Vector3(bc.x, boite.end.y + 0.01, bc.z)
	for _i in 6:
		var dessus := a.toucher(bas_haut, Vector3(bc.x, boite.end.y + 3.0, bc.z))
		if dessus.is_empty():
			break
		if bool(dessus["exterieur"]):
			return true
		bas_haut = dessus["position"] + Vector3.UP * 0.003
	# Milieux de faces (un objet accroché par le milieu d'une face : lanterne sous sa potence).
	var pas_f := maxi(1, faces.size() / 12)
	for k in range(0, faces.size(), pas_f):
		var i := faces[k]
		var m := (f[i * 3] + f[i * 3 + 1] + f[i * 3 + 2]) / 3.0
		if _touche_autre(a, ib, comp, moi, m, c) or _touche_autre(a, ib, comp, moi, m + (m - c).normalized() * 0.03, c):
			return true
		var n := (f[i * 3 + 1] - f[i * 3]).cross(f[i * 3 + 2] - f[i * 3]).normalized()
		for sens in [1.0, -1.0]:
			var dn: Vector3 = n * float(sens)
			if _touche_autre(a, ib, comp, moi, m + dn * 0.002, m + dn * tol):
				return true
	for v in choix:
		var o := v - c
		o = o.normalized() * 0.006 if o.length() > 0.001 else Vector3.ZERO
		# Objet traversé par une autre surface (pied enfoncé dans le sol, console dans le mur).
		if _touche_autre(a, ib, comp, moi, c, v + o * 0.5):
			return true
		for d in dirs:
			var s := v + o
			if _touche_autre(a, ib, comp, moi, s - d * 0.01, s + d * tol):
				return true
	return false


static func _touche_autre(a: AuditDecor, ib: int, comp: PackedInt32Array, moi: int, p: Vector3, q: Vector3) -> bool:
	var h := a.toucher(p, q)
	if h.is_empty():
		return false
	if int(h["bloc"]) != ib:
		return true
	if comp[int(h["face"])] != moi:
		return true
	# Touché soi-même : on regarde encore au-delà (une fois).
	var p2: Vector3 = h["position"] + (q - p).normalized() * 0.002
	if p2.distance_to(p) >= p.distance_to(q):
		return false
	var h2 := a.toucher(p2, q)
	return not h2.is_empty() and (int(h2["bloc"]) != ib or comp[int(h2["face"])] != moi)


## Z-fighting : deux faces d'un même morceau, parallèles, à moins de `ecart` m l'une de
## l'autre, qui se recouvrent, de couleurs (ou matériaux) différentes.
static func z_fighting(a: AuditDecor, ecart: float = 0.004) -> Array[String]:
	var defauts := []
	for b in a.blocs:
		if bool(b["exterieur"]):
			continue
		var f: PackedVector3Array = b["faces"]
		var col: PackedColorArray = b["couleurs"]
		var seaux := {}
		var normales := PackedVector3Array()
		var dists := PackedFloat32Array()
		for i in col.size():
			var n := (f[i * 3 + 1] - f[i * 3]).cross(f[i * 3 + 2] - f[i * 3])
			if n.length() < 1e-5:
				normales.append(Vector3.ZERO)
				dists.append(0.0)
				continue
			n = n.normalized()
			if n.x < -0.001 or (absf(n.x) <= 0.001 and (n.y < -0.001 or (absf(n.y) <= 0.001 and n.z < 0.0))):
				n = -n
			normales.append(n)
			dists.append(n.dot(f[i * 3]))
			var cle := Vector4i(roundi(n.x * 30.0), roundi(n.y * 30.0), roundi(n.z * 30.0), floori(dists[i] / ecart))
			if not seaux.has(cle):
				seaux[cle] = PackedInt32Array()
			var l: PackedInt32Array = seaux[cle]
			l.append(i)
			seaux[cle] = l
		for cle in seaux:
			var l: PackedInt32Array = seaux[cle]
			var k2: Vector4i = cle
			var voisins: PackedInt32Array = seaux.get(Vector4i(k2.x, k2.y, k2.z, k2.w + 1), PackedInt32Array())
			var tous := l + voisins
			for x in l.size():
				var i := l[x]
				for y in range(x + 1, tous.size()):
					var j := tous[y]
					if _meme_aspect(col[i], col[j]) or normales[i].dot(normales[j]) < 0.9995:
						continue
					if absf(dists[i] - dists[j]) >= ecart:
						continue
					if _recouvrement(f, i, j, normales[i]) > 0.002:
						var c := (f[i * 3] + f[i * 3 + 1] + f[i * 3 + 2]) / 3.0
						var pk := pk_proche(a, c, float(b["morceau"]) * 50.0 + 25.0)
						if not (hors_stations and souterraine(a, pk)):
							defauts.append([pk, "%s / %s à %.1f mm" % [AuditDecor.decrire(col[i]),
									AuditDecor.decrire(col[j]), absf(dists[i] - dists[j]) * 1000.0]])
	return regrouper(defauts, "z-fighting")


static func _meme_aspect(c1: Color, c2: Color) -> bool:
	return absf(c1.a - c2.a) < 0.01 and absf(c1.r - c2.r) < 0.05 and absf(c1.g - c2.g) < 0.05 and absf(c1.b - c2.b) < 0.05


## Aire (m²) du recouvrement de deux triangles coplanaires (projetés sur leur plan).
static func _recouvrement(f: PackedVector3Array, i: int, j: int, n: Vector3) -> float:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var o := f[i * 3]
	var t1 := PackedVector2Array()
	var t2 := PackedVector2Array()
	for k in 3:
		t1.append(Vector2((f[i * 3 + k] - o).dot(u), (f[i * 3 + k] - o).dot(v)))
		t2.append(Vector2((f[j * 3 + k] - o).dot(u), (f[j * 3 + k] - o).dot(v)))
	var aire := 0.0
	for p in Geometry2D.intersect_polygons(t1, t2):
		var poly: PackedVector2Array = p
		var s := 0.0
		for k in poly.size():
			s += poly[k].cross(poly[(k + 1) % poly.size()])
		aire += absf(s) * 0.5
	return aire
