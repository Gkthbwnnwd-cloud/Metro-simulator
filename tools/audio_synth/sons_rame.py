"""Couches de la rame MP89CC (pneus) tirées d'un enregistrement réel, nettoyées en douceur.

Source : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic, Freesound 141591,
CC0 (rame MP 89 CA : mêmes bogies, pneus et traction que la MP 89 CC).
Repères (s) : 33-46,5 arrêt en station (auxiliaires seuls), 98,3 détente d'air,
100,4-104,8 onduleurs au démarrage, 104-114 accélération (27 → 48 km/h), 114,5-126 palier
≈ 48 km/h, 131-148 croisière ≈ 57 km/h, 153-161,4 freinage électrique (annonce par-dessus),
159,6-163,4 fin d'arrêt.

Plusieurs enregistrements à des vitesses différentes (lent, moyen, rapide) : le directeur
fait un fondu de l'un à l'autre et ne règle la hauteur qu'entre 0,6 et 1,6 (au-delà, un
son étiré « grogne » ou « grésille »). Vitesse estimée par la raie principale du roulement :
v (km/h) ≈ 0,144 × f (Hz), à ±20 %.
"""
import numpy as np

from commun import fondu, norm_rms, passe_bande, filtrer, resonance
from lieux import NIVEAU_DB, VARIANTES, lieu
from sources_reelles import charger, reference
from traitement import (adoucir, anti_voix, aplatir, boucler, debruiter, extrait,
                        partie_tonale, suivre_raie)

SOURCE = "fs_141591"
KMH_PAR_HZ = 0.144
RAIES_AUXILIAIRES = (65.0, 130.0, 370.0, 740.0)   # fixes : convertisseur, ventilation
# nom : (début s, fin s, raie de départ Hz, durée de boucle s)
VITESSES = {"lent": (104.0, 108.2, 187.0, 3.0), "moyen": (114.5, 126.0, 333.0, 9.0),
            "rapide": (131.0, 148.0, 395.0, 12.0)}


def _brut(debut: float, fin: float) -> np.ndarray:
    return extrait(charger(SOURCE, 44100), debut, fin)


def _propre(x: np.ndarray, aigu: float = 8000.0) -> np.ndarray:
    """Souffle du micro réduit au-dessus de 3 kHz, passe-bas doux, pas d'infra-grave."""
    return adoucir(debruiter(x), aigu=aigu)


def _sans_raies_fixes(x: np.ndarray) -> np.ndarray:
    """Retire les raies fixes des auxiliaires (elles sont dans ventilation_cabine)."""
    def g(f):
        r = np.ones_like(f)
        for fi in RAIES_AUXILIAIRES:
            r *= 1.0 - 0.9 * resonance(fi, 60.0)(f)
        return r
    return filtrer(x, g)


_cache: dict = {}


def _a_vitesse_fixe(debut, fin, f_depart):
    """Extrait nettoyé puis « aplati » à vitesse constante. Renvoie (signal, km/h)."""
    cle = (debut, fin)
    if cle not in _cache:
        x = _sans_raies_fixes(_propre(_brut(debut, fin)))
        t, f = suivre_raie(x, f_depart, interdites=RAIES_AUXILIAIRES)
        y, f_ref = aplatir(x, t, f)
        _cache[cle] = (y, round(KMH_PAR_HZ * f_ref, 1))
    return _cache[cle]


def _ref(debut, fin, modif):
    return [reference(SOURCE, debut, fin, modif)]


NETTOYAGE = ("réduction douce du souffle au-dessus de 3 kHz (plancher -12 dB), passe-bas "
             "doux 8 kHz, passe-haut 30 Hz, raies auxiliaires retirées, vitesse rendue "
             "constante, boucle en fondu long")


def _couche(vitesse, bande, duree=None, niveau=-16.0):
    debut, fin, f0, d = VITESSES[vitesse]
    y, kmh = _a_vitesse_fixe(debut, fin, f0)
    x = boucler(filtrer(y, passe_bande(*bande, 2)), duree or d, 1.0)
    return x, {"boucle": True, "gain_db": -4.0, "vitesse_ref_kmh": kmh, "niveau_rms_dbfs": niveau,
               "sources": _ref(debut, fin, NETTOYAGE + f" ; bande {bande[0]}-{bande[1]} Hz")}


def _moteur():
    debut, fin, f0, _ = VITESSES["lent"]
    y, kmh = _a_vitesse_fixe(debut, fin, f0)
    x = boucler(partie_tonale(y, 150, 4000, 4.0), 3.0, 0.8)
    return x, {"boucle": True, "gain_db": -10.0, "vitesse_ref_kmh": kmh, "niveau_rms_dbfs": -19.0,
               "sources": _ref(debut, fin, "raies des moteurs isolées (souffle retiré), "
                               "vitesse rendue constante, boucle")}


def moteur_traction_haut():
    """Porteuse des onduleurs (≈ 1 190 Hz) aux bas régimes, enregistrée au démarrage."""
    x = boucler(partie_tonale(_brut(102.1, 104.8), 600, 4500, 8.0), 2.0, 0.5)
    return x, {"boucle": True, "gain_db": -14.0, "niveau_rms_dbfs": -20.0,
               "sources": _ref(102.1, 104.8, "raies des onduleurs isolées, boucle")}


def freinage_electrique():
    """Freinage électrique : raies des moteurs pendant la décélération (annonce effacée)."""
    courbe = ([0.0, 1.5, 3.0, 5.0, 7.0, 8.4], [405.0, 365.0, 320.0, 270.0, 215.0, 182.0])
    x = _sans_raies_fixes(_brut(153.0, 161.4))
    t = np.linspace(0.0, 8.4, 60)
    y, f_ref = aplatir(x, t, np.interp(t, *courbe))
    y = partie_tonale(anti_voix(partie_tonale(y, 150, 3000, 3.0), 3.0), 150, 3000, 3.0)
    x = boucler(y, 5.5, 0.8)
    return x, {"boucle": True, "gain_db": -9.0, "vitesse_ref_kmh": round(KMH_PAR_HZ * f_ref, 1),
               "niveau_rms_dbfs": -19.0,
               "sources": _ref(153.0, 161.4, "seules les raies des moteurs gardées (l'annonce "
                               "enregistrée par-dessus disparaît), vitesse constante, boucle")}


def freinage():
    """Frottement de fin de freinage (raies des moteurs retirées), boucle courte."""
    x = _propre(_brut(157.0, 161.3), aigu=5000.0)
    x = x - partie_tonale(x, 100, 4000, 6.0)
    x = boucler(filtrer(x, passe_bande(200, 3500, 2)), 3.0, 0.8)
    return x, {"boucle": True, "gain_db": -8.0, "niveau_rms_dbfs": -20.0,
               "sources": _ref(157.0, 161.3, "raies des moteurs retirées, bande 200-3 500 Hz, "
                               "souffle réduit, boucle")}


def chuintement_air():
    """Détente d'air comprimé du frein à l'arrêt (« pschitt »), enregistrée en voiture."""
    x = filtrer(debruiter(_brut(98.2, 99.75), f_debut=5000, plancher_db=-8), passe_bande(500, 10000, 2))
    return fondu(x - np.mean(x), 0.01, 0.35), {
        "boucle": False, "gain_db": -8.0,
        "sources": _ref(98.2, 99.75, "passe-bande 500-10 000 Hz, souffle de fond réduit, fondus")}


def frein_fin_arret():
    """Fin d'arrêt réelle : derniers tours de roue, tassement de la caisse."""
    x = _propre(_brut(159.6, 163.4), aigu=7000.0)
    return fondu(x, 0.15, 0.6), {"boucle": False, "gain_db": -7.0,
                                 "sources": _ref(159.6, 163.4, NETTOYAGE.split(", raies")[0])}


def ventilation_cabine():
    """Ventilation et convertisseur auxiliaire, rame à l'arrêt en station (portes fermées)."""
    x = boucler(_propre(_brut(33.0, 46.5), aigu=6000.0), 12.0, 1.2)
    return x, {"boucle": True, "gain_db": -14.0, "niveau_rms_dbfs": -20.0,
               "sources": _ref(33.0, 46.5, "souffle réduit, passe-bas doux 6 kHz, boucle")}


def _avec_variantes(nom, fabrique):
    """Déclare nom (tunnel), nom_station et nom_air_libre à partir d'une même boucle."""
    sons, cache = {}, {}

    def faire(variante):
        def rendre():
            if "base" not in cache:
                cache["base"] = fabrique()
            x, meta = cache["base"]
            meta = dict(meta, lieu=variante)
            meta["niveau_rms_dbfs"] = meta["niveau_rms_dbfs"] + NIVEAU_DB[variante]
            meta["sources"] = [dict(s, modifications=s["modifications"]
                                    + f" ; variante « {variante} » pré-calculée")
                               for s in meta["sources"]]
            return lieu(x, nom, variante), meta
        return rendre
    for variante in VARIANTES:
        sons[nom if variante == "tunnel" else f"{nom}_{variante}"] = faire(variante)
    return sons


SONS = {"moteur_traction_haut": moteur_traction_haut, "freinage_electrique": freinage_electrique,
        "freinage": freinage, "chuintement_air": chuintement_air,
        "frein_fin_arret": frein_fin_arret, "ventilation_cabine": ventilation_cabine}
for _v in VITESSES:
    SONS.update(_avec_variantes(f"roulement_pneus_{_v}",
                                lambda v=_v: _couche(v, (40, 7000), niveau=-15.0)))
SONS.update(_avec_variantes("roulement_pneus_grave", lambda: _couche("moyen", (30, 260), 9.0, -16.0)))
SONS.update(_avec_variantes("roues_guidage", lambda: _couche("moyen", (700, 5000), 9.0, -17.0)))
SONS.update(_avec_variantes("moteur_traction", _moteur))
