"""Signaux d'interface : courts, nets et très différents les uns des autres.

Le joueur se repère à l'oreille, chaque signal a donc une « signature » propre :
- cran        : clic métallique sec, aigu, unique ;
- cran_neutre : double clic plus grave (« clac-cloc ») ;
- bouton      : « pop » rond et doux qui descend ;
- bip_repere  : bip pur très court ;
- alerte      : deux tons alternés, insistant ;
- urgence     : bourdon grave et rugueux + grand jet d'air ;
- radio_bip   : souffle radio puis deux tons montants, bande étroite « talkie ».
"""
import numpy as np

from commun import (DEUX_PI, bruit, env_ad, env_trapeze, filtrer, modes, nb, norm_rms,
                    passe_bande, phase_libre, rng_pour, temps)


def _carre_doux(t, f, harmoniques: int = 7):
    """Onde carrée à bande limitée (harmoniques impairs)."""
    return sum(np.sin(DEUX_PI * k * f * t) / k for k in range(1, harmoniques + 1, 2))


def _dents_de_scie(ph, f0: float, f_max: float = 7000.0):
    return sum(np.sin(h * ph) / h for h in range(1, int(f_max / f0)))


def cran():
    rng = rng_pour("cran")
    n = nb(0.06)
    x = modes(n, [(3100, 0.006, 1.0), (5200, 0.004, 0.5), (1700, 0.01, 0.4)])
    clic = filtrer(bruit(n, rng), passe_bande(2500, None, 2)) * np.exp(-temps(n) / 0.0015)
    return x + 0.15 * norm_rms(clic), {"boucle": False, "gain_db": -4.0}


def cran_neutre():
    rng = rng_pour("cran_neutre")
    n = nb(0.24)
    x = modes(n, [(1250, 0.008, 1.0), (2300, 0.004, 0.4)])
    x += modes(n, [(700, 0.012, 0.9), (260, 0.03, 0.8), (1500, 0.004, 0.3)], debut=0.09)
    clic = filtrer(bruit(n, rng), passe_bande(1200, 5000, 2)) * np.exp(-temps(n) / 0.002)
    return x + 0.08 * norm_rms(clic), {"boucle": False, "gain_db": -4.0}


def bip_repere():
    n = nb(0.12)
    t = temps(n)
    x = np.sin(DEUX_PI * 1568.0 * t) * env_trapeze(n, 0.0, 0.005, 0.12, 0.02)
    return x, {"boucle": False, "gain_db": -6.0}


def alerte():
    """Survitesse : si5 / fa#5 alternés, quatre fois (1,2 s)."""
    n = nb(1.2)
    t = temps(n)
    x = np.zeros(n)
    for i in range(8):
        f = 988.0 if i % 2 == 0 else 740.0
        env = env_trapeze(n, i * 0.15, 0.006, i * 0.15 + 0.14, 0.01)
        x += _carre_doux(t, f) * env
    return x, {"boucle": False, "gain_db": -3.0}


def urgence():
    """Freinage d'urgence : bourdon grave rugueux (3 impulsions) et vidange d'air brutale."""
    rng = rng_pour("urgence")
    n = nb(2.2)
    ph = phase_libre(np.full(n, 233.0))
    bourdon = _dents_de_scie(ph, 233.0) + 0.6 * _dents_de_scie(phase_libre(np.full(n, 246.0)), 246.0)
    bourdon *= sum(env_trapeze(n, d, 0.01, d + 0.4, 0.03) for d in (0.0, 0.55, 1.1))
    air = norm_rms(filtrer(bruit(n, rng), passe_bande(500, 7000, 1))) * env_ad(n, 0.01, 0.9)
    x = np.tanh(0.8 * norm_rms(bourdon)) + 0.45 * air
    return x, {"boucle": False, "gain_db": -1.0}


def radio_bip():
    rng = rng_pour("radio_bip")
    n = nb(0.4)
    t = temps(n)
    souffle = norm_rms(bruit(n, rng)) * env_trapeze(n, 0.0, 0.005, 0.06, 0.02)
    ton = (np.sin(DEUX_PI * 1209.0 * t) * env_trapeze(n, 0.08, 0.005, 0.19, 0.01)
           + np.sin(DEUX_PI * 1633.0 * t) * env_trapeze(n, 0.22, 0.005, 0.36, 0.015))
    x = np.tanh(2.0 * (0.25 * souffle + ton))         # légère saturation de haut-parleur radio
    x = filtrer(x, passe_bande(350, 3000, 3))
    return x, {"boucle": False, "gain_db": -5.0}


def bouton():
    rng = rng_pour("bouton")
    n = nb(0.09)
    t = temps(n)
    f = 520.0 + 160.0 * np.exp(-t / 0.012)
    x = np.sin(phase_libre(f)) * env_ad(n, 0.002, 0.025)
    clic = filtrer(bruit(n, rng), passe_bande(1000, 4000, 2)) * np.exp(-t / 0.001)
    return x + 0.05 * norm_rms(clic), {"boucle": False, "gain_db": -6.0}


SONS = {
    "cran": cran,
    "cran_neutre": cran_neutre,
    "bip_repere": bip_repere,
    "alerte": alerte,
    "urgence": urgence,
    "radio_bip": radio_bip,
    "bouton": bouton,
}
