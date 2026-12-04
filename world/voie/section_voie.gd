class_name SectionVoie
extends RefCounted
## Voie du métro sur pneus (deux voies côte à côte), en tunnel comme en station :
## - deux pistes de roulement (PISTE) sous les pneus porteurs ;
## - deux rails de sécurité en fer (ACIER), entre les pistes, un peu plus bas
##   (ils ne portent la rame qu'en cas de crevaison) ;
## - deux barres de guidage latérales (ACIER) sur isolateurs (elles portent aussi le courant) ;
## - traverses en bois (BOIS) tous les mètres, sur le sol de voie en béton (BETON).
## Repère du profil : y = 0 au dessus des pistes (niveau « rail » des données).

const Y_SOL := -0.30 # sol de voie (radier)
const Y_TRAVERSE := -0.18 # dessus des traverses
const X_PISTE := 0.99 # demi-écartement des pistes (axe de piste)
const DEMI_PISTE := 0.115 # semelle de 23 cm sous le pneu porteur
const EP_SEMELLE := 0.02 # épaisseur de la semelle (le reste du profilé est une âme sombre)
const DEMI_AME := 0.012
const X_RAIL := 0.7175 # demi-écartement normal 1,435 m
const DEMI_CHAMPIGNON := 0.031 # champignon de rail Vignole (≈ 62 mm)
const Y_RAIL := -0.04 # dessus du rail de sécurité (plus bas que la piste)
const X_GUIDE := 1.29 # barres de guidage (face de contact des galets)
const Y_GUIDE := Vector2(0.08, 0.18) # barre de guidage : profilé de 10 cm de haut
const DEMI_GUIDE := 0.03
const ESPACE_TRAVERSES := 1.0
const ESPACE_ISOLATEURS := 4.0
const DEMI_TRAVERSE := 0.11 # traverse de 22 cm de large

## Teintes (sources : docs/ligne6/recherche_nation.md, photos Commons des voies de la ligne 6) :
## acier patiné gris foncé, champignons et faces de contact à peine plus clairs, traverses
## de béton / bois encrassées presque noires, isolateurs en résine sombre.
const C_PISTE := Color(0.36, 0.355, 0.35, 0.875) # PISTE : dessus usé par les pneus
const C_PISTE_FLANC := Color(0.13, 0.12, 0.11, 0.5) # ACIER : âme et flancs, encrassés
const C_RAIL := Color(0.3, 0.26, 0.23, 0.5) # ACIER : champignon du rail de sécurité (peu roulé)
const C_RAIL_FLANC := Color(0.16, 0.13, 0.11, 0.5) # ACIER rouillé
const C_BARRE := Color(0.26, 0.26, 0.27, 0.5) # ACIER : face de contact des galets de guidage
const C_BARRE_FLANC := Color(0.12, 0.12, 0.13, 0.5) # ACIER : dessus et dos de la barre
const C_TRAVERSE := Color(0.24, 0.21, 0.18, 0.625) # BOIS encrassé (sombre, comme sur les photos)
const C_ISOLATEUR := Color(0.2, 0.19, 0.17, 0.0) # UNI (résine sombre)


## Profilés continus des deux voies (suivent l'axe 3D : courbes et pentes comprises).
static func voies(b: Balayage) -> void:
	for s in [-1.0, 1.0]:
		var sg: float = s
		var xc := sg * b.plan.ligne.entraxe * 0.5
		for cote in [-1.0, 1.0]:
			var c: float = cote
			# Piste : semelle mince (dessus clair, chants sombres) sur une âme sombre.
			var xp := xc + c * X_PISTE
			b.caisson(xp - DEMI_PISTE, xp + DEMI_PISTE, -EP_SEMELLE, 0.0, C_PISTE, 1.0, 0.0, sg)
			b.caisson(xp - DEMI_AME, xp + DEMI_AME, Y_TRAVERSE, -EP_SEMELLE, C_PISTE_FLANC, 1.0, 0.0, sg)
			# Rail de sécurité : champignon puis âme plus mince.
			var xr := xc + c * X_RAIL
			b.caisson(xr - DEMI_CHAMPIGNON, xr + DEMI_CHAMPIGNON, Y_RAIL - 0.04, Y_RAIL, C_RAIL, 1.0, 0.0, sg)
			b.caisson(xr - 0.009, xr + 0.009, Y_TRAVERSE, Y_RAIL - 0.04, C_RAIL_FLANC, 1.0, 0.0, sg)
			# Barre de guidage (et d'alimentation 750 V) : face de contact tournée vers la voie.
			var xg := xc + c * X_GUIDE
			var x_int := xg - c * DEMI_GUIDE
			var x_ext := xg + c * DEMI_GUIDE
			b.ruban(Vector2(x_int, Y_GUIDE.x), Vector2(x_int, Y_GUIDE.y), Vector2(-c, 0), C_BARRE, 1.0, 0.0, sg)
			b.ruban(Vector2(x_int, Y_GUIDE.y), Vector2(x_ext, Y_GUIDE.y), Vector2(0, 1), C_BARRE_FLANC, 1.0, 0.0, sg)
			b.ruban(Vector2(x_ext, Y_GUIDE.x), Vector2(x_ext, Y_GUIDE.y), Vector2(c, 0), C_BARRE_FLANC, 1.0, 0.0, sg)
	_traverses(b)
	_isolateurs(b)


## Traverses : dessus et les deux grandes faces (mêmes teintes et mêmes normales des deux
## côtés : une voie ne paraît plus claire et l'autre sombre selon le sens de marche).
static func _traverses(b: Balayage) -> void:
	for pk in b.multiples(ESPACE_TRAVERSES, 0.5):
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var tf := b.repere_voie(pk, sg)
			var x := tf.basis.x * 1.35
			var z := tf.basis.z * DEMI_TRAVERSE
			var haut := tf.origin + Vector3.UP * Y_TRAVERSE
			b.m.quad(haut - x - z, haut + x - z, haut + x + z, haut - x + z, Vector3.UP, C_TRAVERSE,
					amb, 0.0, Vector2(0.0, 0.0), Vector2(2.7, 0.22))
			var bas := Vector3.UP * (Y_SOL + 0.04 - Y_TRAVERSE)
			for f in [-1.0, 1.0]:
				var face := tf.basis.z * float(f)
				var avant := haut + face * DEMI_TRAVERSE
				b.m.quad(avant - x + bas, avant + x + bas, avant + x, avant - x, face, C_TRAVERSE,
						amb, 0.0, Vector2(0.0, 0.0), Vector2(2.7, 0.08))


## Isolateurs (supports) des barres de guidage : deux faces visibles, 8 sommets.
static func _isolateurs(b: Balayage) -> void:
	for pk in b.multiples(ESPACE_ISOLATEURS, 1.5):
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var tf := b.repere_voie(pk, sg)
			var face := tf.basis.z * sg
			for cote in [-1.0, 1.0]:
				var c: float = cote
				var centre := tf.origin + tf.basis.x * (c * (X_GUIDE + DEMI_GUIDE)) + Vector3.UP * ((Y_TRAVERSE + Y_GUIDE.x) * 0.5)
				var demi_h := (Y_GUIDE.x - Y_TRAVERSE) * 0.5
				var vers_voie := -tf.basis.x * c
				b.m.panneau(Transform3D(Basis(vers_voie.cross(Vector3.UP), Vector3.UP, face), centre + face * 0.05),
						Vector2(0.05, demi_h), C_ISOLATEUR, amb, 0.0)
				b.m.panneau(Transform3D(Basis(face.cross(Vector3.UP) * -1.0, Vector3.UP, vers_voie), centre + vers_voie * 0.05),
						Vector2(0.05, demi_h), C_ISOLATEUR, amb, 0.0)
