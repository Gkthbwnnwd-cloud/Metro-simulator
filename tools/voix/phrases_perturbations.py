"""Messages des perturbations (core/exploitation_perturbation.gd, Perturbations.texte_clip).

Les textes doivent rester IDENTIQUES à ceux du jeu (test : test_perturbation_incidents.gd,
test_clips_dans_le_catalogue). Voix : « pcc » (radio du PCC), « guidage » (le conducteur,
sans effet), « annonce » (voyageurs, effet rame ou quai).
"""

NOMS_STATIONS = {"picpus": "Picpus", "bel_air": "Bel-Air", "daumesnil": "Daumesnil",
                 "dugommier": "Dugommier", "bercy": "Bercy", "quai_de_la_gare": "Quai de la Gare",
                 "chevaleret": "Chevaleret", "nationale": "Nationale", "place_d_italie": "Place d'Italie",
                 "corvisart": "Corvisart", "glaciere": "Glacière", "saint_jacques": "Saint-Jacques"}
RETOURNEMENTS = ["place_d_italie", "corvisart"]

TEXTES = {
    "pcc_cause_v1": "Train 6 12, ici le PCC. Incident à Raspail : ligne coupée au-delà de Denfert-Rochereau, où le demi-tour est impossible.",
    "pcc_cause_v2": "Train 6 12, ici le PCC. Personne sur les voies à Bercy.",
    "pcc_colis_consigne": "Ne marquez pas l'arrêt, traversez la station à trente kilomètres heure.",
    "pcc_duree_30": "Reprise du trafic estimée dans trente minutes.",
    "pcc_duree_60": "Reprise du trafic estimée dans une heure.",
    "pcc_retournement_avant_gare": "Faites descendre tous les voyageurs, puis changez de cabine à quai et repartez en sens inverse par la communication.",
    "pcc_retournement_arriere_gare": "Faites descendre tous les voyageurs, puis partez à vide en arrière-gare, vingt kilomètres heure au plus. Arrêtez-vous après la communication et changez de cabine.",
    "pcc_arriere_gare_arret": "Train 6 12, vous avez dégagé la communication. Changez de cabine, l'itinéraire de retour est tracé.",
    "pcc_panne_signal_annonce": "Train 6 12, ici le PCC. Panne de signalisation devant vous. Arrêtez-vous au signal fermé, puis appelez-moi pour l'autorisation de franchissement.",
    "conducteur_demande_franchissement": "PCC, ici train 6 12, arrêté au signal fermé en panne. Je demande l'autorisation de franchir.",
    "pcc_franchissement_vue": "Train 6 12, je vous autorise à franchir le signal fermé. Marche à vue jusqu'au signal suivant, quinze kilomètres heure au plus.",
    "pcc_signal_repare": "Train 6 12, la signalisation est réparée. Reprise normale.",
    "ann_panne_signal": "Mesdames et messieurs, en raison d'une panne de signalisation, notre train circule à vitesse réduite. Merci de votre compréhension.",
    "pcc_rame_panne": "Train 6 12, ici le PCC. La rame qui vous précède est en panne. Arrêtez-vous au signal et attendez mes instructions.",
    "pcc_rame_panne_fin": "Train 6 12, la rame en panne est repartie. Reprise normale, respectez les signaux.",
    "ann_train_panne": "Mesdames et messieurs, en raison d'un train en panne devant nous, notre train va rester quelques instants à l'arrêt. Merci de votre patience.",
    "conducteur_malaise": "PCC, ici train 6 12, malaise voyageur à quai, voiture 3. Je demande les secours.",
    "pcc_malaise_signale": "Train 6 12, on me signale un malaise voyageur dans votre train. Restez à quai, les secours arrivent.",
    "conducteur_alarme": "PCC, ici train 6 12, signal d'alarme réarmé, pas de blessé. Je demande à repartir.",
    "pcc_colis_fin": "Train 6 12, la levée de doute est terminée. La station est rouverte.",
    "ann_coupure_courant": "Mesdames et messieurs, suite à une coupure de courant, le trafic est momentanément interrompu. Restez à l'intérieur du train, merci de votre patience.",
}


def textes():
    t = dict(TEXTES)
    for st, nom in NOMS_STATIONS.items():
        t["pcc_colis_" + st] = f"Train 6 12, ici le PCC. Colis suspect à {nom}, la station est fermée."
        t["ann_colis_" + st] = (f"Mesdames et messieurs, en raison d'un colis suspect, ce train ne marquera pas "
                                f"l'arrêt à la station {nom}.")
    for st in RETOURNEMENTS:
        nom = NOMS_STATIONS[st]
        t["ann_terminus_partiel_" + st] = f"{nom}. Ce train est terminus. Tout le monde descend, s'il vous plaît."
        for v in (1, 2):
            fin = "Charles de Gaulle Étoile" if v == 1 else "Nation"
            t[f"pcc_interruption_v{v}_{st}"] = f"Trafic interrompu entre {nom} et {fin}. Votre train sera terminus {nom}."
            t[f"ann_interruption_v{v}_{st}"] = (f"Mesdames et messieurs, en raison d'un incident, le trafic est interrompu "
                                                f"entre {nom} et {fin}. Ce train sera terminus à {nom}.")
            t[f"quai_interruption_v{v}_{st}"] = (f"Votre attention, s'il vous plaît. Le trafic est interrompu entre {nom} "
                                                 f"et {fin}. Un service partiel est assuré.")
    return t


def messages_perturbations():
    c = {}
    for i, texte in textes().items():
        if i.startswith("pcc_"):
            c[i] = {"texte": texte, "voix": "pcc", "effet": "radio", "priorite": 2, "cle": "pcc"}
        elif i.startswith("conducteur_"):
            c[i] = {"texte": texte, "voix": "guidage", "effet": "aucun", "priorite": 1, "cle": ""}
        else:
            effet = "quai" if i.startswith("quai_") else "rame"
            c[i] = {"texte": texte, "voix": "annonce", "effet": effet, "priorite": 3, "cle": "annonce"}
    return c
