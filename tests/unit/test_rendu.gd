extends "res://tests/test_case.gd"
## Tests du rendu sans affichage : matériau, paramètres du shader, textures
## (présence, mipmaps à l'import), qualité graphique et mode automatique.

const PARAMS_ATTENDUS: Array[String] = [
	"tex_maconnerie", "tex_maconnerie_n", "tex_carrelage", "tex_carrelage_n",
	"tex_beton", "tex_acier", "tex_bois", "tex_dalles", "tex_piste",
	"lampes", "brouillard_densite", "distance_visible", "relief",
]


func test_materiau_se_charge() -> void:
	var m := EclairageMonde.materiau()
	verifier(m != null, "matériau créé")
	verifier(m.shader != null, "shader chargé")
	verifier(m == EclairageMonde.materiau(), "matériau unique et partagé")
	if m.shader != null:
		verifier_egal(m.shader.get_mode(), Shader.MODE_SPATIAL, "shader spatial")


func test_parametres_du_shader() -> void:
	var m := EclairageMonde.materiau()
	if m.shader == null:
		verifier(false, "shader absent")
		return
	var noms: Array[String] = []
	for u in m.shader.get_shader_uniform_list():
		noms.append(str(u["name"]))
	for p in PARAMS_ATTENDUS:
		verifier(p in noms, "le shader déclare « %s »" % p)
	var code := m.shader.code
	for g in EclairageMonde.globaux():
		verifier(code.contains("global uniform") and code.contains(str(g)), "global %s utilisé" % g)
	verifier(code.contains("filter_linear_mipmap_anisotropic"), "filtrage anisotrope")
	verifier(code.contains("repeat_enable"), "textures répétées")
	verifier(code.contains("hint_normal"), "cartes de normales")


func test_textures_presentes_avec_mipmaps() -> void:
	var m := EclairageMonde.materiau()
	for param in EclairageMonde.TEXTURES:
		var chemin: String = EclairageMonde.DOSSIER_TEXTURES + str(EclairageMonde.TEXTURES[param]) + ".png"
		verifier(ResourceLoader.exists(chemin), "texture présente : " + chemin)
		var tex := m.get_shader_parameter(param) as Texture2D
		verifier(tex != null, "texture reliée au paramètre " + str(param))
		if tex != null:
			var w := tex.get_width()
			verifier(w > 0 and (w & (w - 1)) == 0, "%s : largeur puissance de 2 (%d)" % [chemin, w])
			var img := tex.get_image()
			if img != null:
				verifier(img.has_mipmaps(), "%s : mipmaps présents" % chemin)
		# Réglage d'import : mipmaps demandés (sinon flou/scintillement au loin).
		var imp := ConfigFile.new()
		var err := imp.load(chemin + ".import")
		verifier_egal(err, OK, "fichier d'import lisible : " + chemin)
		if err == OK:
			verifier_egal(imp.get_value("params", "mipmaps/generate", false), true, chemin + " : mipmaps à l'import")


func test_lampes() -> void:
	var m := EclairageMonde.materiau()
	EclairageMonde.regler_lampes(PackedVector3Array([Vector3(1, 2, 3), Vector3(4, 5, 6)]))
	var t: PackedVector3Array = m.get_shader_parameter("lampes")
	verifier_egal(t.size(), EclairageMonde.NB_LAMPES, "toujours 8 lampes")
	if t.size() == EclairageMonde.NB_LAMPES:
		verifier_egal(t[1], Vector3(4, 5, 6), "deuxième lampe")
		verifier_egal(t[7], EclairageMonde.LAMPE_ABSENTE, "place vide éteinte")
	var trop := PackedVector3Array()
	for i in 12:
		trop.append(Vector3(i, 0, 0))
	EclairageMonde.regler_lampes(trop)
	t = m.get_shader_parameter("lampes")
	verifier_egal(t.size(), EclairageMonde.NB_LAMPES, "au plus 8 lampes")
	EclairageMonde.regler_lampes(PackedVector3Array())


func test_regler_parametre_materiau() -> void:
	EclairageMonde.regler("brouillard_densite", 0.02)
	verifier_proche(float(EclairageMonde.materiau().get_shader_parameter("brouillard_densite")), 0.02, 1e-6, "brouillard réglé")
	EclairageMonde.regler("brouillard_densite", 0.012)


func test_environnement() -> void:
	var e := EclairageMonde.creer_environnement("normal")
	verifier_egal(e.background_mode, Environment.BG_COLOR, "fond uni")
	verifier_egal(e.background_color, Color(0, 0, 0), "fond noir")
	verifier(e.glow_enabled, "halo en normal")
	verifier(e.glow_hdr_threshold >= 1.0, "seuil du halo haut (pas de voile)")
	verifier(not e.fog_enabled, "brouillard calculé dans le shader")
	verifier(not EclairageMonde.creer_environnement("economie").glow_enabled, "pas de halo en économie")
	verifier(not EclairageMonde.creer_environnement(true).glow_enabled, "ancien appel accepté")


func test_reglages_des_niveaux() -> void:
	var beau := QualiteGraphique.reglages("beau")
	var normal := QualiteGraphique.reglages("normal")
	var eco := QualiteGraphique.reglages("economie")
	verifier_egal(beau["msaa"], Viewport.MSAA_4X, "beau : MSAA 4×")
	verifier_egal(normal["msaa"], Viewport.MSAA_2X, "normal : MSAA 2×")
	verifier_egal(eco["msaa"], Viewport.MSAA_DISABLED, "économie : sans MSAA")
	verifier_proche(beau["echelle"], 1.0, 1e-6, "beau : 100 %")
	verifier_proche(eco["echelle"], 0.8, 1e-6, "économie : 80 %")
	verifier_proche(beau["distance"], 400.0, 1e-3, "beau : 400 m")
	verifier_proche(normal["distance"], 350.0, 1e-3, "normal : 350 m")
	verifier_proche(eco["distance"], 250.0, 1e-3, "économie : 250 m")
	verifier(not eco["halo"] and normal["halo"], "halo selon le niveau")


func test_appliquer_au_viewport() -> void:
	var vp := SubViewport.new()
	var q := QualiteGraphique.new()
	q.appliquer("economie", vp, null)
	verifier_egal(vp.msaa_3d, Viewport.MSAA_DISABLED, "MSAA coupé")
	verifier_proche(vp.scaling_3d_scale, 0.8, 1e-4, "résolution 80 %")
	verifier_proche(float(EclairageMonde.materiau().get_shader_parameter("relief")), 0.0, 1e-6, "relief coupé")
	q.appliquer("beau", vp, null)
	verifier_egal(vp.msaa_3d, Viewport.MSAA_4X, "MSAA 4×")
	verifier_proche(vp.scaling_3d_scale, 1.0, 1e-4, "pleine résolution")
	q.appliquer("auto", vp, null)
	verifier_egal(q.palier, "normal", "auto démarre en normal")
	verifier_egal(vp.msaa_3d, Viewport.MSAA_2X, "auto : MSAA 2×")
	vp.free()


func test_auto_descend_en_economie() -> void:
	var vp := SubViewport.new()
	var q := QualiteGraphique.new()
	q.appliquer("auto", vp, null)
	# 2 s de FPS bas : rien ne change encore.
	for i in 120:
		q.surveiller(1.0 / 60.0, 20.0)
	verifier_egal(q.palier, "normal", "pas de changement trop rapide")
	# D'abord la distance (palier « reduit »), puis la résolution (« economie »).
	for i in 60 * 30:
		q.surveiller(1.0 / 60.0, 20.0)
		if q.palier == "reduit":
			verifier_proche(vp.scaling_3d_scale, 1.0, 1e-4, "la distance baisse avant la résolution")
	verifier_egal(q.palier, "economie", "FPS bas → économie")
	verifier_proche(vp.scaling_3d_scale, 0.8, 1e-4, "économie : 80 %")
	# Puis remonte quand tout va bien.
	for i in 60 * 15:
		q.surveiller(1.0 / 60.0, 60.0)
	verifier(q.palier != "economie", "FPS hauts → remontée")
	vp.free()


## Sur téléphone, le mode auto ne monte jamais en « beau » (mémoire graphique de Safari).
func test_auto_plafond_telephone() -> void:
	var q := QualiteGraphique.new()
	q.appliquer("auto", null, null)
	q.palier_max_auto = "normal"
	for i in 60 * 30:
		q.surveiller(1.0 / 60.0, 60.0)
	verifier_egal(q.palier, "normal", "auto plafonné à normal sur téléphone")
	q.palier_max_auto = "beau"
	for i in 60 * 15:
		q.surveiller(1.0 / 60.0, 60.0)
	verifier_egal(q.palier, "beau", "ordinateur : peut monter en beau")


func test_niveau_fixe_ne_bouge_pas() -> void:
	var q := QualiteGraphique.new()
	q.appliquer("beau", null, null)
	for i in 60 * 20:
		q.surveiller(1.0 / 60.0, 10.0)
	verifier_egal(q.palier, "beau", "niveau choisi par le joueur respecté")
	q.appliquer("normal", null, null)
