class_name DecorsStation
extends RefCounted
## Variantes de décor des stations. Ce qui vient des données (longueur et côté des quais,
## terminus) est lu dans M1.json ; le reste est une SUPPOSITION plausible à faire
## confirmer par des photos (voir le rapport de l'agent Environnement 3D) :
## - « sieges » : "coques" (sièges individuels sur socle) ou "banc" (banc en bois) ;
## - « couleur_sieges », « frise » (teinte du bandeau de carreaux sous la voûte) ;
## - « sorties » : positions des accès, en fraction du demi-quai (-1 = début, +1 = fin,
##   dans le sens des PK croissants) et côté ("droite" : quai x > 0, "gauche", "deux") ;
## - « plans » : positions des cadres de plans ; « publicites » : cadres d'affiches par mur.
## Les lignes qui ont un fichier de style (ligne 6) passent par StyleStation ; l'habillage
## (voûte, bandeaux lumineux, bordures) est dessiné ici pour toutes les lignes.

const DEFAUT := {
	"sieges": "coques",
	"couleur_sieges": Color(0.8, 0.35, 0.1, 0.0),
	"frise": Color(0.75, 0.72, 0.66, 0.25),
	"sorties": [[-0.85, "deux"], [0.55, "deux"]],
	"plans": [-0.5, 0.2],
	"publicites": true,
}


static func decor(station: Dictionary) -> Dictionary:
	var d: Dictionary = DEFAUT.duplicate(true)
	match str(station.get("id", "")):
		"chateau_de_vincennes":
			# Terminus (1934) : voûte elliptique carrelée classique, sièges coques orange,
			# accès supposés vers l'avant-gare (côté Bérault) et au milieu.
			d["couleur_sieges"] = Color(0.85, 0.4, 0.08, 0.0)
			d["frise"] = Color(0.9, 0.62, 0.3, 0.25)
			d["sorties"] = [[-0.8, "deux"], [0.1, "droite"]]
			d["plans"] = [-0.55, 0.35]
		"berault":
			# Bérault (1934) : banc en bois, frise verte, accès aux deux bouts.
			d["sieges"] = "banc"
			d["couleur_sieges"] = Color(0.6, 0.45, 0.3, 0.625)
			d["frise"] = Color(0.45, 0.62, 0.5, 0.25)
			d["sorties"] = [[-0.85, "deux"], [0.85, "deux"]]
			d["plans"] = [-0.45, 0.45]
		"saint_mande":
			# Saint-Mandé (1934, ex-Saint-Mandé – Tourelle) : sièges coques bleus, frise bleue.
			d["couleur_sieges"] = Color(0.15, 0.32, 0.65, 0.0)
			d["frise"] = Color(0.5, 0.62, 0.82, 0.25)
			d["sorties"] = [[-0.6, "deux"], [0.8, "gauche"]]
			d["plans"] = [-0.3, 0.5]
	return d


## Accès aux quais : d'abord les données (configuration.acces_quai, OSM), sinon le décor.
## Renvoie [[fraction du demi-quai (-0,9..0,9), "droite"/"gauche"], ...].
static func sorties(station: Dictionary, d: Dictionary) -> Array:
	var conf: Variant = station.get("configuration", {})
	var demi: float = float(station.get("longueur_quai_m", 90.0)) * 0.5
	var liste: Array = []
	if typeof(conf) == TYPE_DICTIONARY:
		var acces: Variant = (conf as Dictionary).get("acces_quai", [])
		if typeof(acces) == TYPE_ARRAY:
			for e in acces:
				if typeof(e) != TYPE_DICTIONARY:
					continue
				var ac: Dictionary = e
				var f: float = clampf(float(ac.get("distance_centre_m", 0.0)) / maxf(demi, 1.0), -0.9, 0.9)
				var cote: String = "gauche" if int(ac.get("voie", 1)) == 2 else "droite"
				var deja := false
				for x in liste:
					var xa: Array = x
					if str(xa[1]) == cote and absf(float(xa[0]) - f) < 0.15:
						deja = true
				if not deja:
					liste.append([f, cote])
	if liste.is_empty():
		liste = d["sorties"]
	return liste


## Nom du terminus vers lequel roule le train d'un sens (+1 : PK croissants).
static func direction(ligne: LineData, sens: float) -> String:
	if ligne.stations.is_empty():
		return ""
	var s: Dictionary = ligne.stations[ligne.stations.size() - 1] if sens > 0.0 else ligne.stations[0]
	return str(s.get("nom", ""))


## Voûte et sol de voie. Voûte « peinte » : piédroits carrelés jusqu'à h_carrelage, puis
## enduit peint (BETON clair) jusqu'à la clé. Quai central à trémies : pas de sol sous le quai.
## `quai` : faux pour les tronçons de voûte au-delà des bouts de quai (le sol de voie y
## est continu d'un piédroit à l'autre : plus de « vide noir » entre les voies).
## Style Mouton (Nation) : poutre-goulotte sombre, luminaires, tiges de suspension sombres
## (sur les photos, rien de blanc ne pend du plafond).
const Y_POUTRE := 3.5
const C_POUTRE := Color(0.08, 0.08, 0.085, 0.0) # UNI noir mat
const C_LUMINAIRE := Color(0.8, 0.8, 0.78, 0.0) # UNI blanc (boîtier)
const C_TIGE := Color(0.14, 0.14, 0.15, 0.5) # ACIER sombre
const PAS_LUMINAIRE := 1.6
const LONG_LUMINAIRE := 1.25


static func voute(b: Balayage, z: Dictionary, a: float, st: Dictionary, quai: bool = true) -> void:
	var pts := SectionStation.profil(a)
	var centre := Vector2(0.0, 2.5)
	var h: float = st["h_carrelage"]
	if str(st["voute"]) == "peinte" and h > SectionStation.Y0 and h < SectionStation.Y0 + SectionStation.FLECHE:
		var bas_g := PackedVector2Array()
		var haut := PackedVector2Array()
		var bas_d := PackedVector2Array()
		var ang_h := asin((h - SectionStation.Y0) / SectionStation.FLECHE)
		var limite_g := Vector2(-cos(ang_h) * a, h)
		var limite_d := Vector2(cos(ang_h) * a, h)
		bas_g.append(pts[0])
		haut.append(limite_g)
		for j in range(1, pts.size() - 1):
			var p: Vector2 = pts[j]
			if p.y < h:
				if p.x < 0.0:
					bas_g.append(p)
				else:
					if bas_d.is_empty():
						bas_d.append(limite_d)
					bas_d.append(p)
			else:
				haut.append(p)
		bas_g.append(limite_g)
		haut.append(limite_d)
		if bas_d.is_empty():
			bas_d.append(limite_d)
		bas_d.append(pts[pts.size() - 1])
		b.profil(bas_g, centre, st["c_carrelage"])
		b.profil(haut, centre, st["c_voute"])
		b.profil(bas_d, centre, st["c_carrelage"])
	else:
		b.profil(pts, centre, st["c_carrelage"])
	if quai and bool(z["central"]) and AccesStation.a_des_tremies(z, st):
		var hq := SectionStation.demi_quai_central(z, b.plan.ligne.entraxe)
		b.ruban(Vector2(-a, SectionTunnel.Y_SOL), Vector2(-hq, SectionTunnel.Y_SOL), Vector2(0, 1), SectionStation.C_SOL)
		b.ruban(Vector2(hq, SectionTunnel.Y_SOL), Vector2(a, SectionTunnel.Y_SOL), Vector2(0, 1), SectionStation.C_SOL)
	else:
		b.ruban(Vector2(-a, SectionTunnel.Y_SOL), Vector2(a, SectionTunnel.Y_SOL), Vector2(0, 1), SectionStation.C_SOL)


## Bandeaux lumineux selon le style, frise et bordure colorées, des deux côtés.
## `lumieres` : faux au-delà des bouts de quai (frises et bordures seules, pas de luminaires).
static func bandeaux(b: Balayage, z: Dictionary, a: float, st: Dictionary, lumieres: bool = true) -> void:
	var entraxe := b.plan.ligne.entraxe
	var lum: Color = st["lumiere"]
	var force: float = st["force_lumiere"]
	var cb: Color = st["c_bandeau"]
	for s in [-1.0, 1.0]:
		var sg: float = s
		var bandeau := str(st["bandeau"]) if lumieres else "aucun"
		match bandeau:
			"aucun":
				pass
			"motte":
				# Caisson rectangulaire coloré fixé au piédroit, tubes dessous.
				var xr := SectionStation.x_mur(a, 3.25)
				var xa := sg * (xr - 0.75)
				var xb := sg * (xr - 0.02)
				b.caisson(minf(xa, xb), maxf(xa, xb), 3.25, 3.5, cb)
				b.ruban(Vector2(sg * (xr - 0.72), 3.245), Vector2(sg * (xr - 0.1), 3.245), Vector2(0, -1), lum, 0.0, force)
			"gaudin":
				# Luminaire blanc arrondi qui suit la voûte, lumière vers le bas et vers la voûte.
				var arc := PackedVector2Array()
				for y in [3.45, 3.85, 4.25, 4.6]:
					var pose: Array = SectionStation.sur_mur(a, float(y), 0.32)
					var p: Vector2 = pose[0]
					arc.append(Vector2(p.x * sg, p.y))
				b.profil(arc, Vector2(0.0, 2.5), cb)
				var bas: Vector2 = arc[0]
				var vers_mur := Vector2(sg, 0.0) * 0.25
				b.ruban(bas, bas + vers_mur, Vector2(0, -1), lum, 0.0, force)
				var lueur: Array = SectionStation.sur_mur(a, 4.75, 0.01)
				var l2: Array = SectionStation.sur_mur(a, 5.1, 0.01)
				var pl: Vector2 = lueur[0]
				var pl2: Vector2 = l2[0]
				var nl: Vector2 = lueur[1]
				# Lumière indirecte : la voûte au-dessus du luminaire est plus claire (émission douce).
				b.ruban(Vector2(pl.x * sg, pl.y), Vector2(pl2.x * sg, pl2.y), Vector2(nl.x * sg, nl.y), st["c_voute"], 1.0, 0.12)
			"mouton":
				# Nation (photos nation_01/02/04) : longue poutre-goulotte sombre suspendue au-dessus
				# du bord de quai, et sous elle une file de luminaires blancs séparés.
				var xc := _x_rampe(z, entraxe, sg)
				b.caisson(xc - 0.16, xc + 0.16, Y_POUTRE, Y_POUTRE + 0.14, C_POUTRE)
				b.caisson(xc - 0.13, xc + 0.13, Y_POUTRE - 0.1, Y_POUTRE, C_LUMINAIRE) # boîtiers blancs
				_luminaires(b, xc, Y_POUTRE, lum, force)
				_tiges(b, xc, Y_POUTRE + 0.14, a, C_TIGE)
			"tubes":
				# Tubes nus suspendus (Bercy).
				var xc := _x_rampe(z, entraxe, sg)
				var y := 3.55
				b.caisson(xc - 0.05, xc + 0.05, y, y + 0.06, lum, 0.0, force)
				_tiges(b, xc, y, a, C_TIGE)
			_:
				# Historique (ligne 1) : caisson clair et tubes lumineux dessous, à 4,3 m.
				var xr := SectionStation.x_mur(a, 4.3)
				b.ruban(Vector2(sg * (xr - 0.55), 4.3), Vector2(sg * (xr - 0.1), 4.3), Vector2(0, -1), lum, 0.0, force)
				b.ruban(Vector2(sg * (xr - 0.55), 4.3), Vector2(sg * (xr - 0.55), 4.48), Vector2(-sg, 0), cb)
		if st["frise"] != null:
			_bande_mur(b, a, sg, 3.55, 3.75, st["frise"])
		if st["bordure"] != null:
			_bande_mur(b, a, sg, SectionStation.Y_QUAI, SectionStation.Y_QUAI + 0.3, st["bordure"])


## Bande colorée plaquée sur le mur du côté sg entre les hauteurs y0 et y1.
static func _bande_mur(b: Balayage, a: float, sg: float, y0: float, y1: float, c: Color) -> void:
	var f0: Array = SectionStation.sur_mur(a, maxf(y0, SectionStation.Y0 + 0.001), 0.004)
	var f1: Array = SectionStation.sur_mur(a, y1, 0.004)
	var p0: Vector2 = f0[0]
	var p1: Vector2 = f1[0]
	var nf: Vector2 = f0[1]
	if y0 < SectionStation.Y0:
		p0 = Vector2(a - 0.004, y0)
	b.ruban(Vector2(p0.x * sg, p0.y), Vector2(p1.x * sg, p1.y), Vector2(nf.x * sg, nf.y), c)


## Abscisse d'une rampe suspendue : au-dessus du quai, en retrait du nez (quai central :
## 0,7 m, presque à l'aplomb du bord comme sur les photos de Nation ; latéral : 1,2 m).
static func _x_rampe(z: Dictionary, entraxe: float, sg: float) -> float:
	if bool(z["central"]):
		return sg * (SectionStation.demi_quai_central(z, entraxe) - 0.7)
	return sg * (entraxe * 0.5 + PlanLigne.DEGAGEMENT + 1.2)


## Diffuseurs du style Mouton sous les boîtiers : LONG_LUMINAIRE m tous les PAS_LUMINAIRE m
## (seule la face inférieure est lumineuse).
static func _luminaires(b: Balayage, xc: float, y_poutre: float, lum: Color, force: float) -> void:
	for pk in b.multiples(PAS_LUMINAIRE, 0.4):
		var tf := b.repere(pk)
		var centre := tf.origin + tf.basis.x * xc + Vector3.UP * (y_poutre - 0.104) # sous le boîtier
		var dessous := Basis(tf.basis.x, tf.basis.z, Vector3.DOWN)
		b.m.panneau(Transform3D(dessous, centre), Vector2(0.1, LONG_LUMINAIRE * 0.5 - 0.03), lum,
				0.0, force)


## Tiges de suspension tous les 5 m, de la rampe à la voûte.
static func _tiges(b: Balayage, xc: float, y: float, a: float, c: Color) -> void:
	var t := absf(xc) / a
	var y_voute := SectionStation.Y0 + SectionStation.FLECHE * sqrt(maxf(0.0, 1.0 - t * t))
	for pk in b.multiples(5.0, 2.5):
		var tf := b.repere(pk)
		var bas := tf.origin + tf.basis.x * xc + Vector3.UP * y
		var haut := Vector3.UP * (y_voute - y)
		var ep := tf.basis.z * 0.012
		b.m.quad(bas - ep, bas + ep, bas + ep + haut, bas - ep + haut, tf.basis.x, c, PlanLigne.AMB_STATION, 0.0)
