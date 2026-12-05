extends "res://tests/test_case.gd"
## Secousses de la vue en cabine TRÈS faibles (demande du joueur, 12/2026) : le réalisme
## vient du son. Avant la correction : ≈ 8 mm de balancement, 4,5 cm de secousse latérale et
## 1,4° de roulis en courbe trop rapide, avec des vibrations à 41 rad/s qui tremblaient.

const IMAGES := 60.0


## Plus grandes valeurs absolues sur 20 s simulées à 60 images/s, et plus grand saut d'image.
func _maxima(vitesse: float, acc: float, courbure: float, forte: float) -> Dictionary:
	var m := {"lateral": 0.0, "vertical": 0.0, "lacet": 0.0, "tangage": 0.0, "roulis": 0.0, "saut": 0.0}
	var prec := {}
	for i in int(20.0 * IMAGES):
		var s := CameraCabine.secousses_cabine(i / IMAGES, vitesse, acc, courbure, forte)
		for cle in s:
			m[cle] = maxf(float(m[cle]), absf(float(s[cle])))
		if not prec.is_empty():
			m["saut"] = maxf(float(m["saut"]), absf(float(s["lateral"]) - float(prec["lateral"]))
					+ absf(float(s["vertical"]) - float(prec["vertical"])))
		prec = s
	return m


func test_secousses_faibles_en_ligne_droite() -> void:
	var m := _maxima(70.0 / 3.6, 0.0, 0.0, 0.0)
	verifier(float(m["vertical"]) <= 0.0015, "vibration verticale ≤ 1,5 mm (%.4f m)" % m["vertical"])
	verifier(float(m["lateral"]) <= 0.002, "balancement latéral ≤ 2 mm (%.4f m)" % m["lateral"])
	verifier(float(m["lacet"]) <= 0.001, "lacet ≤ 0,06° (%.4f rad)" % m["lacet"])


func test_secousses_faibles_en_courbe_trop_rapide() -> void:
	# Courbe de 70 m à 50 km/h (≈ 2,8 m/s² latéraux) et secousse maximale de la session.
	var m := _maxima(50.0 / 3.6, 0.0, 1.0 / 70.0, 1.0)
	verifier(float(m["lateral"]) <= 0.006, "secousse latérale ≤ 6 mm (%.4f m)" % m["lateral"])
	verifier(float(m["vertical"]) <= 0.004, "secousse verticale ≤ 4 mm (%.4f m)" % m["vertical"])
	verifier(float(m["roulis"]) <= 0.01, "roulis ≤ 0,6° (%.4f rad)" % m["roulis"])
	verifier(float(m["lacet"]) <= 0.003, "lacet ≤ 0,2° (%.4f rad)" % m["lacet"])


func test_pas_de_tremblement_hache() -> void:
	# D'une image à l'autre, la vue ne bouge que de quelques dixièmes de millimètre.
	var m := _maxima(70.0 / 3.6, 0.0, 1.0 / 70.0, 1.0)
	verifier(float(m["saut"]) <= 0.001, "saut d'une image à l'autre ≤ 1 mm (%.5f m)" % m["saut"])


func test_freinage_tangage_leger() -> void:
	var m := _maxima(10.0, -1.6, 0.0, 0.0)
	verifier(float(m["tangage"]) <= 0.0045, "tangage au freinage ≤ 0,26° (%.4f rad)" % m["tangage"])
	verifier(float(m["tangage"]) > 0.001, "le freinage se sent encore un peu")


func test_arret_immobile() -> void:
	var m := _maxima(0.0, 0.0, 0.0, 0.0)
	verifier(float(m["lateral"]) + float(m["vertical"]) < 0.00001, "à l'arrêt, la vue ne bouge pas")
