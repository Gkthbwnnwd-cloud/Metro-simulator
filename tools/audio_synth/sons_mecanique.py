"""Petit choc de joint de barre de guidage (synthèse : modes amortis, quasiment sans bruit).

Les portes, l'avertisseur et la fin d'arrêt viennent d'enregistrements réels (sons_reels.py,
sons_rame.py).
"""
import numpy as np

from commun import bruit, filtrer, modes, nb, norm_rms, passe_bande, rng_pour, temps


def joint_rail():
    """Petit choc sourd d'un joint de barre de guidage sous le pneu."""
    rng = rng_pour("joint_rail")
    n = nb(0.25)
    x = modes(n, [(85, 0.05, 1.0), (140, 0.035, 0.6), (410, 0.018, 0.25), (1250, 0.006, 0.12)])
    clic = filtrer(bruit(n, rng), passe_bande(1500, 6000, 2)) * np.exp(-temps(n) / 0.003)
    x = x * (1 - np.exp(-temps(n) / 0.0012))             # attaque arrondie (caoutchouc)
    x = filtrer(x + 0.01 * norm_rms(clic), passe_bande(None, 3000, 2))   # choc sourd du pneu
    return x, {"boucle": False, "gain_db": -6.0}


SONS = {"joint_rail": joint_rail}
