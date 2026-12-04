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
                    norm_rms, passe_bande, phase_bouclable, produit, reponse_impulsionnelle,
                    resonance, rng_pour, somme, temps)
from lieux import ri_station, ri_tunnel
from sons_rame import _couche
from sources_reelles import charger, reference
from traitement import adoucir, boucler, extrait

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


# ------------------------------------------------------------ joints de piste (pneus)

def _joint_sec() -> np.ndarray:
    """Pneu sur un joint de piste : « toum » sourd (caoutchouc, suspension) et léger clic du
    galet de guidage sur le joint de la barre, 12 ms après (même bogie)."""
    rng = rng_pour("joint_piste")
    n = nb(0.32)
    x = modes(n, [(72, 0.06, 1.0), (118, 0.045, 0.7), (240, 0.025, 0.35), (520, 0.012, 0.15)])
    x = x * (1 - np.exp(-temps(n) / 0.0018))            # attaque arrondie par le pneu
    clic = filtrer(bruit(n, rng), produit(passe_bande(900, 3500, 2), resonance(1700, 3.0)))
    clic *= np.exp(-np.maximum(temps(n) - 0.012, 0) / 0.004) * (temps(n) >= 0.012)
    x = norm_rms(x) + 0.05 * norm_rms(clic)
    return filtrer(x, passe_bande(40, 4000, 2))


def _joint(lieu):
    def fabrique():
        y = _lieu_ponctuel(_joint_sec(), "joint_piste", lieu)
        return fondu(y, 0.0005, 0.03), {"boucle": False, "gain_db": -6.0}
    return fabrique


# ------------------------------------------------------------ aiguilles (roues en acier)

def _aiguille_sec() -> np.ndarray:
    """Roue de sécurité en acier qui frappe la lame ou le cœur : choc métallique bref,
    partiels inharmoniques (rail et roue), plus un coup sourd de la caisse."""
    rng = rng_pour("aiguille_choc")
    n = nb(0.5)
    metal = modes(n, [(530, 0.09, 1.0), (1210, 0.06, 0.7), (1870, 0.045, 0.5),
                      (2650, 0.03, 0.35), (3480, 0.02, 0.2)])
    metal *= 1 - np.exp(-temps(n) / 0.0004)
    coup = modes(n, [(95, 0.05, 1.0), (160, 0.035, 0.6)]) * (1 - np.exp(-temps(n) / 0.001))
    frappe = filtrer(bruit(n, rng), passe_bande(1500, 4500, 2)) * np.exp(-temps(n) / 0.002)
    x = norm_rms(metal) + 0.8 * norm_rms(coup) + 0.15 * norm_rms(frappe)
    return filtrer(x, passe_bande(50, 5000, 2))


def _aiguille(lieu):
    def fabrique():
        y = _lieu_ponctuel(_aiguille_sec(), "aiguille_choc", lieu)
        return fondu(y, 0.0003, 0.04), {"boucle": False, "gain_db": -5.0}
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


def roulement_fer():
    """Roues de sécurité en acier qui roulent sur les rails de l'aiguille : le roulement réel
    de la rame (bande 150-3 500 Hz) avec les résonances d'un contact acier sur acier
    (bandes étroites ≈ 900, 2 100, 3 100 Hz) et un léger battement."""
    x, meta = _couche("moyen", (150, 3500), 3.0, -19.0)
    n = len(x)
    rng = rng_pour("roulement_fer")
    acier = filtrer(x, somme(resonance(900, 9.0, 1.0), resonance(2100, 12.0, 0.8),
                             resonance(3100, 14.0, 0.5)), True)
    t = temps(n)
    chant = np.zeros(n)
    for f0, a in [(905.0, 0.5), (2110.0, 0.3)]:
        chant += a * np.sin(phase_bouclable(f0 * (1 + 0.003 * bruit_lent(n, rng, 2.0))))
    y = 0.6 * norm_rms(x) + norm_rms(acier) + 0.25 * norm_rms(chant)
    y *= 1 + 0.15 * np.sin(DEUX_PI * frequence_bouclable(6.0, n) * t)  # battement des essieux, bouclé
    meta = dict(meta)
    meta.update({"gain_db": -8.0, "niveau_rms_dbfs": -20.0})
    meta["sources"] = [dict(s, modifications=s["modifications"] + " ; résonances acier sur acier "
                            "ajoutées (roues de sécurité sur les rails de l'aiguille), battement")
                       for s in meta["sources"]]
    return y, meta


def vibration_viaduc():
    """Grondement du tablier métallique d'un viaduc au passage de la rame : modes graves
    entretenus par le roulement, sans souffle (boucle de 3 s, raies bouclables)."""
    rng = rng_pour("vibration_viaduc")
    n = nb(3.0)
    x = np.zeros(n)
    for f0, a in [(47.0, 0.6), (58.0, 1.0), (83.0, 0.8), (127.0, 0.5), (196.0, 0.3), (415.0, 0.1)]:
        amp = np.clip(0.7 + 0.4 * bruit_lent(n, rng, 1.5), 0.2, None)
        x += a * amp * np.sin(phase_bouclable(f0 * (1 + 0.004 * bruit_lent(n, rng, 0.8))))
    sourd = filtrer(bruit(n, rng), produit(passe_bande(40, 300, 2), resonance(70, 1.5, 1.0)), True)
    y = norm_rms(x) + 0.35 * norm_rms(sourd)
    return filtrer(y, passe_bande(35, None, 2), True), {"boucle": True, "gain_db": -8.0,
                                                         "niveau_rms_dbfs": -19.0,
                                                         "vitesse_ref_kmh": 50.0}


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
        "vibration_viaduc": vibration_viaduc, "rame_ext_air_libre": rame_ext_air_libre,
        "rame_ext_souterrain": rame_ext_souterrain, "rame_ext_etouffee": rame_ext_etouffee,
        "croisement_tunnel": croisement_tunnel}
SONS.update({f"joint_piste_{lieu}": _joint(lieu) for lieu in LIEUX_JOINT})
SONS.update({f"aiguille_choc_{lieu}": _aiguille(lieu) for lieu in LIEUX_AIGUILLE})
