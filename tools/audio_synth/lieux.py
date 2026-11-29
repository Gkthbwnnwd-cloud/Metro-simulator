"""Variantes de lieu PRÉ-CALCULÉES (aucun effet en temps réel : Safari ne le permet pas).

L'enregistrement de base est fait en tunnel. Trois versions bien distinctes :
- tunnel : parois proches (premières réflexions à 4-20 ms, effet « tuyau »), traîne sombre
  de 1 s, médium-grave renforcé (+5 dB vers 220 Hz), aigus au-dessus de 2,5 kHz atténués
  (-7 dB) : son enveloppant et sourd ;
- station : grande voûte carrelée, traîne de 1,8 s, résonances 320 / 1 100 Hz, plus clair ;
- air_libre (viaduc) : aucun écho, grave de caisse allégé (-9 dB sous 200 Hz : plus de
  paroi pour le renvoyer), contact pneu / piste plus présent (+5 dB vers 2 kHz), rien d'ajouté
  au-dessus de 5 kHz (pas de souffle).
Le niveau aussi change : tunnel +3 dB, station 0, air libre -4 dB (voir NIVEAU_DB).
"""
import numpy as np

from commun import (convoluer_circulaire, filtrer, norm_rms, passe_bande, produit,
                    reponse_impulsionnelle, resonance, rng_pour, somme)

VARIANTES = ("tunnel", "station", "air_libre")
NIVEAU_DB = {"tunnel": 3.0, "station": 0.0, "air_libre": -4.0}


def par_canal(fonction, x: np.ndarray, *args, **kw) -> np.ndarray:
    """Applique une fonction mono à chaque canal d'un signal stéréo (n, 2)."""
    if x.ndim == 1:
        return fonction(x, *args, **kw)
    return np.stack([fonction(x[:, c], *args, **kw) for c in range(x.shape[1])], axis=1)


def _constante(v):
    return lambda f: v + 0 * f


def ri_tunnel(rng):
    return reponse_impulsionnelle(rng, 1.0, 1.1, 0.7, 0.25,
                                  [(0.0, 1.0), (0.004, 0.6), (0.009, 0.45), (0.014, 0.35),
                                   (0.020, 0.25), (0.031, 0.15)])


def ri_station(rng):
    return reponse_impulsionnelle(rng, 2.4, 2.0, 1.7, 0.9,
                                  [(0.0, 1.0), (0.019, 0.5), (0.034, 0.35), (0.052, 0.25),
                                   (0.081, 0.15), (0.12, 0.1)])


def _mono_lieu(sec: np.ndarray, nom: str, variante: str) -> np.ndarray:
    rng = rng_pour(nom + "_" + variante)
    sec = norm_rms(sec)
    if variante == "tunnel":
        mouille = convoluer_circulaire(sec, ri_tunnel(rng))
        mouille = filtrer(mouille, produit(passe_bande(40, 3500, 2),
                                           somme(_constante(0.7), resonance(180, 1.2, 0.5))), True)
        sombre = somme(_constante(0.45), lambda f: 0.55 * passe_bande(None, 2500, 2)(f))
        corps = filtrer(sec, produit(somme(_constante(1.0), resonance(220, 0.9, 0.7)), sombre), True)
        y = corps + 0.8 * norm_rms(mouille)
    elif variante == "station":
        mouille = convoluer_circulaire(sec, ri_station(rng))
        voute = produit(passe_bande(60, 7000, 1),
                        somme(_constante(0.6), resonance(320, 2.0, 0.6), resonance(1100, 2.5, 0.5)))
        y = 0.75 * sec + 0.9 * norm_rms(filtrer(mouille, voute, True))
    elif variante == "air_libre":
        ouvert = produit(
            lambda f: 0.35 + 0.65 / np.sqrt(1.0 + (220.0 / np.maximum(f, 1.0)) ** 4),
            somme(_constante(1.0), resonance(2000, 0.9, 0.8)),
            passe_bande(None, 6000, 1))
        y = filtrer(sec, ouvert, True)
    else:
        raise ValueError(variante)
    return norm_rms(y - np.mean(y))


def lieu(x: np.ndarray, nom: str, variante: str) -> np.ndarray:
    """Version d'une boucle (mono ou stéréo) pour un lieu."""
    return par_canal(_mono_lieu, x, nom, variante)
