class_name AuditDecor
extends RefCounted
## Audit automatique du décor sur TOUTE la ligne (tests/unit/test_audit_*.gd) : construit
## tous les morceaux du trajet et les tuiles de l'extérieur le long de l'axe, puis les
## interroge par segments (TriangleMesh natif, rapide). Contrôles : AuditControles.
## Un « bloc » = la géométrie d'un morceau (ou d'une tuile, ou du décor lointain) :
## {nom, morceau (k ou -1), faces (3 sommets par face, repère du monde), couleurs (une par
## face), tm (TriangleMesh), aabb, exterieur (bool)}.

const CELLULE := 50.0 # grille d'accès aux blocs (m)

static var _cache := {}

var trajet: Trajet
var plan: PlanLigne
var ligne: LineData
var blocs: Array[Dictionary] = []
var _grille := {} # Vector2i → PackedInt32Array (indices de blocs)


## Audit (mis en cache) d'un trajet de la ligne 6 ; `exterieur` : avec les tuiles de la ville.
static func pour(id_trajet: String = "nation_denfert_rochereau", exterieur: bool = true) -> AuditDecor:
	var cle := "%s|%s" % [id_trajet, exterieur]
	if not _cache.has(cle):
		var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
		var l := LineData.charger("res://data/lines/%s.json" % str(defs[id_trajet]["ligne"]))
		var a := AuditDecor.new()
		a._construire(Trajet.creer(id_trajet, defs[id_trajet], l, 75.4), exterieur)
		_cache[cle] = a
	return _cache[cle]


## Vide le cache (après une modification du décor dans un test).
static func oublier() -> void:
	_cache.clear()


func _construire(p_trajet: Trajet, exterieur: bool) -> void:
	trajet = p_trajet
	plan = PlanLigne.new(trajet)
	ligne = plan.ligne
	var mat := EclairageMonde.materiau()
	for k in range(floori(plan.pk_min / ConstructeurMorceau.TAILLE), floori((plan.pk_max - 0.001) / ConstructeurMorceau.TAILLE) + 1):
		var n := ConstructeurMorceau.construire(plan, k, mat)
		_ajouter_noeud(n, "morceau %d" % k, k, false)
		n.free()
	if exterieur:
		_construire_exterieur(mat)


func _construire_exterieur(mat: Material) -> void:
	var d := DonneesExterieur.pour(ligne)
	if d == null:
		return
	var cles := {}
	var pk := plan.pk_min
	while pk <= plan.pk_max:
		var p := ligne.position_axe(pk)
		var dr := ligne.droite(pk)
		for lat in [-40.0, 0.0, 40.0]:
			var q: Vector3 = p + dr * float(lat)
			var c := DonneesExterieur.cle(q.x, q.z)
			if d.tuiles.has(c):
				cles[c] = true
		pk += 25.0
	for c in cles:
		var t := TuileExterieur.new(d, c, mat)
		while not t.etape(1000000000):
			pass
		_ajouter_noeud(t.noeud, "tuile %s" % str(c), -1, true)
		t.noeud.free()
	var loin := LointainExterieur.construire(d, mat)
	_ajouter_noeud(loin, "lointain", -1, true)
	loin.free()


## Ajoute toutes les surfaces (MeshInstance3D, MultiMeshInstance3D) d'un nœud et de ses enfants.
func _ajouter_noeud(n: Node3D, nom: String, k: int, ext: bool) -> void:
	var faces := PackedVector3Array()
	var couleurs := PackedColorArray()
	_collecter(n, Transform3D.IDENTITY, faces, couleurs)
	ajouter_faces(nom, k, faces, couleurs, ext)


## Ajoute un maillage (tests : objet volontairement mal placé). Retirer avec retirer_depuis.
func ajouter_maillage(nom: String, m: MaillageMonde, ext: bool = false) -> void:
	var faces := PackedVector3Array()
	var couleurs := PackedColorArray()
	for i in range(0, m.indices.size() - 2, 3):
		for j in 3:
			faces.append(m.sommets[m.indices[i + j]])
		couleurs.append(Color(1, 0, 0, 0))
	ajouter_faces(nom, -1, faces, couleurs, ext)


## Retire les blocs ajoutés après le n-ième (et leurs entrées de grille).
func retirer_depuis(n: int) -> void:
	blocs.resize(n)
	for c in _grille:
		var l: PackedInt32Array = _grille[c]
		var garde := PackedInt32Array()
		for i in l:
			if i < n:
				garde.append(i)
		_grille[c] = garde


func ajouter_faces(nom: String, k: int, faces: PackedVector3Array, couleurs: PackedColorArray, ext: bool) -> void:
	if faces.is_empty():
		return
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	var boite := AABB(faces[0], Vector3.ZERO)
	for v in faces:
		boite = boite.expand(v)
	var i := blocs.size()
	blocs.append({"nom": nom, "morceau": k, "faces": faces, "couleurs": couleurs, "tm": tm, "aabb": boite, "exterieur": ext})
	for cx in range(floori(boite.position.x / CELLULE), floori(boite.end.x / CELLULE) + 1):
		for cz in range(floori(boite.position.z / CELLULE), floori(boite.end.z / CELLULE) + 1):
			var c := Vector2i(cx, cz)
			if not _grille.has(c):
				_grille[c] = PackedInt32Array()
			var l: PackedInt32Array = _grille[c]
			l.append(i)
			_grille[c] = l


func _collecter(n: Node, parent: Transform3D, faces: PackedVector3Array, couleurs: PackedColorArray) -> void:
	var tf := parent
	if n is Node3D:
		tf = parent * (n as Node3D).transform
	if n is GeometryInstance3D and n.name == "Halos":
		return # halos des feux : quads additifs tournés vers la caméra, pas de la matière
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		_faces_mesh((n as MeshInstance3D).mesh, [tf], faces, couleurs)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		var mm := (n as MultiMeshInstance3D).multimesh
		var tfs := []
		for i in mm.instance_count:
			tfs.append(tf * mm.get_instance_transform(i))
		_faces_mesh(mm.mesh, tfs, faces, couleurs)
	for e in n.get_children():
		_collecter(e, tf, faces, couleurs)


static func _faces_mesh(mesh: Mesh, tfs: Array, faces: PackedVector3Array, couleurs: PackedColorArray) -> void:
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in v.size():
				idx.append(i)
		for t in tfs:
			var tf: Transform3D = t
			for i in range(0, idx.size() - 2, 3):
				faces.append(tf * v[idx[i]])
				faces.append(tf * v[idx[i + 1]])
				faces.append(tf * v[idx[i + 2]])
				couleurs.append(c[idx[i]] if not c.is_empty() else Color(1, 1, 1, 0))


## Blocs dont la boîte touche le segment p → q (grille de 50 m).
func blocs_segment(p: Vector3, q: Vector3) -> PackedInt32Array:
	var vus := {}
	var res := PackedInt32Array()
	# Échantillons serrés et marge autour : un segment qui coupe le coin d'une cellule la voit.
	var n := maxi(1, ceili(Vector2(q.x - p.x, q.z - p.z).length() / (CELLULE * 0.25)))
	for s in n + 1:
		var m := p.lerp(q, float(s) / float(n))
		for dx in [-1.0, 1.0]:
			for dz in [-1.0, 1.0]:
				var c := Vector2i(floori((m.x + dx) / CELLULE), floori((m.z + dz) / CELLULE))
				for i in _grille.get(c, PackedInt32Array()):
					if not vus.has(i):
						vus[i] = true
						res.append(i)
	return res


## Premier obstacle sur le segment p → q : {} ou {position, distance, bloc, face, couleur, nom,
## exterieur}. `ignorer` : indices de blocs à ignorer.
func toucher(p: Vector3, q: Vector3, ignorer: Array = []) -> Dictionary:
	var meilleur := {}
	var d_min := INF
	for i in blocs_segment(p, q):
		if i in ignorer:
			continue
		var b: Dictionary = blocs[i]
		var boite: AABB = b["aabb"]
		if not boite.grow(0.05).intersects_segment(p, q):
			continue
		var r: Dictionary = (b["tm"] as TriangleMesh).intersect_segment(p, q)
		if r.is_empty():
			continue
		var d := p.distance_to(r["position"])
		if d < d_min:
			d_min = d
			var f: int = r["face_index"]
			meilleur = {"position": r["position"], "distance": d, "bloc": i, "face": f,
				"couleur": (b["couleurs"] as PackedColorArray)[f], "nom": b["nom"], "exterieur": b["exterieur"]}
	return meilleur


## Point du repère local d'un PK : x = droite, y = haut (au-dessus du niveau des pistes).
func point(pk: float, x: float, y: float) -> Vector3:
	return ligne.position_axe(pk) + ligne.droite(pk) * x + Vector3.UP * y


## Abscisse de l'axe de la voie sg (+1 voie 1, -1 voie 2) au PK (quais centraux compris).
func x_voie(pk: float, sg: float) -> float:
	return sg * (ligne.entraxe * 0.5 + plan.ecart(pk))


## Position des yeux du conducteur (CameraCabine.placer, sans secousses) pour la tête en r,
## et le point de l'axe de la voie à la même hauteur (l'intérieur sûr du gabarit).
func camera(t: Trajet, r: float) -> Array:
	var p_av := t.transform(r - CameraCabine.BOGIE_AV, plan.ecart(t.pk_de_r(r - CameraCabine.BOGIE_AV))).origin
	var p_ar := t.transform(r - CameraCabine.BOGIE_AR, plan.ecart(t.pk_de_r(r - CameraCabine.BOGIE_AR))).origin
	var avant := (p_av - p_ar).normalized()
	var droite := avant.cross(Vector3.UP).normalized()
	var haut := droite.cross(avant).normalized()
	var base := p_av + avant * (CameraCabine.BOGIE_AV - CameraCabine.RECUL) + haut * CameraCabine.HAUTEUR
	return [base - droite * CameraCabine.DECALAGE_GAUCHE, base, avant]


## Libellé lisible d'une couleur de face (pour les messages).
static func decrire(c: Color) -> String:
	return "couleur (%.2f, %.2f, %.2f) matériau %.3f" % [c.r, c.g, c.b, c.a]
