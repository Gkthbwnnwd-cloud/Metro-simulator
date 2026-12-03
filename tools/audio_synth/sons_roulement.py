"""Crissement en courbe serrée (boucle de synthèse, faute d'enregistrement libre).

Le roulement, les freins et les ambiances viennent d'enregistrements réels :
voir sons_rame.py et sons_reels.py. Ici, presque uniquement des raies (pas de « tapis »
de bruit) : le frottement large bande est réduit à un léger grain entre 1,5 et 4 kHz.
"""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, filtrer, nb, norm_rms, passe_bande,
                    phase_bouclable, produit, resonance, rng_pour, temps)


def crissement_courbe():
    """Crissement en courbe serrée : frottement des roues de guidage et du pneu.

    Quelques raies aiguës instables (glissement collé-glissé) sur un fond de friction.
    """
    rng = rng_pour("crissement_courbe")
    n = nb(4.0)
    t = temps(n)
    x = np.zeros(n)
    for f0, a in [(1890.0, 1.0), (2640.0, 0.55), (3370.0, 0.3)]:
        vib = 1 + 0.006 * np.sin(DEUX_PI * t / 2.0) + 0.004 * bruit_lent(n, rng, 3.0)
        amp = np.clip(0.6 + 0.5 * bruit_lent(n, rng, 2.0), 0.05, None)
        x += a * amp * np.sin(phase_bouclable(f0 * vib))
    friction = filtrer(bruit(n, rng), produit(passe_bande(1500, 4000, 2), resonance(2400, 2.5)),
                       circulaire=True)
    return norm_rms(x) + 0.12 * norm_rms(friction), {"boucle": True, "gain_db": -10.0,
                                                     "niveau_rms_dbfs": -20.0}


def vent_tunnel():
    """Souffle du tunnel à grande vitesse : air poussé par la rame, grave et rugueux,
    avec des rafales lentes (boucle sans couture, filtrage circulaire)."""
    rng = rng_pour("vent_tunnel")
    n = nb(8.0)
    grave = filtrer(bruit(n, rng), produit(passe_bande(60, 700, 2), resonance(140, 1.2, 1.5)),
                    circulaire=True)
    sifflement = filtrer(bruit(n, rng), passe_bande(900, 2600, 2), circulaire=True)
    rafales = np.clip(0.75 + 0.35 * bruit_lent(n, rng, 0.6), 0.3, None)
    x = rafales * (norm_rms(grave) + 0.25 * norm_rms(sifflement))
    return x, {"boucle": True, "gain_db": -8.0, "niveau_rms_dbfs": -18.0}


SONS = {"crissement_courbe": crissement_courbe, "vent_tunnel": vent_tunnel}
