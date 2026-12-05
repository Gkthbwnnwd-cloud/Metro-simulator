extends "res://tests/test_case.gd"
## Vue de la cabine au point d'arrêt de chaque station souterraine, dans les deux sens :
## - aucune maille du décor à moins de ~1 m des yeux du conducteur (bug vu au départ de
##   Nation vers Denfert : la moitié gauche de l'écran était un aplat brun, le massif de
##   l'escalier de bout de quai collé à la vitre) ;
## - en arrivant à Nation, l'autre voie se voit au-delà du quai central.

const Aide := preload("res://tests/unit/aide_stations_l6.gd")
const DISTANCE_MIN := 1.0 # m entre les yeux du conducteur et tout décor
const RAYON := 4.0 # m : triangles examinés autour de la caméra
const CHAMP_MIN := 6.0 # m : champ central de la vitre dégagé au moins jusque-là


## Trajet sur toute la ligne dans le sens donné (+1 : Nation → Denfert-Rochereau).
func _trajet(plan: PlanLigne, sens: int) -> Trajet:
	var ids: Array = []
	for s in plan.ligne.stations:
		ids.append(str((s as Dictionary).get("id", "")))
	if sens < 0:
		ids.reverse()
	return Trajet.creer("vue_%d" % sens, {"nom": "vue", "sens": sens, "stations": ids}, plan.ligne, 75.4)


## Position des yeux du conducteur, tête arrêtée en r_tete (comme CameraCabine.placer, sans secousses).
func _yeux(t: Trajet, plan: PlanLigne, r_tete: float) -> Vector3:
	var p_av := t.transform(r_tete - CameraCabine.BOGIE_AV, plan.ecart(t.pk_de_r(r_tete - CameraCabine.BOGIE_AV))).origin
	var p_ar := t.transform(r_tete - CameraCabine.BOGIE_AR, plan.ecart(t.pk_de_r(r_tete - CameraCabine.BOGIE_AR))).origin
	var avant := (p_av - p_ar).normalized()
	var droite := avant.cross(Vector3.UP).normalized()
	var haut := droite.cross(avant).normalized()
	return p_av + avant * (CameraCabine.BOGIE_AV - CameraCabine.RECUL) - droite * CameraCabine.DECALAGE_GAUCHE \
			+ haut * CameraCabine.HAUTEUR


## Triangles (repère du monde) de toutes les mailles des morceaux qui couvrent [pk - 60, pk + 60].
func _triangles(plan: PlanLigne, pk: float, cache: Dictionary) -> Array:
	var liste: Array = []
	var mat := EclairageMonde.materiau()
	for k in range(floori((pk - 60.0) / 50.0), floori((pk + 60.0) / 50.0) + 1):
		if k < 0:
			continue
		if not cache.has(k):
			var tri: Array = []
			var n := ConstructeurMorceau.construire(plan, k, mat)
			_collecter(n, n.transform, tri)
			n.free()
			cache[k] = tri
		liste.append_array(cache[k])
	return liste


func _collecter(n: Node, tf: Transform3D, liste: Array) -> void:
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null and mi.visible:
		for s in mi.mesh.get_surface_count():
			var t := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = t[Mesh.ARRAY_INDEX] if t[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				for i in v.size():
					idx.append(i)
			var c: PackedColorArray = t[Mesh.ARRAY_COLOR] if t[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			for i in range(0, idx.size() - 2, 3):
				var col := c[idx[i]] if not c.is_empty() else Color.WHITE
				liste.append([tf * v[idx[i]], tf * v[idx[i + 1]], tf * v[idx[i + 2]], col, str(n.name)])
	for ch in n.get_children():
		var n3 := ch as Node3D
		_collecter(ch, tf * n3.transform if n3 != null else tf, liste)


static func _point_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	# Point du triangle le plus proche de p (Ericson, Real-Time Collision Detection).
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)


## Distance au décor le plus proche et description de ce décor.
func _plus_proche(p: Vector3, tris: Array) -> Array:
	var best := INF
	var quoi := ""
	for t in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		if minf(minf(a.x, b.x), c.x) > p.x + RAYON or maxf(maxf(a.x, b.x), c.x) < p.x - RAYON:
			continue
		if minf(minf(a.z, b.z), c.z) > p.z + RAYON or maxf(maxf(a.z, b.z), c.z) < p.z - RAYON:
			continue
		if minf(minf(a.y, b.y), c.y) > p.y + RAYON or maxf(maxf(a.y, b.y), c.y) < p.y - RAYON:
			continue
		var d := p.distance_to(_point_triangle(p, a, b, c))
		if d < best:
			best = d
			quoi = "%s couleur %s près de %s" % [t[4], str(t[3]), str(_point_triangle(p, a, b, c) - p)]
	return [best, quoi]


func test_rien_colle_aux_yeux_au_point_d_arret() -> void:
	var plan := Aide.plan()
	var cache := {}
	var vus := 0
	for sens in [1, -1]:
		var t := _trajet(plan, sens)
		for arret in t.arrets:
			var a: Dictionary = arret
			var r := float(a["r_repere"])
			var pk := t.pk_de_r(r)
			if plan.ligne.air_libre(pk) or plan.ligne.section(pk) != "tunnel":
				continue
			var yeux := _yeux(t, plan, r)
			var tris := _triangles(plan, pk, cache)
			var res := _plus_proche(yeux, tris)
			var champ := _champ(yeux, -t.transform(r).basis.z, tris)
			vus += 1
			if OS.has_environment("DEBUG_VUE"):
				print("%s sens %d : %.2f m (%s) ; champ %.1f m (%s)" % [a["nom"], sens, res[0], res[1], champ[0], champ[1]])
			verifier(float(res[0]) >= DISTANCE_MIN, "%s, sens %d : décor à %.2f m des yeux du conducteur (%s)" % [
					a["nom"], sens, res[0], res[1]])
			verifier(float(champ[0]) >= CHAMP_MIN, "%s, sens %d : vue bouchée à %.1f m devant la vitre (%s)" % [
					a["nom"], sens, champ[0], champ[1]])
	verifier(vus >= 14, "arrêts souterrains examinés : %d" % vus)


## Champ central de la vitre (±20° de côté, -3° à +10° en hauteur) : distance du premier décor
## touché par les rayons partis des yeux (la plus courte), et ce décor.
func _champ(yeux: Vector3, avant: Vector3, tris: Array) -> Array:
	var pire := INF
	var quoi := ""
	for lacet in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		for site in [-3.0, 3.0, 10.0]:
			var d := avant.rotated(Vector3.UP, deg_to_rad(float(lacet)))
			d = d.rotated(d.cross(Vector3.UP).normalized(), deg_to_rad(float(site)))
			var fin := yeux + d * 40.0
			var best := 40.0
			var ici := ""
			for tr in tris:
				var h: Variant = Geometry3D.segment_intersects_triangle(yeux, fin, tr[0], tr[1], tr[2])
				if h != null and yeux.distance_to(h) < best:
					best = yeux.distance_to(h)
					ici = "%s %s, rayon %d°/%d°" % [tr[4], str(tr[3]), lacet, site]
			if best < pire:
				pire = best
				quoi = ici
	return [pire, quoi]


func test_nation_autre_voie_visible_a_l_arrivee() -> void:
	var plan := Aide.plan()
	var t := _trajet(plan, -1)
	var arret: Dictionary = t.arrets[t.arrets.size() - 1]
	verifier_egal(str((arret["station"] as Dictionary).get("id", "")), "nation", "dernier arrêt du sens 2")
	var cache := {}
	# Quelques positions à l'approche, jusqu'à l'arrêt.
	for recul in [40.0, 20.0, 0.0]:
		var r: float = float(arret["r_repere"]) - float(recul)
		var pk := t.pk_de_r(r)
		var yeux := _yeux(t, plan, r)
		var tris := _triangles(plan, pk, cache)
		# Points au-dessus de l'autre voie (côté du quai), à 2,2 m au-dessus des pistes (au-dessus
		# des parapets des trémies, à hauteur des vitres d'une rame), devant.
		var cote := -1.0 if str(arret["cote"]) == "gauche" else 1.0
		var visibles := 0
		var essais := 0
		for devant in [4.0, 6.0, 10.0, 15.0, 20.0, 30.0]:
			var r2: float = r + float(devant)
			var pk2 := t.pk_de_r(r2)
			if not plan.en_station(pk2): # sous la voûte de la station (bouts au-delà des quais compris)
				continue
			var tf := t.transform(r2, plan.ecart(pk2))
			var autre := tf.origin + tf.basis.x * cote * (plan.ligne.entraxe + 2.0 * plan.ecart(pk2)) + Vector3.UP * 2.2
			essais += 1
			var bouche := false
			for tr in tris:
				var h: Variant = Geometry3D.segment_intersects_triangle(yeux, autre, tr[0], tr[1], tr[2])
				if h != null:
					if OS.has_environment("DEBUG_VUE"):
						print("  bouché à %.1f m par %s %s, h %.2f" % [yeux.distance_to(h), tr[4], str(tr[3]), (h as Vector3).y - tf.origin.y])
					bouche = true
					break
			if not bouche:
				visibles += 1
		if OS.has_environment("DEBUG_VUE"):
			print("Nation arrivée, %d m avant l'arrêt : autre voie visible %d / %d" % [recul, visibles, essais])
		verifier(essais == 0 or visibles * 2 >= essais,
				"Nation, %d m avant l'arrêt : autre voie visible en %d points sur %d" % [recul, visibles, essais])

