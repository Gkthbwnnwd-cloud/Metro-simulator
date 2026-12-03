"""Retire de l'environnement les bâtiments qui empiètent sur le couloir de la voie à ciel
ouvert (viaduc, pont, tranchée, rampe) : OSM y dessine parfois le viaduc lui-même ou des
constructions au-dessus des voies, qui se retrouveraient plantées au milieu de la voie."""
from __future__ import annotations

import numpy as np

DEMI_LARGEUR_M = 7.0  # deux voies + garde-corps


def _dans(px: np.ndarray, py: np.ndarray, poly: np.ndarray) -> np.ndarray:
    """Test point dans polygone (lancer de rayon), vectorisé sur les points."""
    dedans = np.zeros(px.shape, dtype=bool)
    x, y = poly[:, 0], poly[:, 1]
    j = len(poly) - 1
    for i in range(len(poly)):
        coupe = ((y[i] > py) != (y[j] > py)) & (px < (x[j] - x[i]) * (py - y[i]) / (y[j] - y[i] + 1e-12) + x[i])
        dedans ^= coupe
        j = i
    return dedans


def _distance_bords(px: np.ndarray, py: np.ndarray, poly: np.ndarray) -> np.ndarray:
    d = np.full(px.shape, np.inf)
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        ab = b - a
        t = np.clip(((px - a[0]) * ab[0] + (py - a[1]) * ab[1]) / (ab @ ab + 1e-12), 0.0, 1.0)
        d = np.minimum(d, np.hypot(px - (a[0] + t * ab[0]), py - (a[1] + t * ab[1])))
    return d


def filtrer(env: dict, ligne: dict) -> int:
    """Retire les bâtiments du couloir ; renvoie le nombre retiré."""
    pts = np.array([[p[0], p[1]] for p in ligne["axe"]["points"]], dtype=float)
    pas = float(ligne["axe"].get("pas_m", 5.0))
    pk = np.arange(len(pts)) * pas
    ouvert = np.zeros(len(pts), dtype=bool)
    for s in ligne.get("sections", []):
        if s.get("type") != "tunnel":
            ouvert |= (pk >= float(s["pk_debut"])) & (pk <= float(s["pk_fin"]))
    px, py = pts[ouvert, 0], pts[ouvert, 1]
    gardes, retires = [], 0
    for b in env.get("batiments", []):
        poly = np.array(b["p"], dtype=float).reshape(-1, 2)
        if len(poly) < 3 or len(px) == 0:
            gardes.append(b)
            continue
        boite = (px > poly[:, 0].min() - 10) & (px < poly[:, 0].max() + 10) & (py > poly[:, 1].min() - 10) & (py < poly[:, 1].max() + 10)
        if boite.any() and (_dans(px[boite], py[boite], poly).any() or (_distance_bords(px[boite], py[boite], poly) < DEMI_LARGEUR_M).any()):
            retires += 1
            continue
        gardes.append(b)
    env["batiments"] = gardes
    return retires
