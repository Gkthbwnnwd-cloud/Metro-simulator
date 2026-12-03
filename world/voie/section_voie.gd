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
const DEMI_PISTE := 0.125
const X_RAIL := 0.7175 # demi-écartement normal 1,435 m
const X_GUIDE := 1.29 # barres de guidage
const Y_GUIDE := Vector2(0.08, 0.18) # barre de guidage : profilé de 10 cm de haut
const ESPACE_TRAVERSES := 1.0
const ESPACE_ISOLATEURS := 4.0

const C_PISTE := Color(0.5, 0.49, 0.47, 0.875) # PISTE (acier patiné, pas de blanc au soleil)
const C_RAIL := Color(0.4, 0.34, 0.3, 0.5) # ACIER (fer rouillé, brun sombre)
const C_BARRE := Color(0.46, 0.46, 0.47, 0.5) # ACIER (barre de guidage et de courant)
const C_TRAVERSE := Color(0.55, 0.45, 0.36, 0.625) # BOIS
const C_ISOLATEUR := Color(0.32, 0.3, 0.27, 0.0) # UNI (résine sombre)


## Profilés continus des deux voies (suivent l'axe 3D : courbes et pentes comprises).
static func voies(b: Balayage) -> void:
	for s in [-1.0, 1.0]:
		var sg: float = s
		var xc := sg * b.plan.ligne.entraxe * 0.5
		for cote in [-1.0, 1.0]:
			var c: float = cote
			var xp := xc + c * X_PISTE
			b.caisson(xp - DEMI_PISTE, xp + DEMI_PISTE, Y_TRAVERSE, 0.0, C_PISTE, 1.0, 0.0, sg)
			var xr := xc + c * X_RAIL
			b.caisson(xr - 0.03, xr + 0.03, Y_TRAVERSE, -0.04, C_RAIL, 1.0, 0.0, sg)
			var xg := xc + c * X_GUIDE
			b.caisson(xg - 0.03, xg + 0.03, Y_GUIDE.x, Y_GUIDE.y, C_BARRE, 1.0, 0.0, sg)
	_traverses(b)
	_isolateurs(b)


## Traverses : dessus + face tournée vers le train qui arrive sur cette voie (8 sommets).
static func _traverses(b: Balayage) -> void:
	for pk in b.multiples(ESPACE_TRAVERSES, 0.5):
		var amb := b.plan.ambiance(pk)
		for s in [-1.0, 1.0]:
			var sg: float = s
			var tf := b.repere_voie(pk, sg)
			var x := tf.basis.x * 1.35
			var z := tf.basis.z * 0.11
			var face := tf.basis.z * sg # la voie 1 (sg = 1) est parcourue vers les PK croissants
			var haut := tf.origin + Vector3.UP * Y_TRAVERSE
			b.m.quad(haut - x - z, haut + x - z, haut + x + z, haut - x + z, Vector3.UP, C_TRAVERSE,
					amb, 0.0, Vector2(0.0, 0.0), Vector2(2.7, 0.22))
			var avant := haut + face * 0.11
			var bas := Vector3.UP * (Y_SOL + 0.04 - Y_TRAVERSE)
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
				var centre := tf.origin + tf.basis.x * (c * X_GUIDE) + Vector3.UP * ((Y_TRAVERSE + Y_GUIDE.x) * 0.5)
				var demi_h := (Y_GUIDE.x - Y_TRAVERSE) * 0.5
				var vers_voie := -tf.basis.x * c
				b.m.panneau(Transform3D(Basis(vers_voie.cross(Vector3.UP), Vector3.UP, face), centre + face * 0.05),
						Vector2(0.05, demi_h), C_ISOLATEUR, amb, 0.0)
				b.m.panneau(Transform3D(Basis(face.cross(Vector3.UP) * -1.0, Vector3.UP, vers_voie), centre + vers_voie * 0.05),
						Vector2(0.05, demi_h), C_ISOLATEUR, amb, 0.0)
