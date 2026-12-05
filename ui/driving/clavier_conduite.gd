class_name ClavierConduite
extends RefCounted
## Clavier (ordinateur) : flèches = manette (la flèche bas s'arrête à Freinage 4 : l'urgence
## se commande avec U), N = neutre, Espace = portes, A = aide, R = répéter, U = urgence,
## V = vue dégagée, L = loupe, M = menu, C = caméra, B = Radio (appel du PCC ou « Bien reçu »),
## G = aiguille (Maj+G = état de l'aiguille), S = sortir de la cabine,
## Entrée = valider la fenêtre d'erreur, Échap = pause. En vue dégagée, une touche fait revenir les commandes.


static func touche(e: EcranConduite, k: InputEventKey) -> void:
	var s := e.session
	if e.vue_degagee and k.keycode != KEY_ESCAPE:
		e.reveler()
		return
	match k.keycode:
		KEY_UP:
			s.placer_cran(maxi(0, s.manip.index - 1))
		KEY_DOWN:
			s.placer_cran(mini(s.manip.index + 1, Manipulateur.DERNIER_FREIN))
		KEY_N:
			s.relacher_manipulateur()
		KEY_SPACE:
			e.portes()
		KEY_A:
			e.aide()
		KEY_R:
			Voix.repeter()
		KEY_U:
			e.urgence()
		KEY_V:
			e.activer_vue_degagee()
		KEY_L:
			e.montrer_loupe()
		KEY_M:
			e.basculer_menu()
		KEY_C:
			e.demander_camera()
		KEY_B:
			e.b_radio.active.emit() # Radio : appel du PCC ou « Bien reçu »
		KEY_G:
			if k.shift_pressed:
				e.confirmer_aiguille()
			else:
				e.aiguille()
		KEY_S:
			e.sortir()
		KEY_ENTER:
			_entree(e)
		KEY_ESCAPE:
			e.demander_pause()


static func _entree(e: EcranConduite) -> void:
	if not e.dialogue.visible:
		return
	if e.dialogue.bouton_replacer.visible:
		e.replacer_train()
	else:
		e.compris_erreur()
