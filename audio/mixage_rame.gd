class_name MixageRame
extends RefCounted
## Calcul du mélange des couches de la rame MP89CC (ligne 6) d'après l'état de la conduite.
##
## Utilisé par AudioDirector : calculer() renvoie, pour chaque couche logique, le
## volume (0..1) et la hauteur (pitch_scale) visés, et remplit `evenements` avec les
## sons ponctuels à jouer ([nom, volume, hauteur, délai_s]). Aucun nœud ici : le
## directeur s'occupe des lecteurs, des lieux (tunnel / station / air libre) et des fondus.
##
## Les hauteurs se calculent par rapport à la vitesse de référence de chaque boucle
## (vitesse_ref_kmh du manifeste : vitesse à laquelle l'enregistrement a été fait).

const MS_VERS_KMH: float = 3.6
const ESPACEMENT_JOINTS_M: float = 15.0   # joints des pistes et des barres de guidage (estimé)
const EMPATTEMENT_BOGIE_M: float = 2.0    # le 2e essieu du bogie repasse sur le même joint
const ENTRAXE_BOGIES_M: float = 10.0      # bogie arrière de la 1re voiture (estimé, voiture ≈ 15 m)
## Motif d'un joint sous la voiture de tête : [distance après le 1er essieu (m), force relative]
## → « ta-tac … ta-tac », de plus en plus loin de la cabine donc plus faible.
const MOTIF_BOGIES: Array = [[0.0, 1.0], [2.0, 0.8], [10.0, 0.42], [12.0, 0.36]]
const DELAI_MAX_MOTIF_S: float = 1.5      # au-delà (très basse vitesse), le motif est raccourci
## Aiguilles : les roues de sécurité en acier touchent les rails (lames, cœur) ; le frotteur
## quitte la barre de guidage, interrompue sur l'appareil (lacune) puis la retrouve.
const ZONE_AIGUILLE_M: float = 10.0       # demi-longueur de la zone où l'acier roule sur le rail
const FONDU_AIGUILLE_M: float = 6.0
const COMPRESSEUR_REPOS_S: float = 45.0   # temps entre deux cycles du compresseur
const COMPRESSEUR_MARCHE_S: float = 9.0
const RAYON_CRISSEMENT_M: float = 400.0   # crissement en dessous de ce rayon
const RAYON_CRISSEMENT_MAX_M: float = 80.0  # crissement maximal à ce rayon
const DELAI_AIR_ARRET_S: float = 1.2      # détente d'air après l'immobilisation
## Roulement : niveau qui monte avec la vitesse (bruit de roulement ≈ 25-30 dB de 10 à 70 km/h
## sur rail ; sur pneus un peu moins) : amplitude = BASE + (1 - BASE) × (v / V_PLEIN)^EXPOSANT.
const ROULEMENT_BASE: float = 0.18
const ROULEMENT_V_PLEIN_KMH: float = 70.0
const ROULEMENT_EXPOSANT: float = 1.15
const ROULEMENT_MAX: float = 0.65          # marge : joints au-dessus du roulement, limiteur au repos
## Grave de caisse et de bogie (30-260 Hz) : un haut-parleur de téléphone ne le rend pas ; on
## le garde discret pour laisser la place (et la marge du limiteur) aux joints et au roulement.
const GRAVE_FACTEUR: float = 0.45
## Survitesse : au-delà de la limite (+ marge), grondement, vibrations, rails qui hurlent.
const SURVITESSE_DEBUT_KMH: float = 2.0   # km/h au-dessus de la limite où ça commence
const SURVITESSE_PLEINE_KMH: float = 15.0 # km/h au-dessus de la limite où c'est au maximum
const LIMITE_DEFAUT_KMH: float = 80.0     # sans limite connue : vitesse maximale de la MP89
const HAUTEUR_MIN: float = 0.6            # étirement maximal d'un enregistrement (pitch_scale)
const HAUTEUR_MAX: float = 1.6
## Enregistrements du roulement, du plus lent au plus rapide (vitesse_ref_kmh croissante).
const ROULEMENTS: Array = [
	"roulement_pneus_lent", "roulement_pneus_moyen", "roulement_pneus_rapide",
]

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
var _pk_prec: float = NAN
## Aiguilles de la voie parcourue : [{pk (pointe), pk_coeur}] (BranchementTrafic, via le directeur).
var aiguilles: Array = []
## 0..1 : la rame roule trop vite (au-delà de la limite) ; lu par les tests et la caméra.
var survitesse: float = 0.0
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
	# Au-delà de 50 km/h, rails, joints, courbes et souffle montent nettement.
	var f_haut: float = smoothstep(45.0, 85.0, kmh)
	var roule: float = 0.0 if arret else 1.0
	var c: Dictionary = {}
	var limite: float = float(etat.get("limite_kmh", LIMITE_DEFAUT_KMH))
	survitesse = 0.0 if arret else smoothstep(SURVITESSE_DEBUT_KMH, SURVITESSE_PLEINE_KMH, kmh - limite)

	# Roulement des pneus : trois enregistrements (lent, moyen, rapide) en fondu selon la
	# vitesse ; chacun n'est étiré qu'entre 0,6 et 1,6 (au-delà, un son « grogne »).
	# Le niveau monte avec la vitesse sur toute la plage (doux à 10 km/h, fort à 70).
	var roulement: float = roule * smoothstep(1.5, 12.0, kmh) * niveau_roulement(kmh)
	var poids: Dictionary = _poids_vitesse(kmh, ROULEMENTS)
	for nom in ROULEMENTS:
		c[nom] = [roulement * float(poids[nom]), _hauteur(kmh, nom)]
	c["roulement_pneus_grave"] = [roule * GRAVE_FACTEUR * smoothstep(2.0, 20.0, kmh)
			* (1.0 - 0.35 * smoothstep(45.0, 70.0, kmh)), _hauteur(kmh, "roulement_pneus_grave")]
	# Survitesse : grondement fort et vibrations de la caisse (claquements des panneaux).
	c["grondement_survitesse"] = [roule * survitesse * smoothstep(10.0, 30.0, kmh),
			clampf(0.9 + 0.012 * (kmh - limite), 0.9, 1.35)]

	# Courbe : crissement ; « rails » (roues de guidage sur les barres) toujours bien présents.
	var courbe: float = 0.0
	if rayon > 0.0 and rayon < RAYON_CRISSEMENT_M:
		var plage: float = RAYON_CRISSEMENT_M - RAYON_CRISSEMENT_MAX_M
		courbe = clampf((RAYON_CRISSEMENT_M - rayon) / plage, 0.0, 1.0)
	# Trop vite en courbe (accélération latérale au-delà de 0,65 m/s²) : crissement violent.
	var exces_courbe: float = 0.0
	if rayon > 0.0:
		exces_courbe = clampf((v * v / rayon - 0.65) / 1.5, 0.0, 1.0)
	# Rails (roues de guidage sur les barres, contact pneu-piste) : montent avec la vitesse,
	# hurlent en survitesse.
	c["roues_guidage"] = [roule * smoothstep(4.0, 22.0, kmh)
			* minf(1.0, 0.35 + 0.5 * f_vitesse + 0.15 * courbe + 0.3 * f_haut + 0.3 * survitesse),
			_hauteur(kmh, "roues_guidage")]
	# Courbe : crissement selon le rayon ; grincements violents si la courbe est prise trop
	# vite (accélération latérale) ou en survitesse dans une courbe.
	var crisse: float = maxf(courbe * smoothstep(8.0, 30.0, kmh) * (0.4 + 0.6 * f_haut), exces_courbe)
	crisse = maxf(crisse, survitesse * minf(1.0, courbe * 1.5))
	c["crissement_courbe"] = [crisse, 0.92 + 0.16 * clampf(kmh / 50.0, 0.0, 1.0)
			+ 0.12 * exces_courbe + 0.08 * survitesse]
	c["vent_tunnel"] = [roule * smoothstep(25.0, 80.0, kmh), 0.85 + 0.35 * f_haut]
	# Viaduc : le tablier métallique gronde (le directeur ne le laisse passer que sur un viaduc).
	c["vibration_viaduc"] = [roule * smoothstep(5.0, 45.0, kmh), clampf(0.8 + 0.4 * f_vitesse, 0.6, 1.6)]
	# Aiguilles : roues de sécurité en acier sur les rails (seul contact acier-acier de la ligne).
	var pk: float = float(etat.get("pk", NAN))
	c["roulement_fer"] = [roule * _zone_aiguille(pk) * smoothstep(1.0, 12.0, kmh), _hauteur(kmh, "roulement_fer")]

	# Traction : chant des moteurs (hauteur ∝ vitesse) et porteuse des onduleurs aux bas régimes.
	var t_eff: float = 0.0 if urgence else traction
	# Chant des moteurs enregistré vers 23 km/h : utilisé de ~10 à ~40 km/h seulement
	# (hauteur 0,6..1,6) ; aux bas régimes, la porteuse des onduleurs prend le relais.
	c["moteur_traction"] = [t_eff * smoothstep(6.0, 14.0, kmh) * (1.0 - smoothstep(32.0, 42.0, kmh))
			* (0.5 + 0.5 * t_eff), _hauteur(kmh, "moteur_traction")]
	var elec: float = 0.0 if urgence else frein * smoothstep(6.0, 14.0, kmh)
	var palier: float = floorf(kmh / 7.0)
	c["moteur_traction_haut"] = [maxf(t_eff, 0.6 * elec) * (1.0 - smoothstep(24.0, 42.0, kmh)),
			clampf(1.0 + 0.06 * palier + 0.02 * (kmh / 7.0 - palier), 1.0, 1.4)]
	# Freinage électrique (récupération) au-dessus de ~10 km/h, puis frein à friction.
	c["freinage_electrique"] = [elec * (0.5 + 0.5 * frein) * smoothstep(18.0, 28.0, kmh),
			_hauteur(kmh, "freinage_electrique")]
	var friction: float = 1.0 if urgence else frein * (1.0 - 0.7 * smoothstep(18.0, 28.0, kmh))
	c["freinage"] = [friction * smoothstep(0.2, 7.0, kmh), 0.8 + 0.4 * clampf(kmh / 40.0, 0.0, 1.0)]

	# Ambiances (le directeur choisit tunnel / station / air libre) et auxiliaires de la cabine.
	c["ambiance_quai"] = [1.0, 1.0]
	c["ambiance_tunnel"] = [0.35 + 0.65 * f_vitesse, 0.9 + 0.2 * f_vitesse]
	c["ambiance_viaduc"] = [1.0, 1.0]
	c["ventilation_cabine"] = [1.0, 1.0]
	c["compresseur"] = [_compresseur(delta), 1.0]

	_joints(v, kmh, delta)
	_aiguilles(pk, v, kmh)
	_air_et_arrets(v, arret, traction, frein, urgence, delta)
	return c


## pitch_scale = v / v_ref, borné à HAUTEUR_MIN..HAUTEUR_MAX (0,6..1,6).
func _hauteur(kmh: float, couche: String) -> float:
	return clampf(kmh / maxf(1.0, float(_refs.get(couche, 40.0))), HAUTEUR_MIN, HAUTEUR_MAX)


## Poids (fondu à puissance constante) de chaque enregistrement selon la vitesse :
## interpolation sur log(vitesse) entre les vitesses de référence voisines.
func _poids_vitesse(kmh: float, noms: Array) -> Dictionary:
	var poids: Dictionary = {}
	var refs: Array = []
	for nom in noms:
		poids[nom] = 0.0
		refs.append(float(_refs.get(nom, 40.0)))
	var v: float = maxf(kmh, 1.0)
	if v <= refs[0]:
		poids[noms[0]] = 1.0
		return poids
	for i in range(refs.size() - 1):
		if v <= refs[i + 1]:
			var k: float = log(v / refs[i]) / log(refs[i + 1] / refs[i])
			poids[noms[i]] = cos(k * PI * 0.5)
			poids[noms[i + 1]] = sin(k * PI * 0.5)
			return poids
	poids[noms[noms.size() - 1]] = 1.0
	return poids


func _compresseur(delta: float) -> float:
	if _compresseur_restant > 0.0:
		_compresseur_restant -= delta
	else:
		_compresseur_attente -= delta
		if _compresseur_attente <= 0.0:
			_compresseur_attente = COMPRESSEUR_REPOS_S * _hasard.randf_range(0.8, 1.2)
			_compresseur_restant = COMPRESSEUR_MARCHE_S * _hasard.randf_range(0.8, 1.2)
	return 1.0 if _compresseur_restant > 0.0 else 0.0


## Hauteur (pitch_scale) d'un choc de joint : plus la rame va vite, plus le choc est sec et
## aigu (le pneu frappe plus fort, temps de contact plus court) ; encore plus en survitesse.
static func hauteur_joint(kmh: float) -> float:
	return clampf(0.8 + 0.5 * kmh / 70.0, 0.8, 1.5)


## Force (volume) d'un choc de joint : doux à basse vitesse, fort à grande vitesse.
static func force_joint(kmh: float) -> float:
	return clampf(0.22 + 0.78 * kmh / 70.0, 0.22, 1.0)


## Amplitude du roulement (0..1) selon la vitesse : monte sur toute la plage 0-70 km/h.
static func niveau_roulement(kmh: float) -> float:
	var k: float = clampf(kmh / ROULEMENT_V_PLEIN_KMH, 0.0, 1.0)
	return ROULEMENT_MAX * (ROULEMENT_BASE + (1.0 - ROULEMENT_BASE) * pow(k, ROULEMENT_EXPOSANT))


## Intervalle (s) entre deux joints : il raccourcit avec la vitesse (rythme ∝ vitesse).
static func intervalle_joints(kmh: float) -> float:
	return ESPACEMENT_JOINTS_M / maxf(kmh / MS_VERS_KMH, 0.01)


## Joints des pistes et des barres de guidage : chocs sourds (pneus), au rythme de la
## vitesse, avec le motif des essieux et des bogies de la voiture de tête.
func _joints(v: float, kmh: float, delta: float) -> void:
	if kmh < 3.0:
		return
	_distance_joint += v * delta
	if _distance_joint < ESPACEMENT_JOINTS_M:
		return
	_distance_joint -= ESPACEMENT_JOINTS_M
	_motif("joint_piste", force_joint(kmh) * (1.0 + 0.25 * survitesse), v, kmh)


## Un choc répété par les essieux du bogie avant puis du bogie arrière de la voiture de tête.
func _motif(nom: String, force: float, v: float, kmh: float) -> void:
	var h: float = hauteur_joint(kmh)
	for m in MOTIF_BOGIES:
		var delai: float = float(m[0]) / maxf(v, 0.01)
		if delai > DELAI_MAX_MOTIF_S:
			break
		evenements.append([nom, force * float(m[1]), h * _hasard.randf_range(0.97, 1.03), delai])


## 0..1 : la tête est sur une aiguille (roues de sécurité en acier sur les rails).
func _zone_aiguille(pk: float) -> float:
	if is_nan(pk):
		return 0.0
	var z: float = 0.0
	for a in aiguilles:
		var debut: float = minf(float(a["pk"]), float(a.get("pk_coeur", a["pk"])))
		var fin: float = maxf(float(a["pk"]), float(a.get("pk_coeur", a["pk"])))
		var d: float = maxf(0.0, maxf(debut - ZONE_AIGUILLE_M - pk, pk - fin - ZONE_AIGUILLE_M))
		z = maxf(z, 1.0 - smoothstep(0.0, FONDU_AIGUILLE_M, d))
	return z


## Chocs d'aiguille (pointe des lames, cœur) et frotteur qui quitte / retrouve la barre.
func _aiguilles(pk: float, v: float, kmh: float) -> void:
	if is_nan(pk) or is_nan(_pk_prec) or kmh < 1.0 or absf(pk - _pk_prec) > 50.0:
		_pk_prec = pk
		return
	# Aiguilles franchies souvent lentement (30 km/h) : choc métallique bien audible même là.
	var force: float = clampf(0.55 + 0.9 * kmh / 70.0, 0.55, 1.6)
	for a in aiguilles:
		var p: float = float(a["pk"])
		var c: float = float(a.get("pk_coeur", p))
		var bord_a: float = minf(p, c) - ZONE_AIGUILLE_M * 0.6
		var bord_b: float = maxf(p, c) + ZONE_AIGUILLE_M * 0.6
		for bord in [bord_a, bord_b]:
			if _franchi(_pk_prec, pk, bord):
				evenements.append(["frotteur_rampe", 0.7, _hasard.randf_range(0.95, 1.05), 0.0])
		if _franchi(_pk_prec, pk, p):
			_motif("aiguille_choc", force * 0.8, v, kmh)
		if c != p and _franchi(_pk_prec, pk, c):
			_motif("aiguille_choc", force, v, kmh)
	_pk_prec = pk


static func _franchi(avant: float, apres: float, cible: float) -> bool:
	return avant != apres and (avant - cible) * (apres - cible) <= 0.0 and apres != cible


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
