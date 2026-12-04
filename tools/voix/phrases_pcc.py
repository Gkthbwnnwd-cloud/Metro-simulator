"""Catalogue des messages radio du PCC (poste de commande centralisée) de la ligne 6.

Vocabulaire des régulateurs : canton, retenue, marche à vue, voie 1 / voie 2,
interstation, autorisé à repartir… Les messages s'adressent au « train 6 12 » (indicatif
du joueur). Voix : « pcc » (régulateur), « pcc2 » (poste énergie, régulatrice de relève),
« pcc_cri » (le régulateur hausse le ton après une faute grave ; fermes, sans insulte).
Le conducteur répond « Bien reçu » (voix guidage) quand il acquitte.
"""

INDICATIF = "Train 6 12"

PCC = {
    # Appels et acquittements
    "pcc_appel": "Train 6 12, ici le PCC. Répondez.",
    "pcc_bien_recu": "Bien reçu, train 6 12.",
    "pcc_repetez": "Train 6 12, je ne vous reçois pas bien. Répétez.",
    "pcc_fin_message": "Terminé pour le PCC.",
    "pcc_prise_service": "Train 6 12, ici le PCC. Bonne prise de service. Départ de Nation, voie 1, à l'heure.",
    # Départs et retenues
    "pcc_autorise_repartir": "Train 6 12, vous êtes autorisé à repartir.",
    "pcc_restez_quai": "Train 6 12, restez à quai. Retenue pour régulation.",
    "pcc_retenue_1min": "Train 6 12, retenue d'une minute à quai pour régulation.",
    "pcc_retenue_2min": "Train 6 12, retenue de deux minutes à quai. Je vous rappelle.",
    "pcc_fin_retenue": "Train 6 12, fin de retenue. Vous pouvez fermer les portes et repartir.",
    "pcc_avance": "Train 6 12, vous êtes en avance. Prolongez l'arrêt de trente secondes.",
    "pcc_retard": "Train 6 12, vous êtes en retard de deux minutes. Arrêts courts, s'il vous plaît.",
    "pcc_arretez_vous": "Train 6 12, arrêtez-vous. Je répète : arrêtez-vous.",
    "pcc_arret_prochaine": "Train 6 12, arrêtez-vous à la prochaine station et attendez mes instructions.",
    # Vitesse, signaux, cantons
    "pcc_ralentissez": "Train 6 12, ralentissez. Respectez la limitation de vitesse.",
    "pcc_ralentissement_30": "Train 6 12, ralentissement à 30 kilomètres heure jusqu'à la prochaine station.",
    "pcc_marche_vue": "Train 6 12, marche à vue jusqu'au prochain signal. Prudence.",
    "pcc_marche_vue_fin": "Train 6 12, fin de marche à vue. Reprenez la marche normale.",
    "pcc_canton_occupe": "Train 6 12, le canton suivant est occupé. Attendez au signal.",
    "pcc_canton_libre": "Train 6 12, le canton est libre. Vous pouvez avancer.",
    "pcc_signal_ferme": "Train 6 12, vous êtes arrêté au signal fermé. C'est normal, attendez l'ouverture.",
    "pcc_franchissement": "Train 6 12, je vous autorise à franchir le signal fermé, en marche à vue.",
    "pcc_panne_signal": "Train 6 12, panne de signalisation entre Daumesnil et Bercy. Marche à vue sur la voie 1.",
    "pcc_train_devant": "Train 6 12, le train qui vous précède est retenu à Bercy. Réduisez votre vitesse.",
    "pcc_intervalle": "Train 6 12, intervalle réduit. Gardez vos distances.",
    # Incidents sur la voie
    "pcc_obstacle": "Train 6 12, obstacle signalé sur la voie 1, dans l'interstation Bercy, Quai de la Gare. Marche à vue.",
    "pcc_obstacle_leve": "Train 6 12, l'obstacle est retiré. Reprenez la marche normale.",
    "pcc_personne_voie": "Train 6 12, personne signalée sur les voies. Arrêtez-vous immédiatement.",
    "pcc_vent_viaduc": "Train 6 12, vent fort sur le viaduc. Vitesse limitée à 40 kilomètres heure entre Bercy et Quai de la Gare.",
    "pcc_vent_fin": "Train 6 12, fin de l'alerte vent. Vitesse normale sur le viaduc.",
    "pcc_pluie": "Train 6 12, voie glissante sur le viaduc. Freinez plus tôt.",
    "pcc_travaux": "Train 6 12, travaux sur la voie 2 entre Chevaleret et Nationale. Klaxonnez et roulez au pas.",
    "pcc_travaux_fin": "Train 6 12, fin de la zone de travaux. Vitesse normale.",
    "pcc_feuilles": "Train 6 12, feuilles mortes sur le viaduc. Adhérence réduite, prudence.",
    # Voyageurs
    "pcc_signal_alarme": "Train 6 12, signal d'alarme tiré dans votre train. Arrêtez-vous à la prochaine station et allez voir.",
    "pcc_malaise": "Train 6 12, malaise voyageur à bord. Restez à quai, les secours arrivent.",
    "pcc_malaise_fin": "Train 6 12, les secours ont pris en charge le voyageur. Vous êtes autorisé à repartir.",
    "pcc_fauteuil": "Train 6 12, voyageur en fauteuil roulant à la prochaine station. Laissez-lui le temps, sortez la palette si besoin.",
    "pcc_portes_vite": "Train 6 12, vous fermez les portes trop vite. Laissez le temps aux voyageurs.",
    "pcc_depart_difficulte": "Train 6 12, vous êtes parti alors qu'une personne était en difficulté. Soyez attentif.",
    "pcc_affluence": "Train 6 12, forte affluence à Nation. Prolongez l'arrêt.",
    # Énergie et voies (seconde voix : poste de commande énergie)
    "pcc2_appel": "Train 6 12, ici le poste énergie.",
    "pcc2_coupure_demandee": "Train 6 12, coupure du courant de traction demandée. Attendez la confirmation.",
    "pcc2_coupure_confirmee": "Train 6 12, coupure du courant de traction confirmée sur la voie 1. Vous pouvez descendre sur les voies.",
    "pcc2_remise_courant": "Train 6 12, remise sous tension de la voie 1. Plus personne sur les voies.",
    "pcc2_coupure_incident": "Attention, coupure du courant de traction sur toute la ligne. Restez à l'arrêt.",
    "pcc2_courant_retabli": "Le courant de traction est rétabli. Reprise de la circulation.",
    "pcc2_releve": "Train 6 12, ici la régulatrice de relève. Je prends la suite. Bien reçu ?",
    "pcc2_fin_service": "Train 6 12, fin de service à Place d'Italie. Merci et bonne soirée.",
    # Terminus et manœuvres
    "pcc_terminus": "Train 6 12, terminus Place d'Italie. Changez de cabine, départ voie 2.",
    "pcc_terminus_nation": "Train 6 12, terminus Nation. Changez de cabine, départ voie 1.",
    "pcc_changement_cabine": "Train 6 12, prenez la cabine opposée et annoncez-vous.",
    "pcc_aiguille": "Train 6 12, aiguille en position. Vous pouvez avancer.",
    # Rappels à l'ordre (fermes)
    "pcc_rappel_vitesse": "Train 6 12, rappel à l'ordre : vous avez dépassé la vitesse autorisée.",
    "pcc_rappel_station": "Train 6 12, station dépassée. Poursuivez jusqu'à la prochaine station.",
    "pcc_rappel_portes": "Train 6 12, vous avez roulé portes mal fermées. C'est interdit.",
    "pcc_rappel_radio": "Train 6 12, répondez quand le PCC vous appelle.",
    "pcc_rappel_klaxon": "Train 6 12, klaxon à l'approche des travaux, c'est obligatoire.",
}

# Le régulateur hausse le ton : faute grave (voix pcc_cri, effet radio_cri, priorité sécurité).
CRIS = {
    "pcc_cri_stop": "Train 6 12 ! Arrêtez-vous immédiatement !",
    "pcc_cri_voies": "Train 6 12 ! Vous n'avez pas l'autorisation de descendre sur les voies ! Remontez tout de suite !",
    "pcc_cri_cabine": "Train 6 12 ! Ne quittez pas la cabine sans autorisation !",
    "pcc_cri_courant": "Le courant n'est pas coupé ! Danger de mort ! Remontez immédiatement !",
    "pcc_cri_signal": "Train 6 12 ! Vous avez franchi un signal fermé ! Arrêt immédiat !",
    "pcc_cri_portes": "Train 6 12 ! Portes ouvertes en marche ! Arrêtez le train !",
    "pcc_cri_inacceptable": "C'est inacceptable ! Vous attendez mes ordres, c'est compris ?",
}

# Messages demandés par l'exploitation (core/radio_pcc.gd, core/exploitation.gd).
PCC.update({
    "pcc_rame_arretee": "Train 6 12, rame arrêtée devant vous. Ralentissez.",
    "pcc_depart_portes": "Train 6 12, ne partez pas portes ouvertes. Attendez la fermeture des portes.",
    "pcc_prise_service_italie": "Train 6 12, ici le PCC. Bonne prise de service. Départ de Place d'Italie, voie 2, à l'heure.",
    "pcc_prise_service_depart": "Train 6 12, ici le PCC. Bonne prise de service. Départ autorisé.",
})
_INTERSTATIONS_L6 = [("nation", "Nation"), ("picpus", "Picpus"), ("bel_air", "Bel-Air"),
                     ("daumesnil", "Daumesnil"), ("dugommier", "Dugommier"), ("bercy", "Bercy"),
                     ("quai_de_la_gare", "Quai de la Gare"), ("chevaleret", "Chevaleret"),
                     ("nationale", "Nationale"), ("place_d_italie", "Place d'Italie")]
for (ia, na), (ib, nb) in zip(_INTERSTATIONS_L6, _INTERSTATIONS_L6[1:]):
    PCC[f"pcc_travaux_{ia}_{ib}"] = f"Train 6 12, travaux entre {na} et {nb}. Limitation à 15 kilomètres heure."


PRIORITES_SECURITE = {"pcc_arretez_vous", "pcc_personne_voie", "pcc2_coupure_incident"}


# Bouton Radio : le conducteur appelle le PCC, qui répond selon la situation.
PCC.update({
    "pcc_reponse_heure": "Ici PCC, je vous écoute. Vous êtes à l'heure, continuez comme ça.",
    "pcc_reponse_retard": "Ici PCC, je vous écoute. Vous avez du retard. Rattrapez-le sans dépasser les limites.",
    "pcc_reponse_avance": "Ici PCC, je vous écoute. Vous êtes en avance, ne partez pas avant l'heure.",
    "pcc_reponse_rame_devant": "Attention, la rame qui vous précède est proche. Respectez les signaux.",
    "pcc_reponse_voie_libre": "La voie est libre devant vous jusqu'à la prochaine station.",
    "pcc_reponse_signal": "Vous êtes au signal fermé. Attendez son ouverture, la rame de devant dégage.",
    "pcc_reponse_quai": "Vous êtes à quai. Terminez l'échange des voyageurs, puis fermez les portes.",
    "pcc_reponse_recul": "Bien reçu. Je vous autorise à reculer jusqu'au repère, 10 kilomètres heure au plus.",
    "pcc_reponse_recul_refus": "Négatif, vous êtes trop loin. Poursuivez jusqu'à la prochaine station.",
})


def messages_pcc():
    c = {}
    for i, t in PCC.items():
        voix = "pcc2" if i.startswith("pcc2_") else "pcc"
        c[i] = {"texte": t, "voix": voix, "effet": "radio",
                "priorite": 0 if i in PRIORITES_SECURITE else 2, "cle": "pcc"}
    for i, t in CRIS.items():
        c[i] = {"texte": t, "voix": "pcc_cri", "effet": "radio_cri", "priorite": 0, "cle": "pcc"}
    # Réponse du conducteur (le joueur) : voix claire, sans effet.
    c["conducteur_bien_recu"] = {"texte": "Bien reçu.", "voix": "guidage", "effet": "aucun",
                                 "priorite": 1, "cle": ""}
    c["conducteur_appel"] = {"texte": "PCC, ici train 6 12, à vous.",
                             "voix": "guidage", "effet": "aucun", "priorite": 1, "cle": ""}
    c["conducteur_recul"] = {"texte": "PCC, ici train 6 12. J'ai dépassé le repère, je demande à revenir en arrière.",
                             "voix": "guidage", "effet": "aucun", "priorite": 1, "cle": ""}
    return c
