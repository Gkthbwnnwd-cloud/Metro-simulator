"""Sons de la VOIE d'une ligne sur pneus (ligne 6) et des rames entendues de l'extérieur.

Recherche et part fidèle / estimée : docs/ligne6/recherche_son.md.

Sur la ligne 6 (MP89CC), les pneus roulent sur des pistes en profilés d'acier ; des roues de
guidage horizontales roulent contre les barres de guidage (qui portent aussi le courant,
captées par les frotteurs) ; les roues de sécurité en acier ne touchent les rails qu'aux
aiguilles. D'où :
- joint_piste_<lieu> : choc SOURD d'un joint de piste sous le pneu (caoutchouc : pas le
  « tac-tac » métallique d'un métro fer), avec la réponse du lieu pré-calculée (Safari n'a
  pas d'effets temps réel) : tunnel (parois proches), station (voûte), air libre (sec),
  viaduc (vibration du tablier métallique + échos tardifs sur les immeubles et la Seine),
  tranchée (deux murs proches : écho très court) ;
- aiguille_choc_<lieu> : choc MÉTALLIQUE des roues de sécurité en acier sur les lames et le
  cœur d'une aiguille (le seul endroit où l'acier touche le rail) ;
- roulement_fer : roulement acier sur rail dans la zone d'aiguille (boucle) ;
- frotteur_rampe : frotteur qui quitte ou retrouve la barre de guidage (lacune d'aiguille) ;
- vibration_viaduc : grondement grave du tablier métallique du viaduc (boucle) ;
- rame_ext_air_libre / rame_ext_souterrain / rame_ext_etouffee : boucle d'une rame de la
  ligne 6 entendue de l'extérieur (viaduc de Bercy, BigSoundBank 3595, CC0), telle quelle, sous
  une voûte de station, et étouffée (couloir, escalier, caisse d'une autre rame) ;
- croisement_tunnel : rame croisée dans le tunnel (BigSoundBank 3596 dans un tunnel
  pré-calculé, avec le coup de pression de l'air au croisement).
Les sons de synthèse sont CC0 (projet) ; les autres héritent du CC0 de leur source.
"""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, convoluer, convoluer_circulaire, filtrer, fondu,
                    frequence_bouclable, modes, nb,
                    norm_rms, passe_bande, phase_bouclable, placer, produit, reponse_impulsionnelle,
                    resonance, rng_pour, somme, temps)
from lieux import ri_station, ri_tunnel
from sons_rame import _couche
from sources_reelles import charger, reference
from traitement import adoucir, boucler, debruiter, extrait

LIEUX_JOINT = ("tunnel", "station", "air_libre", "viaduc", "tranchee")
LIEUX_AIGUILLE = ("tunnel", "station", "air_libre")


def _constante(v):
    return lambda f: v + 0 * f


def _queue(x: np.ndarray, duree: float) -> np.ndarray:
    """Allonge un son ponctuel de silence (place pour la traîne du lieu)."""
    return np.concatenate([x, np.zeros(nb(duree))])


def _echos(x: np.ndarray, liste, sombre_hz: float = 2500.0) -> np.ndarray:
    """Échos discrets [(retard s, gain)], chacun plus sombre (absorption de l'air, façades)."""
    y = x.copy()
    eteint = filtrer(x, passe_bande(80, sombre_hz, 2))
    for retard, g in liste:
        i = nb(retard)
        y[i:] += g * eteint[:len(y) - i]
    return y


def _lieu_ponctuel(sec: np.ndarray, nom: str, lieu: str) -> np.ndarray:
    """Réponse du lieu pré-calculée pour un son ponctuel (traîne comprise)."""
    rng = rng_pour(nom + "_" + lieu)
    if lieu == "tunnel":
        x = _queue(sec, 0.6)
        mouille = convoluer(x, ri_tunnel(rng), len(x))
        mouille = filtrer(mouille, produit(passe_bande(40, 3500, 2),
                                           somme(_constante(0.7), resonance(180, 1.2, 0.5))))
        y = filtrer(x, somme(_constante(0.6), resonance(220, 0.9, 0.6))) + 0.9 * norm_rms(mouille, np.sqrt(np.mean(x * x)))
    elif lieu == "station":
        x = _queue(sec, 0.9)
        mouille = convoluer(x, ri_station(rng), len(x))
        voute = produit(passe_bande(60, 7000, 1),
                        somme(_constante(0.6), resonance(320, 2.0, 0.6), resonance(1100, 2.5, 0.5)))
        y = 0.8 * x + 1.0 * norm_rms(filtrer(mouille, voute), np.sqrt(np.mean(x * x)))
    elif lieu == "air_libre":
        x = _queue(sec, 0.05)
        y = filtrer(x, produit(lambda f: 0.4 + 0.6 / np.sqrt(1.0 + (180.0 / np.maximum(f, 1.0)) ** 4),
                               passe_bande(None, 6000, 1)))
    elif lieu == "viaduc":
        # Tablier métallique qui vibre (modes graves, ≈ 0,3 s) + échos sur les façades
        # (≈ 25 m : 0,14 s) et de l'autre côté du boulevard / sur les quais de Seine (0,31 s).
        x = _queue(sec, 0.55)
        n = len(x)
        tablier = modes(n, [(58, 0.28, 1.0), (83, 0.22, 0.7), (127, 0.16, 0.45),
                            (196, 0.10, 0.25), (415, 0.05, 0.08)])
        tablier = tablier * (1 - np.exp(-temps(n) / 0.004))
        sec_air = filtrer(x, produit(lambda f: 0.4 + 0.6 / np.sqrt(1.0 + (180.0 / np.maximum(f, 1.0)) ** 4),
                                     passe_bande(None, 6000, 1)))
        y = sec_air + 0.55 * norm_rms(tablier, np.sqrt(np.mean(sec_air * sec_air)))
        y = _echos(y, [(0.14, 0.22), (0.31, 0.13), (0.43, 0.06)])
    elif lieu == "tranchee":
        # Deux murs de soutènement à quelques mètres : échos très courts, peu de traîne.
        x = _queue(sec, 0.25)
        y = _echos(x, [(0.018, 0.38), (0.037, 0.22), (0.058, 0.12)], 3500.0)
    else:
        raise ValueError(lieu)
    return y - np.mean(y)


# ------------------------------------------------------------ chocs réels de la voie

# Extraits RÉELS (source, début s, fin s), choisis par analyse (docs/ligne6/recherche_son.md § 7) :
# - JOINT : rame du métro de Paris qui accélère en tunnel en quittant une station ; paires de
#   chocs espacées de 0,22-0,25 s (les deux essieux d'un bogie sur un joint) ; on garde le
#   choc de 125,91 s, isolé et net (émergence 15 dB), sans buzzer, porte ni voix autour ;
# - AIGUILLE (souterrain) : même rame à l'approche de la station suivante, roues en acier
#   sur un appareil de voie : choc métallique le plus net de l'enregistrement (30,51 s, 21 dB) ;
# - AIGUILLE (air libre) : tramway qui franchit lentement une aiguille, à l'air libre
#   (12,56 / 12,61 s, 18 dB).
# Sur la ligne 6, aux aiguilles, ce sont justement des roues en acier (roues de sécurité) qui
# touchent les rails : un vrai choc acier sur acier. Aux joints, le pneu frappe plus sourdement :
# le choc réel est un peu adouci (passe-bas 4,5 kHz).
JOINT = ("bsb_3040", 125.875, 126.235)
AIGUILLE_SOUTERRAIN = ("bsb_3040", 30.47, 30.95)
AIGUILLE_AIR_LIBRE = ("fs_698204", 12.52, 12.80)
FREQ_VOIE = 32000      # courts extraits mono à 32 kHz (mémoire de l'iPhone)


def _choc_reel(extrait_src, aigu: float, tau: float) -> np.ndarray:
    """Extrait réel d'un choc : passe-haut 40 Hz, passe-bas (4e ordre), puis enveloppe qui
    suit la décroissance naturelle du choc (constante `tau` s après la pointe) : le bruit de
    roulement enregistré autour s'éteint avec le choc au lieu de s'arrêter net (le jeu a déjà
    son propre roulement)."""
    ident, a, b = extrait_src
    x = adoucir(extrait(charger(ident, 44100), a, b), aigu=aigu, grave=40)
    x = filtrer(x, passe_bande(None, aigu, 4))
    t = temps(len(x))
    tp = t[int(np.argmax(np.abs(x)))] + 0.004
    x = x * np.where(t < tp, 1.0, np.exp(-np.maximum(t - tp, 0.0) / tau))
    return fondu(x, 0.002, 0.03)


def _desc_lieu(lieu: str) -> str:
    return {"tunnel": "réponse du tunnel ajoutée par calcul (réverbération courte et sombre)",
            "station": "voûte de station ajoutée par calcul (traîne 1,8 s)",
            "air_libre": "à l'air libre : graves de paroi allégés, rien au-dessus de 6 kHz",
            "viaduc": "vibration du tablier métallique (modes 58-415 Hz) et échos des façades "
                      "ajoutés par calcul",
            "tranchee": "échos courts des deux murs ajoutés par calcul"}[lieu]


def _joint(lieu):
    def fabrique():
        y = _lieu_ponctuel(_choc_reel(JOINT, 4500.0, 0.07), "joint_piste", lieu)
        ident, a, b = JOINT
        return fondu(y, 0.0005, 0.03), {
            "boucle": False, "gain_db": 0.0, "frequence": FREQ_VOIE,
            "sources": [reference(ident, a, b, "un choc de joint (roues en acier, en tunnel), "
                                  "mono, passe-bande 40-4 500 Hz (pneu : choc plus sourd), "
                                  "bruit de fond éteint avec le choc (enveloppe 0,07 s), "
                                  "fondus ; " + _desc_lieu(lieu))]}
    return fabrique


def _aiguille(lieu):
    def fabrique():
        src = AIGUILLE_AIR_LIBRE if lieu == "air_libre" else AIGUILLE_SOUTERRAIN
        y = _lieu_ponctuel(_choc_reel(src, 5000.0 if lieu == "air_libre" else 7000.0, 0.12), "aiguille_choc", lieu)
        ident, a, b = src
        quoi = ("roues de tramway sur une aiguille, à l'air libre" if lieu == "air_libre"
                else "roues en acier d'une rame de Paris sur un appareil de voie, en tunnel")
        return fondu(y, 0.0003, 0.04), {
            "boucle": False, "gain_db": -1.0, "frequence": FREQ_VOIE,
            "sources": [reference(ident, a, b, f"un choc ({quoi}), mono, passe-bande "
                                  f"40-{'5 000' if lieu == 'air_libre' else '7 000'} Hz, bruit de "
                                  "fond éteint avec le choc (enveloppe 0,12 s), fondus ; "
                                  + _desc_lieu(lieu))]}
    return fabrique


def frotteur_rampe():
    """Frotteur qui quitte (ou retrouve) la barre de guidage sous tension : bref raclement
    métallique sur la rampe puis petit claquement du patin (aucun arc : pas de grésillement)."""
    rng = rng_pour("frotteur_rampe")
    n = nb(0.32)
    t = temps(n)
    racle = filtrer(bruit(n, rng), produit(passe_bande(700, 3200, 2), resonance(1450, 2.0)))
    racle *= np.clip(t / 0.02, 0, 1) * np.exp(-np.maximum(t - 0.02, 0) / 0.05)
    claque = modes(n, [(760, 0.03, 1.0), (1630, 0.02, 0.5), (240, 0.04, 0.6)], debut=0.11)
    x = 0.5 * norm_rms(racle) + norm_rms(claque)
    return fondu(filtrer(x, passe_bande(60, 4500, 2)), 0.003, 0.03), {"boucle": False, "gain_db": -9.0}


ROULEMENT_ACIER = ("bsb_3040", 62.0, 79.0)   # palier entre deux stations, aucun choc ni voix


def roulement_fer():
    """Roues en acier sur les rails d'un appareil de voie : VRAI roulement acier sur acier
    d'une rame du métro de Paris en tunnel (BigSoundBank 3040, palier de 62 à 79 s : ni
    choc, ni buzzer, ni voix), souffle réduit, bande 120-5 000 Hz, boucle de 4 s.
    Vitesse de référence estimée (≈ 40 km/h, palier entre deux stations)."""
    ident, a, b = ROULEMENT_ACIER
    x = adoucir(debruiter(extrait(charger(ident, 44100), a, b)), aigu=5000, grave=120)
    y = boucler(x, 4.0, 1.0)
    return y, {"boucle": True, "gain_db": -8.0, "niveau_rms_dbfs": -20.0, "vitesse_ref_kmh": 40.0,
               "frequence": FREQ_VOIE,
               "sources": [reference(ident, a, b, "palier sans choc, mono, réduction douce du "
                                     "souffle au-dessus de 3 kHz, passe-bande 120-5 000 Hz, "
                                     "boucle en fondu long")]}


def vibration_viaduc():
    """Tablier métallique du viaduc au passage de la rame : grondement grave (modes 47-196 Hz)
    ET résonance de la tôle et des poutres (310-940 Hz) avec de petits claquements de rivets,
    pour que le viaduc s'entende aussi sur un haut-parleur de téléphone (boucle de 3 s)."""
    rng = rng_pour("vibration_viaduc")
    n = nb(3.0)
    x = np.zeros(n)
    for f0, a in [(47.0, 0.6), (58.0, 1.0), (83.0, 0.8), (127.0, 0.5), (196.0, 0.3)]:
        amp = np.clip(0.7 + 0.4 * bruit_lent(n, rng, 1.5), 0.2, None)
        x += a * amp * np.sin(phase_bouclable(f0 * (1 + 0.004 * bruit_lent(n, rng, 0.8))))
    tole = np.zeros(n)
    for f0, a in [(310.0, 1.0), (470.0, 0.8), (690.0, 0.55), (940.0, 0.35)]:
        amp = np.clip(0.6 + 0.5 * bruit_lent(n, rng, 2.5), 0.05, None)
        tole += a * amp * np.sin(phase_bouclable(f0 * (1 + 0.003 * bruit_lent(n, rng, 1.0))))
    tole += 0.6 * filtrer(bruit(n, rng), produit(passe_bande(250, 1200, 2), resonance(470, 3.0, 1.0)), True)
    rivets = np.zeros(n)
    coup = modes(nb(0.08), [(820, 0.012, 1.0), (1330, 0.008, 0.6), (2100, 0.005, 0.3)])
    for _ in range(14):
        placer(rivets, coup, float(rng.uniform(0, 3.0)), float(rng.uniform(0.3, 1.0)))
    sourd = filtrer(bruit(n, rng), produit(passe_bande(40, 300, 2), resonance(70, 1.5, 1.0)), True)
    y = norm_rms(x) + 0.3 * norm_rms(sourd) + 0.9 * norm_rms(tole) + 0.35 * norm_rms(rivets)
    return filtrer(y, passe_bande(35, 5000, 2), True), {"boucle": True, "gain_db": -8.0,
                                                         "niveau_rms_dbfs": -19.0,
                                                         "vitesse_ref_kmh": 50.0}


def grondement_survitesse():
    """Rame trop rapide : grondement fort du roulement réel le plus rapide (MP 89 CA, ≈ 57 km/h,
    bande 90-2 500 Hz, caisse 180 / 420 Hz renforcée) et vibrations de la caisse : claquements
    des panneaux, des portes et des sièges (modes 280 à 2 300 Hz, ≈ 30 par seconde au hasard),
    le tout battu par le lacet du bogie (4,3 et 7,1 Hz). Boucle de 4 s, sans bruit large
    bande (pas de grésillement)."""
    x, meta = _couche("rapide", (90, 2500), 4.0, -18.0)
    n = len(x)
    rng = rng_pour("grondement_survitesse")
    caisse = filtrer(x, somme(resonance(180, 1.5, 1.0), resonance(420, 2.0, 0.8)), True)
    vib = np.zeros(n)
    panneaux = [[(280, 0.018, 1.0), (450, 0.012, 0.7), (640, 0.009, 0.5)],
                [(980, 0.008, 1.0), (1500, 0.006, 0.6), (2300, 0.004, 0.3)],
                [(370, 0.015, 1.0), (820, 0.010, 0.6), (1250, 0.007, 0.4)]]
    for _ in range(int(30 * n / 44100)):
        p = panneaux[int(rng.integers(len(panneaux)))]
        coup = modes(nb(0.1), p) * (1 - np.exp(-temps(nb(0.1)) / 0.0006))
        placer(vib, coup, float(rng.uniform(0, n / 44100)), float(rng.uniform(0.2, 1.0)))
    t = temps(n)
    lacet = (1 + 0.35 * np.sin(DEUX_PI * frequence_bouclable(4.3, n) * t)
             + 0.2 * np.sin(DEUX_PI * frequence_bouclable(7.1, n) * t))
    y = (0.8 * norm_rms(x) + 0.7 * norm_rms(caisse) + 0.6 * norm_rms(vib)) * lacet
    y = filtrer(y, passe_bande(70, 5000, 2), True)
    meta = dict(meta)
    meta.update({"gain_db": -6.0, "niveau_rms_dbfs": -9.0})
    meta["sources"] = [dict(s, modifications=s["modifications"] + " ; caisse renforcée (180 / "
                            "420 Hz), claquements de panneaux de synthèse ajoutés, battement du "
                            "lacet (survitesse)") for s in meta["sources"]]
    return y, meta


# ------------------------------------------------------------ rames vues de l'extérieur

PASSAGE = ("bsb_3595", 2.0, 4.45)   # plateau du passage (rame à hauteur de l'auditeur)


def _passage_brut() -> np.ndarray:
    ident, a, b = PASSAGE
    x = adoucir(extrait(charger(ident, 44100), a, b), aigu=5500, grave=40)
    return filtrer(x, passe_bande(None, 4300, 4))


def _ref_passage(modif):
    ident, a, b = PASSAGE
    return [reference(ident, a, b, modif)]


def rame_ext_air_libre():
    x = boucler(_passage_brut(), 2.0, 0.3)
    return x, {"boucle": True, "gain_db": -6.0, "niveau_rms_dbfs": -18.0, "vitesse_ref_kmh": 40.0,
               "sources": _ref_passage("plateau du passage, mono, passe-bande 40-4 300 Hz (aucun souffle aigu), boucle")}


def rame_ext_souterrain():
    x = boucler(_passage_brut(), 2.0, 0.3)
    rng = rng_pour("rame_ext_souterrain")
    mouille = convoluer_circulaire(x, ri_station(rng))
    voute = produit(passe_bande(60, 6000, 1),
                    somme(_constante(0.6), resonance(320, 2.0, 0.7), resonance(1100, 2.5, 0.4)))
    y = 0.6 * norm_rms(x) + norm_rms(filtrer(mouille, voute, True))
    y = filtrer(y, passe_bande(None, 7000, 2), True)
    return y, {"boucle": True, "gain_db": -6.0, "niveau_rms_dbfs": -18.0, "vitesse_ref_kmh": 40.0,
               "sources": _ref_passage("plateau du passage, mono, voûte de station souterraine "
                                       "pré-calculée (traîne 1,8 s), passe-bas 7 kHz, boucle")}


def rame_ext_etouffee():
    x = boucler(_passage_brut(), 2.0, 0.3)
    y = filtrer(x, produit(passe_bande(45, 600, 2), somme(_constante(1.0), resonance(110, 1.2, 0.8))), True)
    return y, {"boucle": True, "gain_db": -6.0, "niveau_rms_dbfs": -20.0, "vitesse_ref_kmh": 40.0,
               "sources": _ref_passage("plateau du passage, mono, passe-bas 600 Hz (son à travers "
                                       "un mur, un escalier ou la caisse d'une rame), boucle")}


def croisement_tunnel():
    """Rame croisée en tunnel : passage réel (BigSoundBank 3596) dans un tunnel pré-calculé,
    plus le coup de pression de l'air quand les deux nez se croisent."""
    x = adoucir(extrait(charger("bsb_3596", 44100), 0.8, 6.6), aigu=9000, grave=40)
    rng = rng_pour("croisement_tunnel")
    x = _queue(x, 0.8)
    mouille = convoluer(x, ri_tunnel(rng), len(x))
    mouille = filtrer(mouille, produit(passe_bande(40, 3500, 2), somme(_constante(0.7), resonance(160, 1.2, 0.6))))
    y = 0.7 * x + 0.9 * norm_rms(mouille, np.sqrt(np.mean(x * x)))
    n = len(y)
    coup = modes(n, [(48, 0.12, 1.0), (75, 0.08, 0.6)], debut=1.35)
    souffle = filtrer(bruit(n, rng), passe_bande(60, 900, 2))
    t = temps(n)
    souffle *= np.exp(-((t - 1.6) / 0.45) ** 2)
    y = y + 0.6 * norm_rms(coup, np.sqrt(np.mean(y * y)) * 2) * (t >= 1.35) + 0.5 * norm_rms(souffle, np.sqrt(np.mean(y * y)))
    y = filtrer(y, passe_bande(35, 6000, 2))
    return fondu(y, 0.2, 0.6), {"boucle": False, "gain_db": -4.0, "sources": [reference(
        "bsb_3596", 0.8, 6.6, "mono, passe-bande 40-9 000 Hz, tunnel pré-calculé (traîne 1 s), "
        "coup de pression et souffle d'air ajoutés au croisement, fondus")]}


SONS = {"frotteur_rampe": frotteur_rampe, "roulement_fer": roulement_fer,
        "vibration_viaduc": vibration_viaduc, "grondement_survitesse": grondement_survitesse,
        "rame_ext_air_libre": rame_ext_air_libre,
        "rame_ext_souterrain": rame_ext_souterrain, "rame_ext_etouffee": rame_ext_etouffee,
        "croisement_tunnel": croisement_tunnel}
SONS.update({f"joint_piste_{lieu}": _joint(lieu) for lieu in LIEUX_JOINT})
SONS.update({f"aiguille_choc_{lieu}": _aiguille(lieu) for lieu in LIEUX_AIGUILLE})
