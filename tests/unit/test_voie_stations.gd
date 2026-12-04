extends "res://tests/test_case.gd"
## Voies des stations souterraines de la ligne 6 (bugs vus à Nation et à Quai de la Gare) :
## - un sol sous chaque voie et entre les voies sur toute la zone de la station, bouts de
##   voûte au-delà des quais compris (plus de « vide noir », plus de voie qui flotte) ;
## - pistes, rails et barres continus d'un bout à l'autre de la zone (aucun rail coupé) ;
## - dimensions et teintes du roulement sur pneus (pistes minces, barres sombres) ;
## - traverses sombres, avec les mêmes faces des deux côtés (pas de voie claire et
##   l'autre sombre selon le sens).

const Aide := preload("res://tests/unit/aide_stations_l6.gd")
const PAS := 2.5


func _y_axe(plan: PlanLigne, pk: float) -> float:
	return plan.ligne.position_axe(pk).y


func test_sol_et_pistes_sous_chaque_voie() -> void:
	var plan := Aide.plan()
	var mat := EclairageMonde.materiau()
	for z in Aide.zones_souterraines(plan):
		var id := Aide.id_de(z)
		var faces: Array = []
		var noeuds: Array = []
		for k in Aide.morceaux(z):
			var n := ConstructeurMorceau.construire(plan, k, mat)
			faces.append_array(Aide.faces_horizontales(n))
			noeuds.append(n)
		var trous := 0
		var pistes := 0
		var essais := 0
		var pk := float(z["debut"]) + 1.13 # décalé : pas d'échantillon pile sur une arête
		while pk < float(z["fin"]) - 1.0:
			var o := plan.ligne.position_axe(pk)
			var dr := plan.ligne.droite(pk)
			var y0 := o.y
			var e := plan.ligne.entraxe * 0.5 + plan.ecart(pk)
			var xs: Array[float] = [-e - 1.25, -e, -e + 1.25, e - 1.25, e, e + 1.25]
			var sur_quai := absf(pk - float(z["pk"])) < float(z["demi_quai"])
			if not sur_quai:
				xs.append(0.0) # entre les voies, au-delà des quais
			for x in xs:
				var p := o + dr * x
				var ok := false
				for y in Aide.hauteurs(faces, p.x, p.z):
					var h: float = float(y) - y0
					if absf(h - SectionVoie.Y_SOL) < 0.03 or absf(h - SectionStation.Y_QUAI) < 0.03:
						ok = true
				essais += 1
				if not ok:
					trous += 1
					if OS.has_environment("DEBUG_SOL"):
						print(id, " trou pk ", pk, " x ", x)
			for x in [-e - SectionVoie.X_PISTE, -e + SectionVoie.X_PISTE, e - SectionVoie.X_PISTE, e + SectionVoie.X_PISTE]:
				var p2 := o + dr * float(x)
				var vu := false
				for y in Aide.hauteurs(faces, p2.x, p2.z):
					if absf(float(y) - y0) < 0.01:
						vu = true
				if not vu:
					pistes += 1
			pk += PAS
		verifier_egal(trous, 0, "%s : sol de voie partout sous les voies et entre elles (%d points)" % [id, essais])
		verifier_egal(pistes, 0, "%s : dessus des pistes continu (aucun rail coupé)" % id)
		for n in noeuds:
			(n as Node).free()


func test_dimensions_et_teintes_de_la_voie() -> void:
	verifier(SectionVoie.DEMI_PISTE * 2.0 <= 0.26, "semelle de piste ≤ 26 cm")
	verifier(SectionVoie.EP_SEMELLE <= 0.03, "semelle mince (le reste est une âme sombre)")
	verifier_proche(SectionVoie.X_RAIL * 2.0, 1.435, 0.001, "rails de sécurité à l'écartement normal")
	verifier(SectionVoie.Y_RAIL < 0.0, "rail de sécurité sous le niveau des pistes")
	verifier(SectionVoie.DEMI_GUIDE * 2.0 <= 0.08, "barre de guidage fine")
	verifier(SectionVoie.C_PISTE.get_luminance() <= 0.4, "dessus des pistes gris (pas blanc)")
	verifier(SectionVoie.C_BARRE.get_luminance() <= 0.3, "barres de guidage sombres")
	verifier(SectionVoie.C_PISTE_FLANC.get_luminance() <= 0.2, "flancs des pistes sombres")
	verifier(SectionVoie.C_TRAVERSE.get_luminance() <= 0.25, "traverses sombres (encrassées)")


func test_traverses_symetriques() -> void:
	var plan := Aide.plan()
	var mat := EclairageMonde.materiau()
	# Un morceau de tunnel entre Nation et Picpus, et un de Quai de la Gare (aérien).
	for k in [6, floori(_pk_station(plan, "quai_de_la_gare") / 50.0)]:
		var n := ConstructeurMorceau.construire(plan, k, mat)
		var t := Aide.tableaux(n)
		var avant := 0
		var arriere := 0
		if not t.is_empty():
			var cs: PackedColorArray = t[Mesh.ARRAY_COLOR]
			var ns: PackedVector3Array = t[Mesh.ARRAY_NORMAL]
			var pk := float(k) * 50.0 + 25.0
			var long := -plan.ligne.droite(pk).cross(Vector3.UP)
			for i in cs.size():
				if absf(cs[i].a - MaillageMonde.BOIS) < 0.01 and absf(ns[i].y) < 0.1:
					if ns[i].dot(long) > 0.5:
						avant += 1
					elif ns[i].dot(long) < -0.5:
						arriere += 1
		verifier(avant > 0 and avant == arriere, "morceau %d : traverses avec leurs deux faces (%d / %d)" % [k, avant, arriere])
		n.free()


func _pk_station(plan: PlanLigne, id: String) -> float:
	for s in plan.ligne.stations:
		if str((s as Dictionary).get("id", "")) == id:
			return float(s["pk"])
	return 0.0


## Voies déviées des aiguilles simples : leur bout passe derrière le piédroit (aucune
## piste ni aucun rail coupé en l'air dans le tunnel ou la station).
func test_voies_deviees_enfouies_dans_le_piedroit() -> void:
	var plan := Aide.plan()
	var n := 0
	for e in plan.aiguillages:
		var d: Dictionary = e
		if str(d["type"]) != "simple":
			continue
		var pk: float = float(d["pk"])
		var voie: float = -1.0 if int(d["voie"]) == 2 else 1.0
		var vers: float = 1.0 if str(d["cote"]) == "droite" else -1.0
		var sens: float = -1.0 if str(d["pointe"]) == "sens2" else 1.0
		var pk_fin := pk + sens * Aiguillages.LONGUEUR_DEVIEE
		if plan.ligne.air_libre(pk_fin):
			continue
		var x0 := voie * (plan.ligne.entraxe * 0.5 + plan.ecart(pk))
		var bout := x0 * vers + Aiguillages.ecart_devie(plan, pk_fin, x0, vers)
		var z := plan.zone_a(pk_fin)
		var mur := SectionTunnel.DEMI_LARGEUR if z.is_empty() else SectionStation.demi_largeur(z, plan.ligne.entraxe)
		var bord_interieur := bout - SectionVoie.X_PISTE - SectionVoie.DEMI_PISTE
		verifier(bord_interieur > mur, "aiguille au PK %.1f : bout de la voie déviée derrière le piédroit (%.2f > %.2f)" % [pk, bord_interieur, mur])
		n += 1
	verifier(n >= 5, "aiguilles simples en souterrain vérifiées (%d)" % n)
