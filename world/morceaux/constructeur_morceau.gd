class_name ConstructeurMorceau
extends RefCounted
## Construit un morceau de 50 m du monde : un seul maillage (une surface, matériau
## partagé), les textes Label3D, un petit maillage de halos (feux), un nœud « Formes »
## masquable (pictogrammes des signaux) et les voyageurs (MultiMesh).

const TAILLE := 50.0
## Les coordonnées u des textures repartent d'un multiple de 18 m à chaque morceau
## (multiple commun des échelles de texture) : u reste petit, pas d'à-coups loin du départ.
const PERIODE_U := 18.0


## Morceau n° k : PK [k × 50, (k + 1) × 50] borné à la ligne. Renvoie un Node3D
## (méta « sommets », « triangles », « carrelage », « signaux », « voyageurs »).
static func construire(plan: PlanLigne, k: int, materiau: Material, formes_visibles: bool = true) -> Node3D:
	var ligne := plan.ligne
	var longueur := ligne.longueur()
	var a := clampf(float(k) * TAILLE, 0.0, longueur)
	var b := clampf(float(k + 1) * TAILLE, 0.0, longueur)
	var racine := Node3D.new()
	racine.name = "Morceau_%d" % k
	var origine := ligne.position_axe(a)
	racine.position = origine
	var ctx := ContexteMorceau.new(racine, origine, materiau)
	if b - a > 0.01:
		var base_u := floorf(a / PERIODE_U) * PERIODE_U
		for piece in plan.decouper(a, b):
			var pc: Dictionary = piece
			var bal := Balayage.new(ctx, plan, float(pc["a"]), float(pc["b"]), base_u)
			var type: String = pc["type"]
			match type:
				"tunnel":
					SectionTunnel.construire(bal)
				"quai", "station":
					SectionStation.construire(bal, pc["zone"], type == "quai")
				"station_aerienne":
					StationAerienne.construire(bal, pc["zone"], bool(pc["quai"]))
				"viaduc":
					SectionViaduc.construire(bal)
				"pont":
					PontBercy.construire(bal, plan.ligne.section_a((bal.pk_a + bal.pk_b) * 0.5))
				_: # "tranchee", "rampe"
					SectionTranchee.construire(bal, type)
		_raccords(plan, ctx.m, origine, a, b)
		Portail.construire(ctx, plan, a, b)
		Signaux.construire(ctx, plan, a, b)
		Aiguillages.construire(ctx.m, plan, origine, a, b)
	_instance(racine, "Maillage", ctx.m, materiau)
	if ctx.halos.nombre_sommets() > 0:
		var h := _instance(racine, "Halos", ctx.halos, Signaux.materiau_halo())
		# Les sommets d'un halo sont confondus : boîte englobante élargie à la main.
		h.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120))
	if ctx.formes.nombre_sommets() > 0:
		_instance(ctx.noeud_formes, "Pictogrammes", ctx.formes, materiau)
	ctx.noeud_formes.visible = formes_visibles
	racine.set_meta("sommets", ctx.m.nombre_sommets())
	racine.set_meta("triangles", ctx.m.nombre_triangles())
	racine.set_meta("carrelage", ctx.m.sommets_du_materiau(MaillageMonde.CARRELAGE))
	racine.set_meta("signaux", ctx.signaux)
	racine.set_meta("voyageurs", ctx.voyageurs)
	racine.set_meta("air_libre", plan.ligne.air_libre((a + b) * 0.5))
	return racine


static func _instance(parent: Node3D, nom: String, m: MaillageMonde, materiau: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m.vers_mesh()
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _raccords(plan: PlanLigne, m: MaillageMonde, origine: Vector3, a: float, b: float) -> void:
	var ligne := plan.ligne
	for z in plan.zones:
		if bool(z.get("air_libre", false)):
			continue # station à l'air libre : pas de tympan de voûte
		var debut: float = float(z["debut"])
		var fin: float = float(z["fin"])
		var ext := SectionStation.profil(SectionStation.demi_largeur(z, ligne.entraxe))
		if debut >= a and debut < b:
			var tf := Balayage.repere_de(ligne, origine, debut)
			Raccords.tympan(m, tf, ext, SectionTunnel.profil(), -tf.basis.z, plan.ambiance(debut))
		if fin > a and fin <= b:
			var tf2 := Balayage.repere_de(ligne, origine, fin)
			Raccords.tympan(m, tf2, ext, SectionTunnel.profil(), tf2.basis.z, plan.ambiance(fin))
	var longueur := ligne.longueur()
	# Bouts de ligne : mur de fond et heurtoirs lumineux sur les deux voies.
	for bout in [[0.0, -1.0], [longueur, 1.0]]:
		var bt: Array = bout
		var pk_bout: float = bt[0]
		var sens: float = bt[1] # sens de marche du train qui arrive au bout
		var pk_h := pk_bout - sens * 4.0
		if _boucle_au_bout(plan, pk_bout):
			continue # agent Nation : les voies continuent dans la boucle, tunnel ouvert sur le noir
		if pk_bout >= a - 0.01 and pk_bout <= b + 0.01:
			var tf := Balayage.repere_de(ligne, origine, pk_bout)
			var zb := plan.zone_a(pk_bout)
			var pts := SectionTunnel.profil()
			if not zb.is_empty():
				pts = SectionStation.profil(SectionStation.demi_largeur(zb, ligne.entraxe))
			Raccords.fond(m, tf, pts, tf.basis.z * sens, plan.ambiance(pk_bout))
		if pk_h >= a and pk_h < b:
			var tfh := Balayage.repere_de(ligne, origine, pk_h)
			for s in [-1.0, 1.0]:
				var sg: float = s
				Raccords.heurtoir(m, tfh, sg * (ligne.entraxe * 0.5 + plan.ecart(pk_h)), tfh.basis.z * sens)


## Vrai si le bout de ligne pk_bout est la station d'une boucle de retournement (voies_extremites).
static func _boucle_au_bout(plan: PlanLigne, pk_bout: float) -> bool:
	var z := plan.zone_a(pk_bout)
	var id := "" if z.is_empty() else str((z["station"] as Dictionary).get("id", ""))
	if id == "" and not plan.ligne.stations.is_empty():
		var s0: Dictionary = plan.ligne.stations[0] if pk_bout < 1.0 else plan.ligne.stations[plan.ligne.stations.size() - 1]
		if absf(float(s0["pk"]) - pk_bout) < 200.0:
			id = str(s0.get("id", ""))
	for e in plan.ligne.extremites:
		if typeof(e) == TYPE_DICTIONARY and str((e as Dictionary).get("type", "")) == "boucle" \
				and str((e as Dictionary).get("station", "")) == id:
			return true
	return false
