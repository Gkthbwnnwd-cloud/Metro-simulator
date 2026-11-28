"""Compresseur d'air (boucle de synthèse : aucun enregistrement libre de MP89 trouvé).

Les moteurs et onduleurs viennent maintenant d'un enregistrement réel : voir sons_rame.py.
"""
import numpy as np

from commun import (DEUX_PI, bruit, filtrer, frequence_bouclable, modes, nb, norm_rms,
                    passe_bande, placer, rng_pour, temps)


def compresseur():
    """Compresseur d'air à pistons : battements à 22 Hz, ronflement du moteur, soupapes."""
    rng = rng_pour("compresseur")
    n = nb(4.0)
    t = temps(n)
    x = np.zeros(n)
    choc = modes(nb(0.06), [(92, 0.018, 1.0), (185, 0.012, 0.6), (340, 0.008, 0.35)])
    soupape = filtrer(bruit(nb(0.03), rng), passe_bande(1200, 3500, 2)) * np.exp(
        -temps(nb(0.03)) / 0.006)
    periode = 4.0 / 88                                   # 88 coups sur la boucle = 22 Hz
    for i in range(88):
        g = (1.0 if i % 2 == 0 else 0.7) * (1 + 0.08 * rng.standard_normal())
        placer(x, choc, i * periode, g)
        placer(x, soupape, i * periode + 0.004, 0.25 * g)
    f_moteur = frequence_bouclable(147.0, n)
    moteur = sum(a * np.sin(DEUX_PI * h * f_moteur * t) for h, a in [(1, 1.0), (2, 0.5), (4, 0.2)])
    x = norm_rms(x) + 0.25 * norm_rms(moteur)            # pas de souffle large bande
    x = filtrer(x, passe_bande(40, 3000, 2), circulaire=True)
    return x * (1 + 0.05 * np.sin(DEUX_PI * 0.25 * t)), {"boucle": True, "gain_db": -12.0,
                                                          "niveau_rms_dbfs": -24.0}


SONS = {"compresseur": compresseur}
