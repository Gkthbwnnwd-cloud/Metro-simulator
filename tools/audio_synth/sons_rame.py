"""Couches de la rame MP89CC (pneus) tirées d'un enregistrement réel, complétées par synthèse.

Source principale : « Paris Métro Line 14 ride between two stations (I) », Mxsmanic,
Freesound 141591, CC0 (rame MP 89 CA : mêmes bogies, pneus et traction que la MP 89 CC).
Repères dans l'enregistrement (s) : 98,3 détente d'air, 100,4-104,8 onduleurs au
démarrage (porteuse ≈ 1 190 Hz), 105-116 accélération, 130-140 croisière,
153-161 freinage électrique (annonce enregistrée par-dessus : effacée, voir anti_voix).

Vitesses de référence : la raie principale du roulement est proportionnelle à la
vitesse. Le parcours Madeleine - Saint-Lazare donne ≈ 0,04 m par période, soit
v (km/h) ≈ 0,144 × f (Hz) : estimation à ±20 %, à corriger avec un enregistrement
dont on connaît la vitesse.
"""
import numpy as np

import sons_roulement
from commun import (DEUX_PI, bruit, bruit_lent, filtrer, fondu, frequence_bouclable, nb,
                    norm_rms, passe_bande, produit, resonance, rng_pour, somme, temps)
from sources_reelles import charger, reference
from traitement import (VARIANTES, anti_voix, aplatir, boucler, extrait, lieu, partie_tonale,
                        profil_spectral, suivre_raie)

SOURCE = "fs_141591"
KMH_PAR_HZ = 0.144
RAIES_AUXILIAIRES = (65.0, 130.0, 370.0, 740.0)   # fixes : convertisseur, ventilation


def _brut(debut: float, fin: float) -> np.ndarray:
    return extrait(charger(SOURCE, 22050), debut, fin)


def _sans_raies_fixes(x: np.ndarray) -> np.ndarray:
    """Retire les raies fixes des auxiliaires (elles iront dans ventilation_cabine)."""
    def g(f):
        r = np.ones_like(f)
        for fi in RAIES_AUXILIAIRES:
            r *= 1.0 - 0.9 * resonance(fi, 60.0)(f)
        return r
    return filtrer(x, g)


def _a_vitesse_fixe(debut, fin, f_depart=None, courbe=None, marge_voix=6.0):
    """Extrait nettoyé puis « aplati » à vitesse constante. Renvoie (signal, km/h)."""
    x = _sans_raies_fixes(_brut(debut, fin))
    if courbe is None:
        t, f = suivre_raie(x, f_depart, interdites=RAIES_AUXILIAIRES)
    else:
        t = np.linspace(0.0, fin - debut, 60)
        f = np.interp(t, *courbe)
    y, f_ref = aplatir(x, t, f)
    # Anti-voix après l'aplatissement : les raies du train, devenues fixes, sont épargnées.
    return anti_voix(y, marge_voix), round(KMH_PAR_HZ * f_ref, 1)


def _ref(debut, fin, modif):
    return [reference(SOURCE, debut, fin, modif)]


# ------------------------------------------------------------------ boucles de base (tunnel)

def _roulement():
    y, kmh = _a_vitesse_fixe(130.0, 140.0, f_depart=385.0)
    x = boucler(filtrer(y, passe_bande(150, 7500, 2)), 8.5, 0.8)
    return x, {"boucle": True, "gain_db": -4.0, "vitesse_ref_kmh": kmh, "niveau_rms_dbfs": -16.0,
               "sources": _ref(130.0, 140.0, "anti-voix, raies auxiliaires retirées, vitesse "
                               "rendue constante, bande 150-7 500 Hz, boucle en fondu")}


def _roulement_grave():
    y, kmh = _a_vitesse_fixe(105.0, 114.5, f_depart=190.0)
    reel = boucler(filtrer(y, passe_bande(25, 280, 3)), 8.0, 0.8, chercher=False)
    synth, _ = sons_roulement.roulement_pneus_grave()    # 8 s, renforce l'infra-grave
    x = 0.65 * norm_rms(reel) + 0.45 * norm_rms(synth)
    return x, {"boucle": True, "gain_db": -3.0, "vitesse_ref_kmh": kmh, "niveau_rms_dbfs": -15.0,
               "sources": _ref(105.0, 114.5, "anti-voix, vitesse rendue constante, bande "
                               "25-280 Hz, boucle, mêlé à une couche grave de synthèse")}


def _moteur():
    y, kmh = _a_vitesse_fixe(105.0, 114.5, f_depart=190.0)
    # Raies des moteurs + un peu du souffle magnétique voisin (évite un son « sinus pur »).
    raies = partie_tonale(y, 150, 4000, 3.0)
    souffle = filtrer(y, produit(passe_bande(180, 2500, 2), resonance(460, 1.5)))
    x = boucler(norm_rms(raies) + 0.45 * norm_rms(souffle), 6.0, 0.8)
    return x, {"boucle": True, "gain_db": -10.0, "vitesse_ref_kmh": kmh, "niveau_rms_dbfs": -18.0,
               "sources": _ref(105.0, 114.5, "anti-voix, vitesse rendue constante, raies des "
                               "moteurs isolées plus un peu de souffle filtré, boucle")}


def roues_guidage():
    """Roues de guidage horizontales sur les barres : souffle léger et rotation (synthèse).

    À 40 km/h, une roue de guidage (≈ 0,4 m de diamètre) tourne à ≈ 8,8 tours/s.
    """
    rng = rng_pour("roues_guidage")
    n = nb(4.0)
    t = temps(n)
    forme = produit(passe_bande(500, 4500, 2),
                    somme(lambda f: 0.3 + 0 * f, resonance(1450, 2.5), resonance(2700, 3.0, 0.5)))
    souffle = filtrer(bruit(n, rng), forme, circulaire=True)
    f_rot = frequence_bouclable(8.8, n)
    rotation = 1 + 0.25 * np.sin(DEUX_PI * f_rot * t) + 0.1 * np.sin(DEUX_PI * 2 * f_rot * t + 1.0)
    cliquetis = filtrer(bruit(n, rng), passe_bande(2500, 6500, 2), circulaire=True)
    cliquetis *= np.clip(bruit_lent(n, rng, 30.0), 0.0, None) ** 2
    x = norm_rms(souffle * rotation * (1 + 0.15 * bruit_lent(n, rng, 1.5))) + 0.2 * norm_rms(cliquetis)
    return x, {"boucle": True, "gain_db": -16.0, "vitesse_ref_kmh": 40, "niveau_rms_dbfs": -17.0}


# ------------------------------------------------------------------ couches sans variante

def moteur_traction_haut():
    """Porteuse des onduleurs (≈ 1 190 Hz) aux bas régimes, enregistrée au démarrage."""
    x = anti_voix(_brut(102.1, 104.8), 6.0)
    x = boucler(partie_tonale(x, 600, 4500, 8.0), 2.0, 0.5)
    return x, {"boucle": True, "gain_db": -14.0, "niveau_rms_dbfs": -18.0,
               "sources": _ref(102.1, 104.8, "anti-voix, raies des onduleurs isolées, boucle")}


def freinage_electrique():
    """Freinage électrique (récupération) : raies des moteurs pendant la décélération."""
    # Raie principale relevée sur le spectrogramme (le suivi automatique décroche ici).
    courbe = ([0.0, 1.5, 3.0, 5.0, 7.0, 8.4], [405.0, 365.0, 320.0, 270.0, 215.0, 182.0])
    y, kmh = _a_vitesse_fixe(153.0, 161.4, courbe=courbe, marge_voix=3.0)
    x = boucler(partie_tonale(y, 150, 3000, 3.0), 5.5, 0.8)
    return x, {"boucle": True, "gain_db": -9.0, "vitesse_ref_kmh": kmh, "niveau_rms_dbfs": -18.0,
               "sources": _ref(153.0, 161.4, "annonce effacée (anti-voix fort puis seules les "
                               "raies fixes gardées), vitesse rendue constante, boucle")}


def chuintement_air():
    """Détente d'air comprimé du frein à l'arrêt (« pschitt »), enregistrée en voiture."""
    x = filtrer(_brut(98.2, 99.75), passe_bande(600, 10000, 2))
    x = fondu(x - np.mean(x), 0.01, 0.35)
    return x, {"boucle": False, "gain_db": -8.0,
               "sources": _ref(98.2, 99.75, "passe-haut 600 Hz, fondus d'entrée et de sortie")}


def ventilation_cabine():
    """Ventilation et convertisseur auxiliaire à l'arrêt : bruit au spectre mesuré + raies.

    Le spectre du souffle est relevé sur un passage calme de l'enregistrement (rame à
    l'arrêt, portes fermées) ; le bruit est recréé (aucun son d'origine, donc aucune voix).
    """
    rng = rng_pour("ventilation_cabine")
    n = nb(6.0)
    t = temps(n)
    profil = profil_spectral(_brut(99.45, 100.35))
    souffle = filtrer(bruit(n, rng), produit(profil, passe_bande(40, 8000, 2)), circulaire=True)
    raies = [(65.0, 0.25), (130.0, 0.18), (370.0, 0.22), (740.0, 0.06)]
    ronfle = sum(a * np.sin(DEUX_PI * frequence_bouclable(f, n) * t + i)
                 for i, (f, a) in enumerate(raies))
    x = norm_rms(souffle * (1 + 0.05 * bruit_lent(n, rng, 0.7))) + norm_rms(ronfle) * 0.35
    return x, {"boucle": True, "gain_db": -14.0, "niveau_rms_dbfs": -17.0,
               "sources": _ref(99.45, 100.35, "spectre moyen mesuré seulement ; bruit et raies "
                               "recréés par synthèse")}


# ------------------------------------------------------------------ variantes de lieu

def _avec_variantes(nom, fabrique):
    """Déclare nom (tunnel), nom_station et nom_air_libre à partir d'une même boucle."""
    sons = {}
    cache = {}

    def faire(variante):
        def rendre():
            if "base" not in cache:
                cache["base"] = fabrique()
            x, meta = cache["base"]
            meta = dict(meta, lieu=variante)
            if variante == "air_libre":
                meta["niveau_rms_dbfs"] = meta["niveau_rms_dbfs"] - 2.0
            if "sources" in meta:
                meta["sources"] = [dict(s, modifications=s["modifications"]
                                        + f" ; variante « {variante} » pré-calculée")
                                   for s in meta["sources"]]
            return lieu(x, nom, variante), meta
        return rendre
    for variante in VARIANTES:
        sons[nom if variante == "tunnel" else f"{nom}_{variante}"] = faire(variante)
    return sons


SONS = {
    "moteur_traction_haut": moteur_traction_haut,
    "freinage_electrique": freinage_electrique,
    "chuintement_air": chuintement_air,
    "ventilation_cabine": ventilation_cabine,
}
SONS.update(_avec_variantes("roulement_pneus", _roulement))
SONS.update(_avec_variantes("roulement_pneus_grave", _roulement_grave))
SONS.update(_avec_variantes("roues_guidage", roues_guidage))
SONS.update(_avec_variantes("moteur_traction", _moteur))
