"""Outils géométriques complémentaires (ligne 6, environnement) : anneaux de
multipolygones OSM, point dans polygone, découpage par un rectangle,
intersections polyligne / axe. Sans dépendance autre que numpy / matplotlib.
"""
from __future__ import annotations

import numpy as np
from matplotlib.path import Path as _Chemin


def assembler_anneaux(listes: list[list[int]]) -> list[list[int]]:
    """Assemble des ways (listes de nœuds) en chaînes par leurs extrémités ;
    renvoie les chaînes (fermées si premier == dernier nœud)."""
    restes = [list(l) for l in listes if len(l) >= 2]
    chaines: list[list[int]] = []
    while restes:
        chaine = restes.pop(0)
        progres = True
        while progres and chaine[0] != chaine[-1]:
            progres = False
            for i, l in enumerate(restes):
                if l[0] == chaine[-1]:
                    chaine += l[1:]
                elif l[-1] == chaine[-1]:
                    chaine += l[::-1][1:]
                elif l[-1] == chaine[0]:
                    chaine = l[:-1] + chaine
                elif l[0] == chaine[0]:
                    chaine = l[::-1][:-1] + chaine
                else:
                    continue
                restes.pop(i)
                progres = True
                break
        chaines.append(chaine)
    return chaines


def dans_polygone(points: np.ndarray, polygone: np.ndarray) -> np.ndarray:
    """Booléens : chaque point (N×2) est-il dans le polygone (M×2) ?"""
    return _Chemin(polygone).contains_points(points)


def decouper_rectangle(polygone: np.ndarray, xmin: float, ymin: float,
                       xmax: float, ymax: float) -> np.ndarray:
    """Sutherland–Hodgman : polygone (fermé ou non) découpé par un rectangle."""
    pts = [tuple(p) for p in polygone]
    if len(pts) > 1 and pts[0] == pts[-1]:
        pts = pts[:-1]

    def couper(pts, dedans, intersection):
        sortie = []
        for i, p in enumerate(pts):
            q = pts[i - 1]
            if dedans(p):
                if not dedans(q):
                    sortie.append(intersection(q, p))
                sortie.append(p)
            elif dedans(q):
                sortie.append(intersection(q, p))
        return sortie

    def inter_x(x0):
        return lambda a, b: (x0, a[1] + (b[1] - a[1]) * (x0 - a[0]) / (b[0] - a[0]))

    def inter_y(y0):
        return lambda a, b: (a[0] + (b[0] - a[0]) * (y0 - a[1]) / (b[1] - a[1]), y0)

    for dedans, inter in ((lambda p: p[0] >= xmin, inter_x(xmin)),
                          (lambda p: p[0] <= xmax, inter_x(xmax)),
                          (lambda p: p[1] >= ymin, inter_y(ymin)),
                          (lambda p: p[1] <= ymax, inter_y(ymax))):
        if not pts:
            break
        pts = couper(pts, dedans, inter)
    return np.array(pts) if pts else np.zeros((0, 2))


def intersections_axe(axe: np.ndarray, s_axe: np.ndarray, ligne: np.ndarray) -> list[float]:
    """PK des points où la polyligne `ligne` coupe l'axe."""
    a, b = axe[:-1], axe[1:]
    d = b - a
    resultat = []
    for p, q in zip(ligne[:-1], ligne[1:]):
        e = q - p
        den = d[:, 0] * e[1] - d[:, 1] * e[0]
        ok = np.abs(den) > 1e-12
        with np.errstate(divide="ignore", invalid="ignore"):
            t = ((p[0] - a[:, 0]) * e[1] - (p[1] - a[:, 1]) * e[0]) / den
            u = ((p[0] - a[:, 0]) * d[:, 1] - (p[1] - a[:, 1]) * d[:, 0]) / den
        for i in np.flatnonzero(ok & (t >= 0) & (t <= 1) & (u >= 0) & (u <= 1)):
            resultat.append(float(s_axe[i] + t[i] * np.linalg.norm(d[i])))
    return sorted(resultat)


def rayon_min(points: np.ndarray, pas: float = 2.0, demi_fenetre: int = 6) -> float | None:
    """Plus petit rayon de courbure (m) d'une polyligne (ajustement de cercle)."""
    import geometrie
    if len(points) < 2:
        return None
    fin = geometrie.reechantillonner(points, pas)
    if len(fin) < 2 * demi_fenetre + 1:
        return None
    k = np.abs(geometrie.courbure_signee(fin, demi_fenetre))[demi_fenetre:-demi_fenetre]
    return round(float(1.0 / k.max()), 0) if k.size and k.max() > 0 else None


def cap_deg(vecteur: np.ndarray) -> float:
    """Cap (degrés depuis le nord, sens horaire) d'un vecteur (est, nord)."""
    return round(float(np.degrees(np.arctan2(vecteur[0], vecteur[1])) % 360.0), 1)
