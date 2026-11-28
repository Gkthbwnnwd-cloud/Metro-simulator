class_name ConstructeurMorceau
extends RefCounted
## Construit un morceau de 50 m du monde (un seul maillage + les textes Label3D).

const TAILLE := 50.0
const PERIODE_U := 300.0 # les coordonnées u du motif repartent de 0 tous les 300 m


## Morceau n° k : PK [k × 50, (k + 1) × 50] borné à la ligne. Renvoie un Node3D
## (méta « sommets » et « triangles » pour les tests et le suivi du coût).
static func construire(plan: PlanLigne, k: int, materiau: Material) -> Node3D:
	var ligne := plan.ligne
	var longueur := ligne.longueur()
	var a := clampf(float(k) * TAILLE, 0.0, longueur)
	var b := clampf(float(k + 1) * TAILLE, 0.0, longueur)
	var racine := Node3D.new()
	racine.name = "Morceau_%d" % k
	var origine := ligne.position_axe(a)
	racine.position = origine
	var m := MaillageMonde.new()
	if b - a > 0.01:
		var base_u := floorf(a / PERIODE_U) * PERIODE_U
		for piece in plan.decouper(a, b):
			var pc: Dictionary = piece
			var bal := Balayage.new(m, plan, float(pc["a"]), float(pc["b"]), origine, base_u)
			var type: String = pc["type"]
			if type == "tunnel":
				SectionTunnel.construire(bal, racine)
			else:
				SectionStation.construire(bal, pc["zone"], type == "quai", racine)
		_raccords(plan, m, origine, a, b)
	var mi := MeshInstance3D.new()
	mi.name = "Maillage"
	mi.mesh = m.vers_mesh()
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	racine.add_child(mi)
	racine.set_meta("sommets", m.nombre_sommets())
	racine.set_meta("triangles", m.nombre_triangles())
	return racine


static func _raccords(plan: PlanLigne, m: MaillageMonde, origine: Vector3, a: float, b: float) -> void:
	var ligne := plan.ligne
	for z in plan.zones:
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
