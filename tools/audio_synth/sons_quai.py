"""Ambiance de quai : murmure de voyageurs, pas, souffle de station,
avec la réverbération d'une voûte carrelée PRÉ-CALCULÉE (aucun effet en temps réel).

Le murmure est fait de « syllabes » voisées synthétiques (fondamental 95-230 Hz,
formants de voyelles) groupées en phrases, pour une quinzaine de personnes à
différentes distances. Aucune parole compréhensible : seulement un brouhaha.
Tout est placé circulairement puis convolué circulairement : la boucle de 20 s
est continue, réverbération comprise.
"""
import numpy as np

from commun import (DEUX_PI, bruit, bruit_lent, convoluer_circulaire, filtrer,
                    frequence_bouclable, modes, nb, norm_rms, passe_bande, pente,
                    phase_libre, placer, produit, reponse_impulsionnelle, rng_pour, temps)

DUREE = 20.0

# Formants approximatifs (F1, F2, F3) de quelques voyelles.
VOYELLES = [(730, 1090, 2440), (270, 2290, 3010), (300, 870, 2240),
            (530, 1840, 2480), (570, 840, 2410), (440, 1020, 2240), (390, 1990, 2550)]


def _poids_formants(f: np.ndarray, formants) -> np.ndarray:
    poids = np.zeros_like(f)
    for i, fo in enumerate(formants):
        largeur = 80.0 + 40.0 * i
        poids += (0.9 ** i) / (1.0 + ((f - fo) / largeur) ** 2)
    return poids


def _syllabe(rng, f0: float, duree: float) -> np.ndarray:
    """Une syllabe voisée : harmoniques de f0 pondérés par les formants d'une voyelle."""
    n = nb(duree)
    t = temps(n)
    glisse = f0 * (1 + rng.uniform(-0.12, 0.12) * t / duree)
    ph = phase_libre(glisse)
    formants = VOYELLES[rng.integers(len(VOYELLES))]
    harm = np.arange(1, int(3800 / f0))
    poids = _poids_formants(harm * f0, formants) / harm ** 0.5
    x = np.zeros(n)
    for h, p in zip(harm, poids):
        x += p * np.sin(h * ph + rng.uniform(0, DEUX_PI))
    env = np.sin(np.pi * np.clip(t / duree, 0, 1)) ** 1.5
    return x * env


def _murmure(rng, n: int) -> np.ndarray:
    sortie = np.zeros(n)
    fricatives = filtrer(bruit(nb(2.0), rng), passe_bande(3000, 7500, 2))
    for _ in range(15):
        f0 = rng.uniform(95, 230)
        distance = rng.uniform(0.25, 1.0)
        position = rng.uniform(0, DUREE)
        while position < DUREE + rng.uniform(0, 4):     # alternance phrases / silences
            for _ in range(rng.integers(3, 11)):
                d = rng.uniform(0.12, 0.26)
                placer(sortie, _syllabe(rng, f0 * rng.uniform(0.92, 1.08), d), position, distance)
                if rng.random() < 0.3:
                    i = rng.integers(0, len(fricatives) - nb(0.05))
                    bout = fricatives[i:i + nb(0.05)] * np.hanning(nb(0.05))
                    placer(sortie, bout, position + d, 0.15 * distance)
                position += d + rng.uniform(0.0, 0.06)
            position += rng.uniform(0.6, 2.5)
    return sortie


def _pas(rng, n: int) -> np.ndarray:
    """Pas de quelques passants (talons sur le carrelage)."""
    sortie = np.zeros(n)
    for _ in range(5):
        cadence = rng.uniform(0.48, 0.6)
        debut = rng.uniform(0, DUREE)
        for k in range(rng.integers(5, 12)):
            g = rng.uniform(0.15, 0.35) * (1.0 if k % 2 == 0 else 0.8)
            talon = modes(nb(0.08), [(rng.uniform(800, 1100), 0.012, 1.0),
                                     (rng.uniform(2000, 2600), 0.006, 0.5), (160, 0.03, 0.6)])
            talon *= 1 - np.exp(-temps(len(talon)) / 0.0008)
            placer(sortie, talon, debut + k * cadence, g)
    return sortie


def ambiance_quai():
    rng = rng_pour("ambiance_quai")
    n = nb(DUREE)
    t = temps(n)
    voix = filtrer(_murmure(rng, n), passe_bande(90, 4500, 2), circulaire=True)
    pas = _pas(rng, n)
    station = filtrer(bruit(n, rng), produit(passe_bande(30, 900, 2), pente(-3.0, 100)),
                      circulaire=True) * (1 + 0.2 * bruit_lent(n, rng, 0.5))
    f_ronfle = frequence_bouclable(100.0, n)
    ronfle = np.sin(DEUX_PI * f_ronfle * t) + 0.4 * np.sin(DEUX_PI * 3 * f_ronfle * t)
    sec = norm_rms(voix) + 0.35 * norm_rms(pas) + 0.45 * norm_rms(station) + 0.03 * norm_rms(ronfle)
    # Voûte carrelée : longue traîne dans les graves et médiums, aigus plus courts,
    # premières réflexions sur le quai d'en face et sur la voûte.
    ri = reponse_impulsionnelle(rng, 3.2, 2.6, 2.1, 1.1,
                                [(0.0, 1.0), (0.013, 0.45), (0.029, 0.35), (0.041, 0.3),
                                 (0.058, 0.22), (0.083, 0.15)])
    mouille = convoluer_circulaire(sec, ri)
    return 0.35 * norm_rms(sec) + norm_rms(mouille), {"boucle": True, "gain_db": -10.0}


SONS = {"ambiance_quai": ambiance_quai}
