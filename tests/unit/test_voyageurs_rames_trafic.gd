extends "res://tests/test_case.gd"
## Fusion piéton + trafic : les voyageurs lisent l'état réel des portes des rames du trafic
## (avant : `bool()` d'une méthode, erreur de script à chaque image en jeu).


func test_portes_des_rames_du_trafic() -> void:
	var ligne := LineData.charger("res://data/lines/M6.json")
	var spec := TrainSpec.charger("res://data/rolling_stock/MP89CC_5.json")
	var r := RameTrafic.new("T1", ligne, spec, 1, 500.0)
	r.ouverture_portes = 0.0
	verifier(not BranchementVoyageurs.portes_trafic_ouvertes(r), "portes fermées")
	r.ouverture_portes = 1.0
	verifier(BranchementVoyageurs.portes_trafic_ouvertes(r), "portes ouvertes")
