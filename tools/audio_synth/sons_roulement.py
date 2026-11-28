"""Roulement sur pneus, freins, crissement en courbe, grondement de tunnel (boucles)."""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, convoluer_circulaire, filtrer,
                    frequence_bouclable, nb, norm_rms, passe_bande, pente,
                    phase_bouclable, produit, reponse_impulsionnelle, resonance,
                    rng_pour, somme, temps)


def roulement_pneus():
    """Roulement doux d'une rame sur pneus à 40 km/h (vitesse de référence).

    Bruit de contact pneu/piste large bande (maximum vers 800 Hz), légère
    modulation par la rotation des roues (~3,5 tours/s) et par la piste,
    plus le bourdonnement des sculptures du pneu (≈ 175 Hz).
    """
    rng = rng_pour("roulement_pneus")
    n = nb(8.0)
    t = temps(n)
    forme = produit(passe_bande(70, 4500, 2), pente(-2.0),
                    somme(lambda f: 0.35 + 0 * f, resonance(850, 0.9),
                          resonance(320, 1.2, 0.5), resonance(2100, 2.0, 0.15)))
    x = filtrer(bruit(n, rng), forme, circulaire=True)
    mod = (1 + 0.12 * np.sin(DEUX_PI * 0.5 * t) + 0.07 * np.sin(DEUX_PI * 1.25 * t + 1.3)
           + 0.06 * bruit_lent(n, rng, 4.0))
    rotation = 1 + 0.05 * np.sin(DEUX_PI * 3.5 * t)
    x = norm_rms(x * mod * rotation)
    sculptures = sum(a * np.sin(DEUX_PI * h * 175.0 * t + p)
                     for h, a, p in [(1, 1.0, 0.0), (2, 0.45, 1.1), (3, 0.2, 2.3)])
    sculptures *= 1 + 0.3 * np.sin(DEUX_PI * 3.5 * t)
    return x + 0.16 * norm_rms(sculptures), {"boucle": True, "gain_db": -4.0,
                                             "vitesse_ref_kmh": 40}


def roulement_pneus_grave():
    """Couche grave : grondement de caisse et de bogie, dominant aux basses vitesses."""
    rng = rng_pour("roulement_pneus_grave")
    n = nb(8.0)
    t = temps(n)
    forme = produit(passe_bande(22, 190, 3), pente(-4.0, 100),
                    somme(lambda f: 0.4 + 0 * f, resonance(46, 4.0), resonance(72, 3.0, 0.7),
                          resonance(118, 3.0, 0.35)))
    x = filtrer(bruit(n, rng), forme, circulaire=True)
    mod = 1 + 0.18 * np.sin(DEUX_PI * 0.75 * t + 0.4) + 0.1 * bruit_lent(n, rng, 2.5)
    return norm_rms(x * mod), {"boucle": True, "gain_db": -3.0, "vitesse_ref_kmh": 40}


def freinage():
    """Frottement des semelles de frein : bruit granuleux médium-aigu et râle grave."""
    rng = rng_pour("freinage")
    n = nb(4.0)
    t = temps(n)
    forme = produit(passe_bande(500, 4200, 2),
                    somme(lambda f: 0.3 + 0 * f, resonance(1450, 3.0), resonance(2800, 4.0, 0.6)))
    frottement = filtrer(bruit(n, rng), forme, circulaire=True)
    grain = 1 + 0.35 * bruit_lent(n, rng, 18.0)          # irrégularités du contact
    rale_f = 118.0 * (1 + 0.02 * np.sin(DEUX_PI * t / 4.0))
    ph = phase_bouclable(rale_f)
    rale = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)) * (1 + 0.4 * bruit_lent(n, rng, 6.0))
    x = norm_rms(frottement * np.abs(grain)) + 0.22 * norm_rms(rale)
    return x, {"boucle": True, "gain_db": -6.0}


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
    friction = filtrer(bruit(n, rng), produit(passe_bande(1300, 5000, 2), resonance(2400, 1.5)),
                       circulaire=True)
    return norm_rms(x) + 0.5 * norm_rms(friction), {"boucle": True, "gain_db": -10.0}


def ambiance_tunnel():
    """Grondement de tunnel : souffle de la ventilation et écho grave du train.

    Réverbération courte de tunnel pré-calculée (convolution circulaire).
    """
    rng = rng_pour("ambiance_tunnel")
    n = nb(10.0)
    t = temps(n)
    gronde = filtrer(bruit(n, rng), produit(passe_bande(25, 220, 3), pente(-3.0, 100),
                                            somme(lambda f: 0.5 + 0 * f, resonance(55, 3.0))),
                     circulaire=True)
    souffle = filtrer(bruit(n, rng), produit(passe_bande(150, 1800, 1), pente(-3.0)),
                      circulaire=True)
    f_ronfle = frequence_bouclable(100.0, n)
    ronfle = np.sin(DEUX_PI * f_ronfle * t) + 0.3 * np.sin(DEUX_PI * 2 * f_ronfle * t)
    sec = (norm_rms(gronde) * (1 + 0.25 * bruit_lent(n, rng, 0.8))
           + 0.35 * norm_rms(souffle) * (1 + 0.15 * np.sin(DEUX_PI * t / 5.0))
           + 0.04 * norm_rms(ronfle))
    ri = reponse_impulsionnelle(rng, 1.2, 1.4, 0.9, 0.4, [(0.0, 1.0), (0.023, 0.4), (0.061, 0.25)])
    mouille = convoluer_circulaire(sec, ri)
    return 0.5 * norm_rms(sec) + norm_rms(mouille), {"boucle": True, "gain_db": -8.0}


SONS = {
    "roulement_pneus": roulement_pneus,
    "roulement_pneus_grave": roulement_pneus_grave,
    "freinage": freinage,
    "crissement_courbe": crissement_courbe,
    "ambiance_tunnel": ambiance_tunnel,
}
