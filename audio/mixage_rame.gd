class_name MixageRame
extends RefCounted
## Calcul du mélange des couches de la rame MP89CC d'après l'état de la conduite.
##
## Utilisé par AudioDirector : calculer() renvoie, pour chaque couche logique, le
## volume (0..1) et la hauteur (pitch_scale) visés, et remplit `evenements` avec les
## sons ponctuels à jouer ([nom, volume, hauteur, délai_s]). Aucun nœud ici : le
## directeur s'occupe des lecteurs, des lieux (tunnel / station / air libre) et des fondus.
##
## Les hauteurs se calculent par rapport à la vitesse de référence de chaque boucle
## (vitesse_ref_kmh du manifeste : vitesse à laquelle l'enregistrement a été fait).

const MS_VERS_KMH: float = 3.6
const ESPACEMENT_JOINTS_M: float = 15.0   # distance entre deux joints de barre de guidage
const EMPATTEMENT_BOGIE_M: float = 2.0    # le 2e essieu du bogie repasse sur le même joint
const COMPRESSEUR_REPOS_S: float = 45.0   # temps entre deux cycles du compresseur
const COMPRESSEUR_MARCHE_S: float = 9.0
const RAYON_CRISSEMENT_M: float = 400.0   # crissement en dessous de ce rayon
const RAYON_CRISSEMENT_MAX_M: float = 80.0  # crissement maximal à ce rayon
const DELAI_AIR_ARRET_S: float = 1.2      # détente d'air après l'immobilisation

## Sons ponctuels à jouer après calculer() : [nom, volume, hauteur, délai (s)].
var evenements: Array = []
var _refs: Dictionary = {}
var _distance_joint: float = 0.0
var _compresseur_attente: float = 20.0
var _compresseur_restant: float = 0.0
var _fin_arret_armee: bool = false
var _air_arret_armee: bool = false
var _air_depart_arme: bool = true   # rame immobilisée freins serrés au lancement
var _temps_immobile: float = 0.0
var _urgence_prec: bool = false
var _hasard: RandomNumberGenerator = RandomNumberGenerator.new()


## refs : nom de couche -> vitesse de référence (km/h) lue dans le manifeste.
func _init(refs: Dictionary) -> void:
	_refs = refs
	_hasard.seed = 1989


## Renvoie {couche: [volume, hauteur]} pour l'état donné (voir docs/contrats/audio.md).
func calculer(etat: Dictionary, delta: float) -> Dictionary:
	evenements.clear()
	var v: float = maxf(0.0, float(etat.get("vitesse_ms", 0.0)))
	var kmh: float = v * MS_VERS_KMH
	var traction: float = clampf(float(etat.get("effort_traction", 0.0)), 0.0, 1.0)
	var frein: float = clampf(float(etat.get("effort_frein", 0.0)), 0.0, 1.0)
	var urgence: bool = bool(etat.get("urgence", false))
	var rayon: float = float(etat.get("rayon_courbe_m", 0.0))
	var arret: bool = bool(etat.get("arret", false)) or v < 0.05
	var f_vitesse: float = clampf(kmh / 70.0, 0.0, 1.0)
	var roule: float = 0.0 if arret else 1.0
	var c: Dictionary = {}

	# Roulement des pneus : médium (enregistré en croisière), grave (enregistré à basse vitesse).
	c["roulement_pneus"] = [roule * smoothstep(3.0, 30.0, kmh) * (0.3 + 0.7 * f_vitesse),
			_hauteur(kmh, "roulement_pneus", 0.45, 1.35)]
	c["roulement_pneus_grave"] = [roule * smoothstep(0.3, 6.0, kmh)
			* (1.0 - 0.5 * smoothstep(35.0, 65.0, kmh)),
			_hauteur(kmh, "roulement_pneus_grave", 0.35, 1.8)]

	# Courbe : crissement et roues de guidage plus présentes.
	var courbe: float = 0.0
	if rayon > 0.0 and rayon < RAYON_CRISSEMENT_M:
		var plage: float = RAYON_CRISSEMENT_M - RAYON_CRISSEMENT_MAX_M
		courbe = clampf((RAYON_CRISSEMENT_M - rayon) / plage, 0.0, 1.0)
	c["roues_guidage"] = [roule * smoothstep(5.0, 25.0, kmh) * (0.6 + 0.4 * courbe),
			_hauteur(kmh, "roues_guidage", 0.5, 1.8)]
	c["crissement_courbe"] = [courbe * smoothstep(8.0, 30.0, kmh),
			0.92 + 0.16 * clampf(kmh / 50.0, 0.0, 1.0)]

	# Traction : chant des moteurs (hauteur ∝ vitesse) et porteuse des onduleurs aux bas régimes.
	var t_eff: float = 0.0 if urgence else traction
	c["moteur_traction"] = [t_eff * smoothstep(0.5, 5.0, kmh) * (0.5 + 0.5 * t_eff),
			_hauteur(kmh, "moteur_traction", 0.15, 2.4)]
	var elec: float = 0.0 if urgence else frein * smoothstep(6.0, 14.0, kmh)
	var palier: float = floorf(kmh / 7.0)
	c["moteur_traction_haut"] = [maxf(t_eff, 0.6 * elec) * (1.0 - smoothstep(24.0, 42.0, kmh)),
			clampf(1.0 + 0.06 * palier + 0.02 * (kmh / 7.0 - palier), 1.0, 1.4)]
	# Freinage électrique (récupération) au-dessus de ~10 km/h, puis frein à friction.
	c["freinage_electrique"] = [elec * (0.5 + 0.5 * frein),
			_hauteur(kmh, "freinage_electrique", 0.15, 2.0)]
	var friction: float = 1.0 if urgence else frein * (1.0 - 0.7 * smoothstep(8.0, 20.0, kmh))
	c["freinage"] = [friction * smoothstep(0.3, 4.0, kmh), 0.8 + 0.4 * clampf(kmh / 40.0, 0.0, 1.0)]

	# Ambiances (le directeur choisit tunnel / station / air libre) et auxiliaires de la cabine.
	c["ambiance_quai"] = [1.0, 1.0]
	c["ambiance_tunnel"] = [0.35 + 0.65 * f_vitesse, 0.85 + 0.3 * f_vitesse]
	c["ventilation_cabine"] = [1.0, 1.0]
	c["compresseur"] = [_compresseur(delta), 1.0]

	_joints(v, kmh, delta)
	_air_et_arrets(v, arret, traction, frein, urgence, delta)
	return c


func _hauteur(kmh: float, couche: String, mini: float, maxi: float) -> float:
	return clampf(kmh / maxf(1.0, float(_refs.get(couche, 40.0))), mini, maxi)


func _compresseur(delta: float) -> float:
	if _compresseur_restant > 0.0:
		_compresseur_restant -= delta
	else:
		_compresseur_attente -= delta
		if _compresseur_attente <= 0.0:
			_compresseur_attente = COMPRESSEUR_REPOS_S * _hasard.randf_range(0.8, 1.2)
			_compresseur_restant = COMPRESSEUR_MARCHE_S * _hasard.randf_range(0.8, 1.2)
	return 1.0 if _compresseur_restant > 0.0 else 0.0


## Joints des barres de guidage : chocs légers (pneus), doublés par le 2e essieu du bogie.
func _joints(v: float, kmh: float, delta: float) -> void:
	if kmh < 3.0:
		return
	_distance_joint += v * delta
	if _distance_joint < ESPACEMENT_JOINTS_M:
		return
	_distance_joint -= ESPACEMENT_JOINTS_M
	var force: float = clampf(0.15 + kmh / 150.0, 0.15, 0.5)
	evenements.append(["joint_rail", force, _hasard.randf_range(0.9, 1.1), 0.0])
	var delai: float = EMPATTEMENT_BOGIE_M / v
	if delai < 0.6:
		evenements.append(["joint_rail", force * 0.8, _hasard.randf_range(0.92, 1.08), delai])


## Grincement de fin d'arrêt, détentes d'air (à l'arrêt et au desserrage), urgence.
func _air_et_arrets(v: float, arret: bool, traction: float, frein: float, urgence: bool,
		delta: float) -> void:
	if v > 2.0:
		_fin_arret_armee = true
		_air_arret_armee = true
	if _fin_arret_armee and v < 0.4 and (frein > 0.05 or urgence):
		_fin_arret_armee = false
		evenements.append(["frein_fin_arret", 1.0, 1.0, 0.0])
	_temps_immobile = _temps_immobile + delta if arret else 0.0
	if _air_arret_armee and _temps_immobile > DELAI_AIR_ARRET_S:
		_air_arret_armee = false
		_air_depart_arme = true
		evenements.append(["chuintement_air", 0.8, _hasard.randf_range(0.95, 1.05), 0.0])
	if _air_depart_arme and arret and traction > 0.05:
		_air_depart_arme = false     # desserrage des freins au départ
		evenements.append(["chuintement_air", 1.0, 1.0, 0.0])
	if urgence and not _urgence_prec:
		evenements.append(["urgence", 1.0, 1.0, 0.0])
	_urgence_prec = urgence
