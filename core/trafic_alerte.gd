class_name AlerteRameDevant
extends RefCounted
## Alerte de la charte : quand une rame du jeu roule devant le joueur dans le même sens,
## la voix dit « Métro devant vous à 300 mètres », puis 200, puis 100 (une seule fois
## chacune ; de nouveau seulement si la rame s'est éloignée au-delà de DISTANCE_REARMEMENT).
## Garde-fou : si le joueur s'approche à moins de DISTANCE_URGENCE en roulant, freinage
## d'urgence automatique et erreur expliquée (normalement les signaux l'empêchent avant).

const PALIERS: Array[float] = [300.0, 200.0, 100.0]
const DISTANCE_REARMEMENT := 450.0
const DISTANCE_URGENCE := 15.0

var session: SessionConduite
var trafic: Trafic
var paliers_dits: Array[float] = []
var _id_rame := ""


func _init(p_session: SessionConduite, p_trafic: Trafic) -> void:
	session = p_session
	trafic = p_trafic


func avancer(joueur: Dictionary) -> void:
	var info := trafic.rame_devant(joueur)
	if info.is_empty():
		return
	var r: RameTrafic = info["rame"]
	var d := float(info["distance"])
	if r.id != _id_rame or d > DISTANCE_REARMEMENT:
		_id_rame = r.id
		paliers_dits.clear()
	var palier := -1.0
	for p in PALIERS:
		if d <= p:
			palier = p # le plus petit palier atteint
	if palier > 0.0 and not paliers_dits.has(palier):
		for p in PALIERS:
			if p >= palier and not paliers_dits.has(p):
				paliers_dits.append(p)
		var prio := SessionConduite.PRIO_SECURITE if palier <= 100.0 else SessionConduite.PRIO_GUIDAGE
		session.dire("Métro devant vous à %d mètres." % int(palier), prio, "rame_devant")
	var dyn := session.dyn
	if d < DISTANCE_URGENCE and not dyn.est_arrete() and not dyn.urgence:
		dyn.declencher_urgence()
		session.son.emit("urgence")
		session.dire("Freinage d'urgence automatique : métro juste devant vous.", SessionConduite.PRIO_SECURITE, "urgence")
		session.signaler_erreur("rapprochement", "Trop près de la rame de devant",
			"Le train s'est approché à moins de %d mètres d'une autre rame. Pour l'éviter : respectez les signaux fermés et ralentissez dès l'annonce « Métro devant vous »." % int(DISTANCE_URGENCE))
