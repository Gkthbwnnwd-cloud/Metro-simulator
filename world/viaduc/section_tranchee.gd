class_name SectionTranchee
extends RefCounted
## Tranchée ouverte (Bel-Air, boulevard de Picpus) et rampes d'entrée ou de sortie de
## tunnel (Bercy, place des Alpes) : voies sur ballast entre deux murs de soutènement
## en pierre dont le haut suit le sol (données IGN, axe.sol) ; chaperon, garde-corps blanc
## à barreaux et trottoir au niveau de la rue. Quand le rail passe au-dessus du sol, le
## mur devient un muret (parapet) dont la face extérieure descend jusqu'au sol.

const DEMI_LARGEUR := 4.3
const H_MIN := 1.0 # hauteur minimale du mur au-dessus du rail (parapet)
const H_MAX := 9.0
const LARGEUR_CHAPERON := 0.45
const LARGEUR_TROTTOIR := 4.0
const LARGEUR_ABORDS := 12.0
const C_MUR := Color(0.7, 0.67, 0.61, 0.125) # MACONNERIE : moellons gris-beige
const C_HERBE_VOIE := Color(0.42, 0.47, 0.3, 0.375) # BETON teinté : ballast envahi d'herbe (Bel-Air)


static func construire(b: Balayage, type: String) -> void:
	var hs := OutilsAirLibre.hauteurs_sol_lisses(b)
	var fond := C_HERBE_VOIE if type == "tranchee" else OutilsAirLibre.C_BALLAST
	b.ruban(Vector2(-DEMI_LARGEUR, SectionVoie.Y_SOL), Vector2(DEMI_LARGEUR, SectionVoie.Y_SOL), Vector2(0, 1), fond)
	SectionVoie.voies(b)
	murs(b, DEMI_LARGEUR, hs, OutilsAirLibre.C_BLANC)


## Deux murs à ±demi : face intérieure du sol de voie au sommet, chaperon, face extérieure
## jusqu'au sol, garde-corps et abords (trottoir puis terre-plein) au niveau de la rue.
static func murs(b: Balayage, demi: float, hs: PackedFloat32Array, c_garde_corps: Color,
		y_bas_interieur: float = SectionVoie.Y_SOL) -> void:
	var haut := PackedFloat32Array()
	var bas := PackedFloat32Array()
	var sol := PackedFloat32Array()
	for i in hs.size():
		var h := clampf(hs[i], H_MIN, H_MAX)
		haut.append(h)
		bas.append(y_bas_interieur)
		sol.append(minf(hs[i], h) + 0.04)
	for s in [-1.0, 1.0]:
		var sg: float = s
		var x := sg * demi
		var xe := sg * (demi + LARGEUR_CHAPERON)
		OutilsAirLibre.mur(b, x, bas, haut, -sg, C_MUR)
		var pa := PackedVector2Array()
		var pb := PackedVector2Array()
		var pc := PackedVector2Array()
		var pd := PackedVector2Array()
		for i in hs.size():
			pa.append(Vector2(x - sg * 0.05, haut[i] + 0.12))
			pb.append(Vector2(xe, haut[i] + 0.12))
			pc.append(Vector2(xe, sol[i]))
			pd.append(Vector2(sg * (demi + LARGEUR_CHAPERON + LARGEUR_TROTTOIR), sol[i]))
		OutilsAirLibre.ruban_var(b, pa, pb, Vector2(0, 1), C_MUR)
		# Face extérieure du chaperon et du mur jusqu'au sol (visible si le rail est en remblai).
		OutilsAirLibre.ruban_var(b, pc, pb, Vector2(sg, 0), C_MUR)
		OutilsAirLibre.ruban_var(b, pc, pd, Vector2(0, 1), OutilsAirLibre.C_TROTTOIR)
		var pe := PackedVector2Array()
		for i in hs.size():
			pe.append(Vector2(sg * (demi + LARGEUR_CHAPERON + LARGEUR_TROTTOIR + LARGEUR_ABORDS), sol[i] - 0.02))
		OutilsAirLibre.ruban_var(b, pd, pe, Vector2(0, 1), OutilsAirLibre.C_ASPHALTE)
		_garde_corps(b, sg * (demi + 0.22), haut, sg, c_garde_corps)
	_reverberes(b, demi, hs)


## Garde-corps à barreaux qui suit le haut du mur (main courante, lisse, barreaux / 0,2 m).
static func _garde_corps(b: Balayage, x: float, haut: PackedFloat32Array, sg: float, c: Color) -> void:
	var lisse_a := PackedVector2Array()
	var lisse_b := PackedVector2Array()
	var main_a := PackedVector2Array()
	var main_b := PackedVector2Array()
	for i in haut.size():
		lisse_a.append(Vector2(x, haut[i] + 0.14))
		lisse_b.append(Vector2(x, haut[i] + 0.22))
		main_a.append(Vector2(x, haut[i] + 1.06))
		main_b.append(Vector2(x, haut[i] + 1.14))
	OutilsAirLibre.ruban_var(b, lisse_a, lisse_b, Vector2(-sg, 0), c)
	OutilsAirLibre.ruban_var(b, main_a, main_b, Vector2(-sg, 0), c)
	for pk in b.multiples(0.2):
		# Haut du mur interpolé entre les tranches (comme la lisse et la main courante) :
		# les barreaux ne flottent pas au-dessus du mur ni ne s'y enfoncent.
		var h := _entre_tranches(b, haut, pk)
		var tf := b.repere(pk)
		var centre := tf.origin + tf.basis.x * x + Vector3.UP * (h + 0.64)
		var epais := Vector2(0.05, 0.5) if fmod(pk, 2.0) < 0.1 else Vector2(0.01, 0.46)
		b.m.panneau(Transform3D(Basis(tf.basis.z, Vector3.UP, -tf.basis.x * sg), centre), epais, c,
				b.plan.ambiance(pk), 0.0)


## Valeur d'un tableau par tranche (b.pks) interpolée au PK.
static func _entre_tranches(b: Balayage, v: PackedFloat32Array, pk: float) -> float:
	var n := b.pks.size()
	for i in n - 1:
		if pk <= b.pks[i + 1] or i == n - 2:
			var t := clampf((pk - b.pks[i]) / maxf(b.pks[i + 1] - b.pks[i], 0.001), 0.0, 1.0)
			return lerpf(v[i], v[i + 1], t)
	return v[0]


## Réverbères des contre-allées, tous les 25 m en quinconce, allumés la nuit.
static func _reverberes(b: Balayage, demi: float, hs: PackedFloat32Array) -> void:
	for pk in b.multiples(25.0, 3.0):
		var i := clampi(int(round((pk - b.pk_a) / maxf(b.pk_b - b.pk_a, 0.01) * float(hs.size() - 1))), 0, hs.size() - 1)
		var sg := 1.0 if int(pk / 25.0) % 2 == 0 else -1.0
		var tf := b.repere(pk)
		var y := clampf(hs[i], H_MIN, H_MAX)
		var pied := tf.origin + tf.basis.x * (sg * (demi + LARGEUR_CHAPERON + 0.5)) + Vector3.UP * minf(hs[i], y)
		OutilsAirLibre.reverbere(b.m, pied, tf.basis.x * sg, 5.0, b.plan.ambiance(pk))
