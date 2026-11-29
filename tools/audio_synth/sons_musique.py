"""Compositions originales : sonnerie de fermeture, carillon d'annonce, test du son.

Ces motifs ont été composés pour le jeu ; ils n'imitent aucun indicatif officiel.
- sonnerie_fermeture : arpège rapide ré6 - fa#6 - la6, répété cinq fois (2 s),
  timbre de clochette claire (synthèse FM).
- carillon_annonce : mi bémol5 - si bémol5 - sol5 (monte d'une quinte puis
  redescend d'une tierce), timbre de vibraphone, dernière note tenue, entendu à travers
  les haut-parleurs du quai (bande 350-6 000 Hz, petite résonance de pavillon, voûte).
- test_son : do5 - mi5 - sol5 - do6 au marimba, accord final.
"""
import numpy as np

from commun import (DEUX_PI, convoluer, filtrer, nb, passe_bande, produit,
                    reponse_impulsionnelle, resonance, rng_pour, somme, temps)


def _note(n: int, debut: float, f: float, partiels, tremolo: float = 0.0) -> np.ndarray:
    """Note percussive : partiels [(rapport, constante de temps, amplitude)]."""
    t = temps(n) - debut
    actif = t >= 0
    tt = np.where(actif, t, 0.0)
    x = np.zeros(n)
    for r, tau, a in partiels:
        if f * r < 10000:
            x += a * np.exp(-tt / tau) * np.sin(DEUX_PI * f * r * tt)
    x *= 1 - np.exp(-tt / 0.0015)                      # attaque sans clic
    if tremolo:
        x *= 1 + tremolo * np.sin(DEUX_PI * 5.5 * tt)
    return x * actif


def _clochette(n, debut, f):
    """Clochette FM : porteuse f, modulante 3,5 f dont l'indice décroît vite."""
    t = temps(n) - debut
    actif = t >= 0
    tt = np.where(actif, t, 0.0)
    indice = 2.2 * np.exp(-tt / 0.03)
    x = np.sin(DEUX_PI * f * tt + indice * np.sin(DEUX_PI * 3.5 * f * tt))
    return x * np.exp(-tt / 0.11) * (1 - np.exp(-tt / 0.001)) * actif


VIBRAPHONE = [(1.0, 1.1, 1.0), (4.0, 0.25, 0.25), (10.0, 0.06, 0.06)]
MARIMBA = [(1.0, 0.35, 1.0), (3.93, 0.06, 0.35), (9.2, 0.02, 0.1)]


def _salle(nom: str, x: np.ndarray, part: float) -> np.ndarray:
    """Petite réverbération pré-calculée (adoucit les notes sans les noyer)."""
    ri = reponse_impulsionnelle(rng_pour(nom), 0.8, 0.7, 0.55, 0.3)
    mouille = convoluer(x, ri, len(x))
    mouille *= np.sqrt(np.mean(x * x)) / (np.sqrt(np.mean(mouille * mouille)) + 1e-12)
    return x + part * mouille


def haut_parleur(x: np.ndarray) -> np.ndarray:
    """Couleur d'un haut-parleur de quai : bande 350-6 000 Hz, pavillon vers 2,4 kHz.

    Filtre linéaire seulement (aucune saturation : pas de grésillement).
    """
    return filtrer(x, produit(passe_bande(350, 6000, 2),
                              somme(lambda f: 0.8 + 0 * f, resonance(2400, 1.5, 0.35))))


def sonnerie_fermeture():
    n = nb(2.15)
    x = np.zeros(n)
    for repetition in range(5):
        for i, f in enumerate((1174.66, 1479.98, 1760.0)):
            x += _clochette(n, repetition * 0.4 + i * 0.1, f)
    x = filtrer(x, passe_bande(None, 7000, 4))          # partiels FM aigus (et repliés) coupés
    return _salle("sonnerie_fermeture", x, 0.25), {"boucle": False, "gain_db": -3.0}


def carillon_annonce():
    n = nb(2.8)
    x = np.zeros(n)
    for debut, f in ((0.0, 622.25), (0.42, 932.33), (0.84, 783.99)):
        x += _note(n, debut, f, VIBRAPHONE, tremolo=0.12)
    return _salle("carillon_annonce", haut_parleur(x), 0.45), {"boucle": False, "gain_db": -4.0}


def test_son():
    n = nb(1.8)
    x = np.zeros(n)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        x += _note(n, i * 0.14, f, MARIMBA)
    for f in (523.25, 659.25, 783.99):
        x += 0.5 * _note(n, 0.7, f, VIBRAPHONE)
    x *= np.clip((1.8 - temps(n)) / 0.4, 0, 1)         # extinction avant la fin
    return _salle("test_son", x, 0.3), {"boucle": False, "gain_db": -3.0}


SONS = {
    "sonnerie_fermeture": sonnerie_fermeture,
    "carillon_annonce": carillon_annonce,
    "test_son": test_son,
}
