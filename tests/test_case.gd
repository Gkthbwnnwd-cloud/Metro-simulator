extends RefCounted
## Classe de base de tous les tests : quelques assertions simples, sans dépendance.
## Chaque test hérite de ce fichier et définit des méthodes « test_* ».

var echecs: Array[String] = []


func verifier(condition: bool, message: String = "condition fausse") -> void:
	if not condition:
		echecs.append(message)


func verifier_egal(obtenu: Variant, attendu: Variant, message: String = "") -> void:
	if obtenu != attendu:
		echecs.append("%s (obtenu : %s, attendu : %s)" % [message, str(obtenu), str(attendu)])


func verifier_proche(obtenu: float, attendu: float, tolerance: float, message: String = "") -> void:
	if absf(obtenu - attendu) > tolerance:
		echecs.append("%s (obtenu : %.4f, attendu : %.4f ± %.4f)" % [message, obtenu, attendu, tolerance])


func verifier_entre(valeur: float, mini: float, maxi: float, message: String = "") -> void:
	if valeur < mini or valeur > maxi:
		echecs.append("%s (obtenu : %.4f, attendu entre %.4f et %.4f)" % [message, valeur, mini, maxi])
