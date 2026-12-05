class_name GeometriePieton
extends RefCounted
## Géométrie simple du monde pour le piéton (docs/contrats/pieton.md), sans nœud : testable.
## Repère « de ligne » : pk (m le long de la ligne), x (m, latéral, + = droite des PK
## croissants, comme Balayage), y (m, au-dessus du niveau des pistes).
## Sols : quai (Y_QUAI), escalier (marches de AccesStation), voie (fond de voie), rame
## (plancher). Murs : piédroits de station / de tunnel, bouts de quai (portillons fermés),
## caisse de la rame du joueur (traversable seulement par une porte ouverte).

const Y_QUAI := SectionStation.Y_QUAI
const Y_VOIE := SectionVoie.Y_SOL
const Y_PLANCHER := 1.0 # plancher de la MP89CC
const MARGE_MUR := 0.35
const MUR_AIR_LIBRE := 4.3 # parapet du viaduc (demi-largeur depuis l'axe)

var plan: PlanLigne
var ligne: LineData
## Emprise de la rame du joueur (mise à jour à chaque image).
var rame: EmpriseRame


func _init(p_plan: PlanLigne) -> void:
	plan = p_plan
	ligne = p_plan.ligne
	rame = EmpriseRame.new(p_plan)


# ---------- Repère ----------

func position_monde(pk: float, x: float, y: float) -> Vector3:
	return ligne.position_axe(pk) + ligne.droite(pk) * x + Vector3.UP * y


## Déplacement horizontal du monde → (dpk, dx) au pk donné.
func vers_ligne(pk: float, d: Vector3) -> Vector2:
	return Vector2(d.dot(ligne.tangente(pk)), d.dot(ligne.droite(pk)))


# ---------- Sols et murs ----------

## Sol sous (pk, x) hors de la rame : {"y", "type"} ; type : "quai", "escalier", "voie".
func sol(pk: float, x: float) -> Dictionary:
	var z := plan.zone_a(pk)
	if not z.is_empty() and absf(pk - float(z["pk"])) <= float(z["demi_quai"]):
		for q in SectionStation.quais(z, ligne.entraxe):
			var pq: Array = q
			if x >= float(pq[0]) and x <= float(pq[1]):
				var h := hauteur_escalier(z, pk, x)
				if h != 0.0:
					return {"y": Y_QUAI + h, "type": "escalier"}
				return {"y": Y_QUAI, "type": "quai"}
	return {"y": Y_VOIE, "type": "voie"}


## Bords de quai (x de l'arête, signe vers la voie) au pk donné ; [] hors quai.
func bords(pk: float) -> Array:
	var z := plan.zone_a(pk)
	var liste: Array = []
	if z.is_empty() or absf(pk - float(z["pk"])) > float(z["demi_quai"]):
		return liste
	for q in SectionStation.quais(z, ligne.entraxe):
		for b in (q as Array)[2]:
			liste.append(b)
	return liste


## Distance (m) au bord de quai le plus proche (INF hors quai).
func distance_bord(pk: float, x: float) -> float:
	var d := INF
	for b in bords(pk):
		d = minf(d, absf(x - float((b as Array)[0])))
	return d


## Demi-largeur libre (|x| maximal) entre les murs au pk donné.
func mur(pk: float) -> float:
	var z := plan.zone_a(pk)
	if not z.is_empty():
		StyleStation.de_zone(ligne.id, z)
		return SectionStation.demi_largeur(z, ligne.entraxe) - MARGE_MUR
	if ligne.air_libre(pk):
		return MUR_AIR_LIBRE
	return SectionTunnel.DEMI_LARGEUR - MARGE_MUR


## Vrai si un piédroit (mur de station ou de tunnel) empêche d'être en (pk, x).
func bloque_par_mur(pk: float, x: float, rayon: float) -> bool:
	return absf(x) > NichesRefuge.mur_avec_niche(self, pk, x, mur(pk)) - rayon or palier(pk, x) \
		or parapet_central(pk, x, rayon)


## Vrai si l'on passe le bout d'un quai (portillon fermé « Accès interdit »).
func passe_bout_de_quai(pk_avant: float, pk_apres: float) -> bool:
	var z := plan.zone_a(pk_avant)
	if z.is_empty():
		return false
	var demi: float = float(z["demi_quai"])
	return absf(pk_avant - float(z["pk"])) <= demi and absf(pk_apres - float(z["pk"])) > demi


## Hauteur (m au-dessus du quai) d'un escalier montant des accès du style, 0 ailleurs.
## Au-delà de la dernière marche : massif du palier (mur, -1).
func hauteur_escalier(z: Dictionary, pk: float, x: float) -> float:
	if bool(z["central"]):
		return hauteur_central(z, pk, x)
	var st := StyleStation.de_zone(ligne.id, z)
	var a := SectionStation.demi_largeur(z, ligne.entraxe)
	var x_ext := a - 0.45
	var x_int := x_ext - 1.6
	for e in st.get("sorties", []) + st.get("correspondances", []):
		var ac: Dictionary = e
		if str(ac.get("type", "")) != "escalier":
			continue
		var cote := str(ac.get("cote", "deux"))
		var sg := 1.0 if x > 0.0 else -1.0
		if cote != "deux" and (cote == "droite") != (sg > 0.0):
			continue
		if absf(x) < x_int or absf(x) > x_ext:
			continue
		var f: float = float(ac.get("f", 0.0))
		var d := 1.0 if f >= 0.0 else -1.0
		var u := (pk - (float(z["pk"]) + f * float(z["demi_quai"]))) * d
		var u0 := -float(AccesStation.MARCHES) * AccesStation.GIRON * 0.5
		if u < u0:
			continue
		var k := floori((u - u0) / AccesStation.GIRON)
		if k >= AccesStation.MARCHES:
			return float(AccesStation.MARCHES) * AccesStation.HAUTEUR_MARCHE
		return float(k + 1) * AccesStation.HAUTEUR_MARCHE
	return 0.0


# ---------- Quai central à trémies (Nation) : AccesStation / TremiesStation ----------

## Hauteur du sol (m, par rapport au quai) dans une trémie descendante (< 0, marches de
## TremiesStation, puis palier bas jusqu'au couloir) ou sur l'escalier montant de bout de quai
## (> 0) ; 0 ailleurs sur le quai central.
func hauteur_central(z: Dictionary, pk: float, x: float) -> float:
	var st := StyleStation.de_zone(ligne.id, z)
	if not AccesStation.a_des_tremies(z, st):
		return 0.0
	if absf(x) < AccesStation.DEMI_TREMIE:
		for t in AccesStation.tremies(z, st):
			var tr: Array = t
			if pk >= float(tr[0]) and pk <= float(tr[1]):
				var u := pk - float(tr[0]) # depuis l'entrée (la descente va vers les PK croissants)
				var k := mini(floori(u / TremiesStation.GIRON) + 1, TremiesStation.MARCHES)
				return -float(k) * TremiesStation.HAUTEUR_MARCHE
	if absf(x) < TremiesStation.DEMI_L_BOUT:
		for e in AccesStation.escaliers_bout(z, st):
			var eb: Array = e
			if pk < float(eb[0]) or pk > float(eb[1]):
				continue
			# Pied de la volée du côté du milieu du quai, montée vers le bout.
			var d := 1.0 if float(eb[1]) > float(z["pk"]) + float(z["demi_quai"]) - 0.5 else -1.0
			var pied := float(eb[0]) if d > 0.0 else float(eb[1])
			var u := (pk - pied) * d
			var k := mini(floori(u / TremiesStation.GIRON) + 1, TremiesStation.MARCHES_BOUT)
			return float(k) * TremiesStation.H_MARCHE_BOUT
	return 0.0


## Vrai si (pk, x) heurte un parapet de trémie, le fond d'une trémie (couloir) ou un muret
## d'escalier de bout de quai (murs bien visibles, carrelés : jamais de mur invisible).
func parapet_central(pk: float, x: float, rayon: float) -> bool:
	var z := plan.zone_a(pk)
	if z.is_empty() or not bool(z["central"]) or absf(pk - float(z["pk"])) > float(z["demi_quai"]) + 1.0:
		return false
	var st := StyleStation.de_zone(ligne.id, z)
	if not AccesStation.a_des_tremies(z, st):
		return false
	var ax := absf(x)
	var w := AccesStation.DEMI_TREMIE
	var we := w + TremiesStation.EP_PARAPET
	for t in AccesStation.tremies(z, st):
		var tr: Array = t
		var t0 := float(tr[0])
		var t1 := float(tr[1])
		if pk < t0 - rayon or pk > t1 + TremiesStation.EP_PARAPET + rayon:
			continue
		if ax > we + rayon:
			continue
		if ax > w - rayon:
			return true # parapet latéral
		if pk > t1 - rayon:
			return true # fond de la trémie (couloir) ou parapet de bout
	for e in AccesStation.escaliers_bout(z, st):
		var eb: Array = e
		if pk < float(eb[0]) - rayon or pk > float(eb[1]) + rayon:
			continue
		var wb := TremiesStation.DEMI_L_BOUT
		if ax > wb - rayon and ax < wb + TremiesStation.EP_PARAPET + rayon:
			return true # murets de la volée
	return false


## Vrai si (pk, x) est contre le massif du palier en haut d'un escalier (mur).
func palier(pk: float, x: float) -> bool:
	var z := plan.zone_a(pk)
	if z.is_empty() or bool(z["central"]):
		return false
	var st := StyleStation.de_zone(ligne.id, z)
	var a := SectionStation.demi_largeur(z, ligne.entraxe)
	for e in st.get("sorties", []) + st.get("correspondances", []):
		var ac: Dictionary = e
		if str(ac.get("type", "")) != "escalier" or absf(x) < a - 2.15:
			continue
		var f: float = float(ac.get("f", 0.0))
		var d := 1.0 if f >= 0.0 else -1.0
		var u := (pk - (float(z["pk"]) + f * float(z["demi_quai"]))) * d
		var u_haut := float(AccesStation.MARCHES) * AccesStation.GIRON * 0.5
		if u > u_haut + 0.2 and u < u_haut + 1.2:
			return true
	return false
