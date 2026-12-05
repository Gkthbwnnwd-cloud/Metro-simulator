class_name EmpriseLigne
extends RefCounted
## Emprise de la ligne pour le décor de la ville (rues, trottoirs, bâtiments) : la ville ne doit
## jamais entrer dans un tunnel, une station souterraine, une tranchée ou le gabarit du viaduc
## (bugs « immeuble dans le tunnel », « trottoir devant la caméra à Saint-Jacques », « chaussée
## dans la voûte de Bercy »). Cause commune : les altitudes de la ville viennent du sol IGN, qui
## passe sous la clé de voûte des tunnels peu profonds ; et les rues qui longent la tranchée
## débordent dedans. Règle :
## - au-dessus d'un ouvrage souterrain (à moins de RAYON_TUNNEL de l'axe) : tout objet de la ville
##   est remonté au-dessus de la clé + COUVERTURE (comme le sol, TuileExterieur) ;
## - dans l'emprise d'un tronçon à l'air libre (largeur de l'ouvrage), entre le dessous du
##   tablier et le haut du gabarit : le morceau de rue n'est pas dessiné (la ligne passe là).
##   Au-dessus du gabarit (rue qui franchit une tranchée), c'est un pont : PontRue l'habille.

const RAYON_TUNNEL := TuileExterieur.RAYON_TUNNEL
const COUVERTURE := TuileExterieur.COUVERTURE_MIN
const H_VOUTE_STATION := SectionStation.Y0 + SectionStation.FLECHE # 5,9 m
const DESSOUS_TABLIER := 2.2 # m sous le rail : bas des poutres du viaduc + marge
const GABARIT_PONT := 4.8 # m au-dessus du rail : dessous d'un pont de rue sur la tranchée
const PAS := 3.0 # découpe des bandes de rue (m)
const EPAIS_PONT := 0.9 # tablier d'un pont de rue sur la tranchée
const C_PONT := Color(0.62, 0.6, 0.56, 0.125) # MACONNERIE : pierre des ponts de rue


## Altitude minimale d'un objet de la ville en (x, z) au-dessus d'un ouvrage souterrain
## (rail + voûte + couverture) ; -INF ailleurs. `marge` : demi-largeur de l'objet.
static func dessus_souterrain(d: DonneesExterieur, x: float, z: float, marge: float = 0.0) -> float:
	var ax := d.axe_proche(x, z, RAYON_TUNNEL + marge)
	if ax.is_empty():
		return -INF
	var pk := float(ax["pk"])
	if d.ligne.air_libre(pk):
		return -INF
	return float(ax["rail"]) + hauteur_ouvrage(d.ligne, pk) + COUVERTURE


## Hauteur intérieure de l'ouvrage souterrain au PK (voûte de station ou de tunnel).
static func hauteur_ouvrage(ligne: LineData, pk: float) -> float:
	for s in ligne.stations:
		var st: Dictionary = s
		var demi := float(st.get("longueur_quai_m", 90.0)) * 0.5 + PlanLigne.MARGE_CENTRAL
		if absf(pk - float(st["pk"])) <= demi:
			return H_VOUTE_STATION
	return SectionTunnel.H_CLE


## Demi-largeur de l'ouvrage à l'air libre au PK (murs de tranchée, tablier, station), avec
## le chaperon ou la corniche.
static func demi_emprise(ligne: LineData, pk: float) -> float:
	for s in ligne.stations:
		var st: Dictionary = s
		if absf(pk - float(st["pk"])) <= float(st.get("longueur_quai_m", 90.0)) * 0.5 + PlanLigne.MARGE_ZONE:
			return ligne.entraxe * 0.5 + PlanLigne.DEGAGEMENT + PlanLigne.LARGEUR_QUAI + 1.0
	var t := ligne.section(pk)
	if t == "viaduc" or t == "pont":
		return SectionViaduc.DEMI_TABLIER + 0.4
	return SectionTranchee.DEMI_LARGEUR + SectionTranchee.LARGEUR_CHAPERON + 0.2


## Conflit avec une section à l'air libre : 0 = aucun, 1 = dans l'ouvrage (ne pas dessiner),
## 2 = au-dessus du gabarit d'une tranchée (pont de rue). `marge` : demi-largeur de l'objet.
static func conflit_air_libre(d: DonneesExterieur, x: float, z: float, y: float, marge: float = 0.0) -> int:
	var ax := d.axe_proche(x, z, 9.0 + marge)
	if ax.is_empty():
		return 0
	var pk := float(ax["pk"])
	if not d.ligne.air_libre(pk) or float(ax["d"]) > demi_emprise(d.ligne, pk) + marge:
		return 0
	var h := y - float(ax["rail"])
	if h < -DESSOUS_TABLIER:
		return 0
	return 2 if h >= GABARIT_PONT else 1


## Bande plate de rue (TuileExterieur._bande) découpée tous les PAS m, chaque morceau corrigé
## par l'emprise de la ligne : remonté au-dessus d'un tunnel, omis dans l'ouvrage à l'air
## libre ; les morceaux qui franchissent une tranchée sont relevés en pont (PontRue).
## `ponts` reçoit [Vector3 a, Vector3 b, o0, o1] des morceaux en pont.
static func bande(m: MaillageMonde, d: DonneesExterieur, a: Vector2, b: Vector2, ya: float, yb: float,
		o0: float, o1: float, c: Color, ponts: Array = []) -> void:
	var lg := a.distance_to(b)
	if lg < 0.05:
		return
	var n := maxi(1, ceili(lg / PAS))
	var dir := (b - a) / lg
	var nrm := Vector2(-dir.y, dir.x)
	var marge := maxf(absf(o0), absf(o1))
	for k in n:
		var t0 := float(k) / float(n)
		var t1 := float(k + 1) / float(n)
		var p0 := a.lerp(b, t0)
		var p1 := a.lerp(b, t1)
		var y0 := lerpf(ya, yb, t0)
		var y1 := lerpf(ya, yb, t1)
		var mil := (p0 + p1) * 0.5 + nrm * (o0 + o1) * 0.5
		var conflit := maxi(maxi(conflit_air_libre(d, p0.x, p0.y, y0, marge), conflit_air_libre(d, p1.x, p1.y, y1, marge)),
				conflit_air_libre(d, mil.x, mil.y, (y0 + y1) * 0.5, absf(o1 - o0) * 0.5))
		if conflit == 1:
			continue
		y0 = maxf(y0, dessus_souterrain(d, p0.x, p0.y, marge))
		y1 = maxf(y1, dessus_souterrain(d, p1.x, p1.y, marge))
		var pa0 := p0 + nrm * o0
		var pa1 := p0 + nrm * o1
		var pb0 := p1 + nrm * o0
		var pb1 := p1 + nrm * o1
		m.quad(Vector3(pa0.x, y0, pa0.y), Vector3(pa1.x, y0, pa1.y), Vector3(pb1.x, y1, pb1.y), Vector3(pb0.x, y1, pb0.y),
				Vector3.UP, c, PlanLigne.AMB_AIR, 0.0, Vector2(0.0, lg * t0), Vector2(absf(o1 - o0), lg / float(n)))
		if conflit == 2:
			# Pont de rue au-dessus de la tranchée : tablier épais (sous-face et rives), pas
			# une feuille posée dans le vide.
			var e := Vector3.DOWN * EPAIS_PONT
			var qa0 := Vector3(pa0.x, y0, pa0.y)
			var qa1 := Vector3(pa1.x, y0, pa1.y)
			var qb0 := Vector3(pb0.x, y1, pb0.y)
			var qb1 := Vector3(pb1.x, y1, pb1.y)
			m.quad(qa0 + e, qa1 + e, qb1 + e, qb0 + e, Vector3.DOWN, C_PONT, PlanLigne.AMB_AIR, 0.0)
			var n3 := Vector3(nrm.x, 0.0, nrm.y)
			m.quad(qa0, qb0, qb0 + e, qa0 + e, -n3 * signf(o1 - o0), C_PONT, PlanLigne.AMB_AIR, 0.0)
			m.quad(qa1, qb1, qb1 + e, qa1 + e, n3 * signf(o1 - o0), C_PONT, PlanLigne.AMB_AIR, 0.0)
			ponts.append([qa0, qb0, o0, o1])


## Bas des murs d'un bâtiment : jamais dans un ouvrage souterrain.
static func bas_batiment(d: DonneesExterieur, b: Dictionary, bas: float) -> float:
	var p: PackedVector2Array = b["p"]
	var mini := -INF
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		for t in [0.0, 0.5]:
			var v: Vector2 = p[i].lerp(q, float(t))
			mini = maxf(mini, dessus_souterrain(d, v.x, v.y))
	return maxf(bas, mini)


## Arbre de la ville près de la ligne à l'air libre : 0 = à supprimer, sinon facteur (≤ 1) qui
## réduit le houppier pour qu'il n'entre pas dans l'emprise (tablier, tranchée, gabarit).
## `rayon` : rayon du houppier à l'échelle 1 ; `y` : pied de l'arbre.
static func echelle_arbre(d: DonneesExterieur, x: float, z: float, y: float, rayon: float) -> float:
	var ax := d.axe_proche(x, z, 9.0 + rayon)
	if ax.is_empty() or not d.ligne.air_libre(float(ax["pk"])):
		return 1.0
	var libre := float(ax["d"]) - demi_emprise(d.ligne, float(ax["pk"])) - 0.3
	if libre < 0.8:
		return 0.0
	return clampf(libre / rayon, 0.0, 1.0) if libre < rayon else 1.0
