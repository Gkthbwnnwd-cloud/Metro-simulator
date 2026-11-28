"""Traction électronique (onduleurs) et compresseur (boucles)."""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, filtrer, frequence_bouclable, modes,
                    nb, norm_rms, passe_bande, placer, produit, resonance, rng_pour,
                    temps)


def _raies(n, t, raies):
    """Somme de sinus aux fréquences arrondies pour boucler [(f, amplitude, phase)]."""
    return sum(a * np.sin(DEUX_PI * frequence_bouclable(f, n) * t + p) for f, a, p in raies)


def moteur_traction():
    """Chant des moteurs asynchrones alimentés par onduleurs, à 40 km/h.

    Couche principale : sa hauteur suit la vitesse (pitch_scale = v / 40 km/h).
    Fondamental magnétique ≈ 420 Hz et harmoniques, raie d'encoches, raie voisine
    qui bat lentement (léger écart entre moteurs), un peu de bruit magnétique.
    """
    rng = rng_pour("moteur_traction")
    n = nb(2.0)
    t = temps(n)
    f1 = 420.0
    x = _raies(n, t, [(f1, 1.0, 0.0), (f1 + 1.5, 0.35, 0.7), (2 * f1, 0.3, 1.2),
                      (3 * f1, 0.45, 0.3), (4 * f1, 0.1, 2.0), (6 * f1, 0.18, 0.9),
                      (2.75 * f1, 0.12, 1.7), (9 * f1, 0.05, 0.2)])
    x *= 1 + 0.05 * np.sin(DEUX_PI * 0.5 * t)
    magnetique = filtrer(bruit(n, rng), produit(resonance(3 * f1, 6.0), passe_bande(300, 5000, 2)),
                         circulaire=True)
    return norm_rms(x) + 0.18 * norm_rms(magnetique), {"boucle": True, "gain_db": -9.0,
                                                       "vitesse_ref_kmh": 40}


def moteur_traction_haut():
    """Sifflement de découpage des onduleurs (fréquence porteuse et bandes latérales).

    Couche des démarrages : presque fixe aux basses vitesses, le directeur la fait
    monter par paliers (changements de mode de modulation), puis la retire vers 40 km/h.
    """
    rng = rng_pour("moteur_traction_haut")
    n = nb(2.0)
    t = temps(n)
    fc, fm = 1020.0, 48.0
    raies = [(fc, 1.0, 0.0)]
    for k, a in [(2, 0.55), (4, 0.2), (6, 0.08)]:
        raies += [(fc - k * fm, a, 0.4 * k), (fc + k * fm, a * 0.9, 1.3 * k)]
    raies += [(2 * fc - fm, 0.18, 0.5), (2 * fc + fm, 0.15, 2.2), (fc / 2, 0.06, 1.0)]
    x = _raies(n, t, raies)
    x *= 1 + 0.04 * bruit_lent(n, rng, 3.0)
    souffle = filtrer(bruit(n, rng), produit(resonance(fc, 3.0), passe_bande(500, 4000, 2)),
                      circulaire=True)
    return norm_rms(x) + 0.12 * norm_rms(souffle), {"boucle": True, "gain_db": -13.0}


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
    air = filtrer(bruit(n, rng), passe_bande(800, 6000, 1), circulaire=True)
    x = norm_rms(x) + 0.25 * norm_rms(moteur) + 0.18 * norm_rms(air)
    return x * (1 + 0.05 * np.sin(DEUX_PI * 0.25 * t)), {"boucle": True, "gain_db": -12.0}


SONS = {
    "moteur_traction": moteur_traction,
    "moteur_traction_haut": moteur_traction_haut,
    "compresseur": compresseur,
}
