class_name QualiteGraphique
extends RefCounted
## Qualité graphique de la vue 3D (contrat : docs/contrats/rendu.md).
## Niveaux « economie », « normal », « beau » et « auto » (défaut).
## En automatique : départ en « normal » ; moins de 28 images/s pendant 5 s → palier
## inférieur ; plus de 55 images/s pendant 10 s → palier supérieur. Un palier
## intermédiaire « reduit » baisse la distance AVANT la résolution.

const NIVEAUX: Array[String] = ["economie", "normal", "beau", "auto"]
## Paliers du mode automatique, du moins coûteux au plus beau.
const PALIERS: Array[String] = ["economie", "reduit", "normal", "beau"]
const FPS_BAS := 28.0
const FPS_HAUT := 55.0
const DUREE_BAS := 5.0
const DUREE_HAUT := 10.0
const ATTENTE_APRES_CHANGEMENT := 2.0 # s ignorées après un changement (chargements)

## Niveau demandé par le joueur (peut être « auto »).
var niveau := "auto"
## Palier réellement appliqué (jamais « auto »).
var palier := "normal"

var _viewport: Viewport = null
var _monde: Object = null
## Palier le plus haut du mode automatique. Sur téléphone (iPhone, Android), « beau » (MSAA 4×
## sur un écran de densité 3) prend ~100 Mo de mémoire graphique en plus, comptés par Safari
## dans la mémoire de la page : le mode auto s'arrête à « normal » (« beau » reste au choix).
var palier_max_auto := "normal" if OS.has_feature("web_ios") or OS.has_feature("web_android") or OS.has_feature("mobile") else "beau"
var _temps_bas := 0.0
var _temps_haut := 0.0
var _attente := 0.0


## Réglages d'un palier : echelle (résolution 3D), msaa, distance (m), halo,
## brouillard (densité par mètre), relief (cartes de normales).
static func reglages(nom: String) -> Dictionary:
	match nom:
		"beau":
			return {"echelle": 1.0, "msaa": Viewport.MSAA_4X, "distance": 400.0,
				"halo": true, "brouillard": 0.010, "relief": true}
		"reduit":
			# Au moins 300 m : la station doit rester visible au loin (point lumineux).
			return {"echelle": 1.0, "msaa": Viewport.MSAA_2X, "distance": 300.0,
				"halo": true, "brouillard": 0.014, "relief": false}
		"economie":
			return {"echelle": 0.8, "msaa": Viewport.MSAA_DISABLED, "distance": 250.0,
				"halo": false, "brouillard": 0.016, "relief": false}
		_:
			return {"echelle": 1.0, "msaa": Viewport.MSAA_2X, "distance": 350.0,
				"halo": true, "brouillard": 0.012, "relief": true}


## Applique un niveau à la fenêtre principale et au monde (monde peut être null).
func appliquer(p_niveau: String, viewport: Viewport, monde: Monde) -> void:
	niveau = p_niveau if p_niveau in NIVEAUX else "auto"
	_viewport = viewport
	_monde = monde
	_appliquer_palier("normal" if niveau == "auto" else niveau)


## À appeler à chaque image (mode auto). `fps` < 0 : mesure du moteur ;
## les tests passent une valeur simulée. Renvoie vrai si le palier a changé.
func surveiller(delta: float, fps: float = -1.0) -> bool:
	if niveau != "auto":
		return false
	if _attente > 0.0:
		_attente -= delta
		return false
	var mesure := fps if fps >= 0.0 else Engine.get_frames_per_second()
	_temps_bas = _temps_bas + delta if mesure < FPS_BAS else 0.0
	_temps_haut = _temps_haut + delta if mesure > FPS_HAUT else 0.0
	var i := PALIERS.find(palier)
	if _temps_bas >= DUREE_BAS and i > 0:
		_appliquer_palier(PALIERS[i - 1])
		return true
	if _temps_haut >= DUREE_HAUT and i < PALIERS.find(palier_max_auto):
		_appliquer_palier(PALIERS[i + 1])
		return true
	return false


func _appliquer_palier(nom: String) -> void:
	palier = nom
	_temps_bas = 0.0
	_temps_haut = 0.0
	_attente = ATTENTE_APRES_CHANGEMENT
	var r := reglages(nom)
	if _viewport != null:
		_viewport.msaa_3d = r["msaa"]
		_viewport.scaling_3d_scale = r["echelle"]
		var monde3d := _viewport.find_world_3d()
		if monde3d != null and monde3d.environment != null:
			monde3d.environment.glow_enabled = r["halo"]
	var distance: float = r["distance"]
	if _monde != null and _monde.has_method("definir_distance"):
		_monde.call("definir_distance", distance)
	# Fondu au noir un peu avant la fin des morceaux chargés.
	EclairageMonde.appliquer_qualite(r["halo"], r["brouillard"], r["relief"], distance * 0.95)
