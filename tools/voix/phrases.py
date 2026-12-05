"""Phrases fixes des voix : stations, annonces de quai et de rame, guidage.

Chaque entrée : id -> {texte, voix, effet, priorite, cle}. « texte » est ce qui est
affiché en sous-titre et ce que le jeu compare (table texte -> id) ; la prononciation
corrigée (PRONONCIATION) ne sert qu'à la synthèse.
Priorités (comme FileVoix) : 0 sécurité, 1 guidage, 2 PCC, 3 annonces.
"""
import json
from pathlib import Path

from phrases_pcc import messages_pcc
from phrases_perturbations import messages_perturbations

RACINE = Path(__file__).resolve().parents[2]

# Corrections de prononciation (espeak lit certains noms à l'anglaise).
PRONONCIATION = {
    "Bercy": "Bèrsi", "Reuilly": "Reu-yi", "Roosevelt": "Rozvèlt", "George V": "George Cinq",
    "PCC": "P.C.C.", "RER": "[[ ɛʁøˈɛʁ ]]", "Neuilly": "Neu-yi",
}

# Ligne 6, Nation -> Place d'Italie (id, nom, correspondances).
LIGNE6 = [
    ("nation", "Nation", ["M1", "M2", "M9", "RER A"]),
    ("picpus", "Picpus", []), ("bel_air", "Bel-Air", []),
    ("daumesnil", "Daumesnil", ["M8"]), ("dugommier", "Dugommier", []),
    ("bercy", "Bercy", ["M14"]), ("quai_de_la_gare", "Quai de la Gare", []),
    ("chevaleret", "Chevaleret", []), ("nationale", "Nationale", []),
    ("place_d_italie", "Place d'Italie", ["M5", "M7"]),
]
TERMINUS = {"nation", "place_d_italie", "denfert_rochereau", "la_defense", "chateau_de_vincennes"}
LIMITES = [15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 80]


def prononcer(texte: str) -> str:
    for a, b in PRONONCIATION.items():
        texte = texte.replace(a, b)
    return texte


def stations():
    """(id, nom, correspondances) des lignes 6 puis 1 (ligne 1 lue dans data/lines/M1.json).
    Une station commune (Nation) garde un seul nom ; ses correspondances vues de la
    ligne 1 ont un id à part (corresp_m1_<id>)."""
    l6_json = RACINE / "data/lines/M6.json"
    ligne6 = LIGNE6
    if l6_json.exists():  # données de la ligne 6 quand elles existent (mêmes ids)
        m6 = json.loads(l6_json.read_text(encoding="utf-8"))
        ligne6 = [(st["id"], st["nom"], list(st.get("correspondances", []))) for st in m6["stations"]]
    liste = [(sid, nom, corr, "") for sid, nom, corr in ligne6]
    m1 = json.loads((RACINE / "data/lines/M1.json").read_text(encoding="utf-8"))
    l6 = {x[0] for x in ligne6}
    for st in m1["stations"]:
        pref = "m1_" if st["id"] in l6 else ""
        liste.append((st["id"], st["nom"], list(st["correspondances"]), pref))
    return liste


def _nom_ligne(c: str) -> str:
    if c.startswith("M"):
        return "ligne " + c[1:]
    if c.startswith("RER"):
        return "RER " + c.split()[-1]
    if c.startswith("T"):
        return "tramway " + c
    return c


def phrase_correspondances(corr):
    noms = [_nom_ligne(c) for c in corr]
    if len(noms) == 1:
        return f"Correspondance avec la {noms[0]}." if noms[0].startswith("ligne") else f"Correspondance avec le {noms[0]}."
    return "Correspondances : " + ", ".join(noms[:-1]) + " et " + noms[-1] + "."


def _e(texte, voix, effet, priorite, cle=""):
    return {"texte": texte, "voix": voix, "effet": effet, "priorite": priorite, "cle": cle}


def messages_stations():
    c = {}
    for sid, nom, corr, pref in stations():
        if pref:
            if corr:
                c["corresp_" + pref + sid] = _e(phrase_correspondances(corr), "annonce", "rame", 3, "annonce")
            continue
        c["st_" + sid] = _e(nom + ".", "annonce", "rame", 3, "annonce")
        c["prochaine_" + sid] = _e(f"Prochaine station : {nom}.", "annonce", "rame", 3, "annonce")
        c["quai_direction_" + sid] = _e(f"Le train à destination de {nom} entre en station.", "annonce", "quai", 3, "annonce")
        if corr:
            c["corresp_" + sid] = _e(phrase_correspondances(corr), "annonce", "rame", 3, "annonce")
        if sid in TERMINUS:
            c["terminus_" + sid] = _e(f"{nom}. Terminus. Tout le monde descend, s'il vous plaît.", "annonce", "rame", 3, "annonce")
            c["destination_" + sid] = _e(f"Ce train est à destination de {nom}.", "annonce", "rame", 3, "annonce")
    return c


ANNONCES = {
    # Dans la rame
    "prochaine_station": ("Prochaine station.", "rame"),
    "terminus": ("Terminus. Tout le monde descend, s'il vous plaît.", "rame"),
    "descente_gauche": ("Descente à gauche.", "rame"),
    "descente_droite": ("Descente à droite.", "rame"),
    "rame_fermeture_portes": ("Attention à la fermeture des portes.", "rame"),
    "rame_marche": ("Attention à la marche en descendant du train.", "rame"),
    "rame_arret_quelques_instants": ("Mesdames et messieurs, votre train va rester quelques instants à l'arrêt. Merci de votre patience.", "rame"),
    "rame_regulation": ("Mesdames et messieurs, pour régulariser l'intervalle entre les trains, votre train va rester quelques instants à quai.", "rame"),
    "rame_incident": ("Mesdames et messieurs, en raison d'un incident technique, le trafic est ralenti sur la ligne. Merci de votre compréhension.", "rame"),
    "rame_repart": ("Votre train va repartir dans quelques instants.", "rame"),
    "rame_sortie_terminus": ("Ce train ne prend plus de voyageurs. Merci de descendre.", "rame"),
    "rame_signal_alarme": ("Mesdames et messieurs, le signal d'alarme a été actionné. Le conducteur intervient.", "rame"),
    "rame_malaise": ("Mesdames et messieurs, suite à un malaise voyageur, votre train est retenu quelques instants.", "rame"),
    # Sur le quai
    "quai_train_entre": ("Le train entre en station.", "quai"),
    "quai_bordure": ("Éloignez-vous de la bordure du quai, s'il vous plaît.", "quai"),
    "quai_securite": ("Pour votre sécurité, ne vous approchez pas de la bordure du quai.", "quai"),
    "quai_fermeture_portes": ("Attention à la fermeture des portes.", "quai"),
    "quai_ne_montez_plus": ("Le train va partir. Ne tentez plus de monter.", "quai"),
    "quai_laissez_descendre": ("Laissez descendre les voyageurs avant de monter, s'il vous plaît.", "quai"),
    "quai_repartissez": ("Pour faciliter la montée, répartissez-vous sur toute la longueur du quai.", "quai"),
    "quai_sans_voyageurs": ("Ce train ne prend pas de voyageurs. Éloignez-vous de la bordure du quai.", "quai"),
    "quai_trafic_ralenti": ("Votre attention, s'il vous plaît. En raison d'un incident technique, le trafic est ralenti sur la ligne 6.", "quai"),
    "quai_trafic_perturbe": ("Votre attention, s'il vous plaît. Le trafic est perturbé sur la ligne 6. Merci de votre patience.", "quai"),
    "quai_trafic_reprise": ("Le trafic reprend progressivement sur la ligne 6.", "quai"),
    "quai_objet": ("Pour votre sécurité, ne laissez pas vos bagages sans surveillance.", "quai"),
    "quai_travaux": ("En raison de travaux, les trains circulent à vitesse réduite entre Bercy et Quai de la Gare.", "quai"),
}

# Guidage : texte exact déjà dit par le jeu (core/, ui/, accessibility/conseiller.gd).
GUIDAGE = [
    "Neutre", "Manipulateur relâché",
    "Traction 1", "Traction 2", "Traction 3", "Traction 4",
    "Freinage 1", "Freinage 2", "Freinage 3", "Freinage 4", "Urgence",
    "Repère dans 100 mètres", "50 mètres", "20 mètres", "10 mètres", "5 mètres",
    "Fermeture des portes.", "Vous pouvez fermer les portes.", "Ouverture à gauche.", "Ouverture à droite.",
    "Freinage d'urgence.", "Freinage d'urgence réarmé. Vous pouvez repartir.",
    "Lâchez le manipulateur pour réarmer le freinage d'urgence.",
    "Freinage d'urgence automatique : vitesse trop élevée.",
    "Les portes ne sont pas fermées : la traction est bloquée. Fermez d'abord les portes.",
    "Les portes sont en mouvement, patientez.",
    "Arrêtez complètement le train avant d'ouvrir les portes.",
    "Les portes restent fermées : le train n'est pas au repère d'arrêt.",
    "C'est la fin du trajet.", "C'est la fin du trajet. Les voyageurs descendent.",
    "Le trajet est terminé.", "Le trajet est terminé. Bravo !",
    "Lisez le message, puis touchez Compris pour reprendre.",
    "Freinage d'urgence en cours. Attendez l'arrêt complet du train.",
    "Lâchez le manipulateur pour réarmer le freinage d'urgence, puis repartez.",
    "Les portes s'ouvrent. Patientez.", "Les portes se ferment. Patientez, puis accélérez.",
    "Touchez Portes pour fermer les portes, puis accélérez.",
    "Phares forts", "Phares normaux", "Menu : phares forts, klaxon, fermer.", "Menu fermé.",
    "Menu : phares forts, klaxon, vue dégagée, loupe, fermer.", "Une seule vue pour l'instant : la cabine.",
    "Commandes affichées", "Vue dégagée activée. Touchez l'écran pour revoir les commandes.",
    "Pause. Appuyez sur Échap pour reprendre.",
]
CLES_GUIDAGE = {"Traction": "cran", "Freinage ": "cran", "Neutre": "cran", "Manipulateur": "cran", "Urgence": "cran",
                "mètres": "distance", "Trop vite": "survitesse", "limitation": "limitation"}


def _id_guidage(texte: str) -> str:
    import unicodedata
    t = unicodedata.normalize("NFD", texte.lower())
    t = "".join(ch if ch.isalnum() else "_" for ch in t if unicodedata.category(ch) != "Mn")
    return "g_" + "_".join(p for p in t.split("_") if p)[:48]


def messages_guidage():
    textes = list(GUIDAGE)
    textes += [f"Trop vite ! Limite {n}. Freinez." for n in LIMITES]
    textes += [f"Fin de limitation. Limite {n}." for n in LIMITES]
    c = {}
    for t in textes:
        cle = next((v for k, v in CLES_GUIDAGE.items() if k in t), "")
        prio = 0 if ("urgence" in t or "Trop vite" in t) else 1
        id_ = _id_guidage(t)
        if id_ in c:  # deux phrases au même début : identifiant rendu unique
            import hashlib
            id_ = id_[:41] + "_" + hashlib.md5(t.encode()).hexdigest()[:6]
        c[id_] = _e(t, "guidage", "aucun", prio, cle)
    return c


def catalogue():
    c = {}
    c.update(messages_guidage())
    c.update(messages_stations())
    for i, (t, effet) in ANNONCES.items():
        c[i] = _e(t, "annonce", effet, 3, "annonce")
    c.update(messages_pcc())
    c.update(messages_perturbations())
    return dict(sorted(c.items()))
