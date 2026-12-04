class_name SonRamesExterieures
extends RefCounted
## Rames entendues de l'extérieur (rames du trafic, de l'autre sens ou devant) : calcul pur,
## sans nœud, utilisé par AudioDirector. L'auditeur est la caméra active (cabine OU piéton).
##
## Pour chaque rame : distance au point le plus proche de la rame (une rame de 75 m n'est pas
## un point), effet Doppler (vitesses de la rame et de l'auditeur), atténuation avec la
## distance, et « occlusion » selon l'endroit de l'auditeur (bord du quai, fond du quai,
## escalier, couloir, intérieur d'une cabine) : moins fort et plus étouffé (fondu vers une
## boucle filtrée, Safari n'ayant pas de filtre en temps réel). Au plus NB_VOIX rames à la
## fois (les plus fortes). Événements : croisement (tunnel / viaduc), départ et arrivée vus
## du quai d'une station aérienne (enregistrements du joueur), souffle d'air poussé par une
## rame qui arrive dans un tunnel ou une station souterraine.

const VITESSE_SON := 343.0          # m/s
const DISTANCE_REF := 8.0           # m : en deçà, plein volume
const DISTANCE_MAX := 350.0         # m : au-delà, plus rien
const NB_VOIX := 3                  # rames entendues en même temps (polyphonie bornée)
const DOPPLER_MIN := 0.75
const DOPPLER_MAX := 1.35
const CROISEMENT_DISTANCE := 18.0   # m : distance minimale d'un vrai croisement
const CROISEMENT_VITESSE := 6.0     # m/s de vitesse relative minimale
const SOUFFLE_DEBUT := 320.0        # m : le souffle d'air d'une rame qui arrive commence
const SOUFFLE_PLEIN := 50.0
const QUAI_AERIEN_DISTANCE := 70.0  # m : départ / arrivée entendus du quai aérien
const DUREE_DEPART_S := 11.0        # couverture de l'enregistrement du départ (boucle muette)
const DUREE_ARRIVEE_S := 3.5

## Occlusion selon l'endroit de l'auditeur : [gain, étouffement 0..1].
const OCCLUSION := {
	"cabine": [0.5, 0.55],     # caisse fermée de la cabine
	"rame": [0.55, 0.5],       # à pied, dans une voiture
	"quai": [1.0, 0.0],
	"voie": [1.0, 0.0],
	"escalier": [0.35, 0.85],
	"couloir": [0.25, 0.95],
}

## Événements du dernier calcul : [nom, volume, hauteur].
var evenements: Array = []
## Souffle d'air (0..1) poussé par une rame qui arrive (tunnel, station souterraine).
var souffle: float = 0.0
var _dist_prec: Dictionary = {}      # id -> distance au pas précédent
var _rapproche: Dictionary = {}      # id -> la rame se rapprochait
var _vitesse_prec: Dictionary = {}   # id -> vitesse (m/s) au pas précédent
var _couverte: Dictionary = {}       # id -> s restantes où un enregistrement la remplace
var _arrivee_dite: Dictionary = {}   # id -> arrivée déjà jouée


## Rapport de fréquence perçue / émise. u va de la source vers l'auditeur.
static func doppler(pos_source: Vector3, vit_source: Vector3, pos_ecoute: Vector3,
		vit_ecoute: Vector3) -> float:
	var d := pos_ecoute - pos_source
	if d.length() < 0.01:
		return 1.0
	var u := d.normalized()
	var vs := vit_source.dot(u)          # > 0 : la source vient vers l'auditeur
	var ve := -vit_ecoute.dot(u)         # > 0 : l'auditeur va vers la source
	var r := (VITESSE_SON + ve) / maxf(VITESSE_SON - vs, 1.0)
	return clampf(r, DOPPLER_MIN, DOPPLER_MAX)


## Gain (0..1) selon la distance : 1/d au-delà de DISTANCE_REF, fondu à zéro vers DISTANCE_MAX.
static func gain_distance(d: float) -> float:
	var g := DISTANCE_REF / maxf(d, DISTANCE_REF)
	return g * (1.0 - smoothstep(DISTANCE_MAX * 0.6, DISTANCE_MAX, d))


## [gain, étouffement] selon l'endroit de l'auditeur. ecart_lateral : distance (m) entre
## l'auditeur et l'axe de la voie de la rame (fond du quai = plus loin, plus mat) ;
## hauteur : auditeur au-dessus du niveau de la voie (m) (mezzanine, escalier qui monte).
static func occlusion(lieu: String, ecart_lateral: float, hauteur: float) -> Array:
	var o: Array = OCCLUSION.get(lieu, [1.0, 0.0])
	var gain := float(o[0])
	var etouffe := float(o[1])
	if lieu == "quai" or lieu == "voie":
		var fond := smoothstep(4.0, 12.0, ecart_lateral)
		gain *= 1.0 - 0.3 * fond
		etouffe = maxf(etouffe, 0.45 * fond)
	var dessus := smoothstep(3.5, 8.0, hauteur)  # au-dessus du quai : la dalle masque la voie
	gain *= 1.0 - 0.5 * dessus
	etouffe = maxf(etouffe, 0.8 * dessus)
	return [gain, clampf(etouffe, 0.0, 1.0)]


## rames : [{id, position (Vector3, point le plus proche), vitesse (Vector3, m/s),
##           vitesse_ms (float), lieu ("tunnel" | "station" | "air_libre"),
##           station_aerienne (bool), ecart_lateral (m)}]
## ecoute : {position, vitesse, lieu (voir OCCLUSION), hauteur, souterrain (bool),
##           station_aerienne (bool : auditeur sur le quai d'une station aérienne)}
## Renvoie au plus NB_VOIX voix [{id, volume, hauteur, etouffe, lieu}] triées par volume.
func calculer(rames: Array, ecoute: Dictionary, delta: float) -> Array:
	evenements.clear()
	souffle = 0.0
	var pos_e: Vector3 = ecoute.get("position", Vector3.ZERO)
	var vit_e: Vector3 = ecoute.get("vitesse", Vector3.ZERO)
	var lieu_e := str(ecoute.get("lieu", "quai"))
	var voix: Array = []
	var vus: Dictionary = {}
	for r in rames:
		var id := str(r.get("id", ""))
		vus[id] = true
		var pos: Vector3 = r.get("position", Vector3.ZERO)
		var vit: Vector3 = r.get("vitesse", Vector3.ZERO)
		var v := float(r.get("vitesse_ms", vit.length()))
		var d := pos.distance_to(pos_e)
		var o := occlusion(lieu_e, float(r.get("ecart_lateral", 0.0)), float(ecoute.get("hauteur", 0.0)))
		# Une rame à l'arrêt ne fait que ronronner (ventilation, compresseur).
		var bruit := 0.18 + 0.82 * smoothstep(0.5, 12.0, v)
		var vol := gain_distance(d) * float(o[0]) * bruit
		var prec := float(_dist_prec.get(id, d))
		var se_rapproche := d < prec - 0.001
		# Croisement : la distance passe par un minimum proche, à bonne vitesse relative.
		if bool(_rapproche.get(id, false)) and d > prec and prec < CROISEMENT_DISTANCE \
				and (vit - vit_e).length() > CROISEMENT_VITESSE:
			var nom := "croisement_tunnel" if str(r.get("lieu", "tunnel")) == "tunnel" else "rame_croisee_viaduc"
			evenements.append([nom, clampf(0.5 + (vit - vit_e).length() / 30.0, 0.5, 1.0) * float(o[0]), 1.0])
		_rapproche[id] = se_rapproche if absf(d - prec) > 0.001 else bool(_rapproche.get(id, false))
		# Souffle d'air dans un tunnel / une station souterraine quand une rame approche.
		if bool(ecoute.get("souterrain", false)) and se_rapproche and v > 3.0:
			souffle = maxf(souffle, (1.0 - smoothstep(SOUFFLE_PLEIN, SOUFFLE_DEBUT, d))
					* smoothstep(3.0, 15.0, v) * float(o[0]))
		# Quai d'une station aérienne : vrais enregistrements du joueur (départ, arrivée).
		var v_prec := float(_vitesse_prec.get(id, v))
		if bool(ecoute.get("station_aerienne", false)) and bool(r.get("station_aerienne", false)) \
				and d < QUAI_AERIEN_DISTANCE and lieu_e != "cabine":
			if v_prec < 0.3 and v >= 0.3:
				evenements.append(["rame_depart_quai_aerien", clampf(vol * 1.6, 0.2, 1.0), 1.0])
				_couverte[id] = DUREE_DEPART_S
			elif se_rapproche and v > 2.0 and v < 14.0 and v < v_prec and not _arrivee_dite.has(id):
				_arrivee_dite[id] = true
				evenements.append(["rame_arrivee_quai_aerien", clampf(vol * 1.6, 0.2, 1.0), 1.0])
				_couverte[id] = DUREE_ARRIVEE_S
		if v < 0.1:
			_arrivee_dite.erase(id)
		_vitesse_prec[id] = v
		_dist_prec[id] = d
		var couverte := float(_couverte.get(id, 0.0))
		if couverte > 0.0:
			_couverte[id] = couverte - delta
			vol *= 0.15   # l'enregistrement joue le passage : la boucle se fait discrète
		if vol < 0.002:
			continue
		var h := doppler(pos, vit, pos_e, vit_e) * clampf(0.75 + 0.5 * v / 15.0, 0.75, 1.3)
		# Loin, l'air et les obstacles mangent les aigus : un peu plus étouffé.
		var et := clampf(float(o[1]) + 0.5 * smoothstep(60.0, 250.0, d), 0.0, 1.0)
		voix.append({"id": id, "volume": clampf(vol, 0.0, 1.0), "hauteur": clampf(h, 0.6, 1.6),
				"etouffe": et, "lieu": str(r.get("lieu", "tunnel"))})
	for id in _dist_prec.keys():
		if not vus.has(id):
			_dist_prec.erase(id)
			_rapproche.erase(id)
			_vitesse_prec.erase(id)
			_couverte.erase(id)
			_arrivee_dite.erase(id)
	voix.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["volume"]) > float(b["volume"]))
	return voix.slice(0, NB_VOIX)
