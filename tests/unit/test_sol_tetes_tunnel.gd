extends "res://tests/test_case.gd"
## Bug de Bel-Air (sortie de tunnel bouchée, écran gris) : le sol de la ville ne doit
## jamais passer dans le gabarit du train juste devant une tête de tunnel. Pour chaque
## tête de tunnel de la ligne 6, on regarde le sol construit sur les 15 premiers mètres
## à l'air libre, au-dessus de l'axe : aucune maille entre le rail et 4,5 m au-dessus.

const GABARIT_BAS := 0.3
const GABARIT_HAUT := 4.5


func _portails(ligne: LineData) -> Array:
	var p := []
	for i in range(1, ligne.sections.size()):
		var t0 := str(ligne.sections[i - 1].get("type", "tunnel"))
		var t1 := str(ligne.sections[i].get("type", "tunnel"))
		if (t0 == "tunnel") != (t1 == "tunnel"):
			p.append({"pk": float(ligne.sections[i]["pk_debut"]), "vers_ext": 1.0 if t0 == "tunnel" else -1.0})
	return p


## Hauteurs du sol (toutes les mailles) au-dessus du point (x, z).
func _hauteurs(m: MaillageMonde, x: float, z: float) -> Array:
	var ys := []
	var p := Vector2(x, z)
	for t in range(0, m.indices.size(), 3):
		var a := m.sommets[m.indices[t]]
		var b := m.sommets[m.indices[t + 1]]
		var c := m.sommets[m.indices[t + 2]]
		var bc := Geometry2D.point_is_inside_triangle(p, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z))
		if not bc:
			continue
		# Interpolation barycentrique de la hauteur.
		var v0 := Vector2(b.x - a.x, b.z - a.z)
		var v1 := Vector2(c.x - a.x, c.z - a.z)
		var v2 := Vector2(x - a.x, z - a.z)
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-6:
			continue
		var u := (v2.x * v1.y - v1.x * v2.y) / den
		var v := (v0.x * v2.y - v2.x * v0.y) / den
		ys.append(a.y + u * (b.y - a.y) + v * (c.y - a.y))
	return ys


func test_aucun_sol_devant_les_tetes_de_tunnel() -> void:
	var ligne := LineData.charger("res://data/lines/M6.json")
	var ext := Exterieur.new()
	verifier(ext.configurer(ligne, EclairageMonde.materiau()), "données d'environnement chargées")
	var d := ext.donnees
	var portails := _portails(ligne)
	verifier(portails.size() >= 4, "têtes de tunnel trouvées (%d)" % portails.size())
	var tuiles := {}
	for p in portails:
		for k in range(1, 16):
			var pk: float = float(p["pk"]) + float(p["vers_ext"]) * float(k)
			var pos := ligne.position_axe(pk)
			var cle := DonneesExterieur.cle(pos.x, pos.z)
			if not tuiles.has(cle):
				var t := TuileExterieur.new(d, cle, EclairageMonde.materiau())
				t._construire_sol()
				tuiles[cle] = t
			var sol: MaillageMonde = tuiles[cle]._sol
			for y in _hauteurs(sol, pos.x, pos.z):
				var h := float(y) - pos.y
				if h > GABARIT_BAS and h < GABARIT_HAUT:
					verifier(false, "PK %.0f (tête de tunnel %.0f) : sol à %.1f m au-dessus du rail, dans le gabarit" % [pk, float(p["pk"]), h])
	for t in tuiles.values():
		(t as TuileExterieur).noeud.free()
	ext.free()


## Saint-Jacques (station en tranchée, tunnel juste après les quais) : pas de bout de voûte
## de station dans le tunnel, plus large que la tête de tunnel (trou vers le ciel).
func test_pas_de_voute_de_station_apres_une_tete_de_tunnel() -> void:
	var ligne := LineData.charger("res://data/lines/M6.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var t := Trajet.creer("nation_denfert_rochereau", d["nation_denfert_rochereau"], ligne, 75.4)
	var plan := PlanLigne.new(t)
	var vu := 0
	for p in plan.decouper(plan.pk_min, plan.pk_max):
		var z: Dictionary = p["zone"]
		if z.is_empty() or not bool(z["air_libre"]):
			continue
		vu += 1
		verifier(str(p["type"]) != "station", "PK %.0f–%.0f (%s) : pas de voûte de station hors des quais d'une station à l'air libre" % [float(p["a"]), float(p["b"]), str(z["station"]["nom"])])
	verifier(vu > 0, "stations à l'air libre trouvées")


## Saint-Jacques : la tête de tunnel est aussi large que la station en tranchée qui la
## touche (avant : 5,2 m de chaque côté, et le ciel visible entre station et portail).
func test_tete_de_tunnel_aussi_large_que_la_station() -> void:
	var ligne := LineData.charger("res://data/lines/M6.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trajets.json"))
	var t := Trajet.creer("nation_denfert_rochereau", d["nation_denfert_rochereau"], ligne, 75.4)
	var plan := PlanLigne.new(t)
	var pk := 0.0
	for p in plan.portails:
		var z := plan.zone_a(float(p["pk"]) + float(p["vers_ext"]))
		if not z.is_empty() and str(z["station"]["id"]) == "saint_jacques":
			pk = float(p["pk"])
	verifier(pk > 0.0, "tête de tunnel collée à Saint-Jacques")
	var racine := Node3D.new()
	var origine := ligne.position_axe(pk)
	var ctx := ContexteMorceau.new(racine, origine, EclairageMonde.materiau())
	Portail.construire(ctx, plan, pk - 1.0, pk + 1.0)
	var tf := Balayage.repere_de(ligne, origine, pk)
	var x_max := 0.0
	for v in ctx.m.sommets:
		x_max = maxf(x_max, absf((v - tf.origin).dot(tf.basis.x)))
	var a := SectionStation.demi_largeur(plan.zone_a(pk - 1.0), ligne.entraxe)
	verifier(x_max >= a, "portail large de %.1f m de chaque côté, station %.1f m" % [x_max, a])
	racine.free()
