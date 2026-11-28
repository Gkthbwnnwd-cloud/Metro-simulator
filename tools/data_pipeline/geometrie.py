"""Géométrie : projection Lambert-93, axe lissé rééchantillonné, courbes."""
from __future__ import annotations

import numpy as np
from pyproj import Transformer

_VERS_L93 = Transformer.from_crs("EPSG:4326", "EPSG:2154", always_xy=True)


def projeter(points_lonlat) -> np.ndarray:
    """(lon, lat) WGS84 → (x, y) Lambert-93 en mètres."""
    tableau = np.asarray(points_lonlat, dtype=float)
    x, y = _VERS_L93.transform(tableau[:, 0], tableau[:, 1])
    return np.column_stack([x, y])


def abscisses(points: np.ndarray) -> np.ndarray:
    pas = np.linalg.norm(np.diff(points, axis=0), axis=1)
    return np.concatenate([[0.0], np.cumsum(pas)])


def nettoyer(points: np.ndarray) -> np.ndarray:
    """Retire les points dupliqués consécutifs."""
    garder = np.concatenate([[True], np.linalg.norm(np.diff(points, axis=0), axis=1) > 1e-3])
    return points[garder]


def reechantillonner(points: np.ndarray, pas: float) -> np.ndarray:
    """Rééchantillonne une polyligne à pas constant (dernier point inclus)."""
    points = nettoyer(points)
    s = abscisses(points)
    n = max(2, int(np.floor(s[-1] / pas)) + 1)
    cibles = np.arange(n) * pas
    return np.column_stack([np.interp(cibles, s, points[:, 0]),
                            np.interp(cibles, s, points[:, 1])])


def lisser(points: np.ndarray, sigma_m: float, pas: float) -> np.ndarray:
    """Lissage gaussien d'une polyligne à pas constant (extrémités conservées)."""
    sigma = sigma_m / pas
    rayon = int(np.ceil(3 * sigma))
    noyau = np.exp(-0.5 * (np.arange(-rayon, rayon + 1) / sigma) ** 2)
    noyau /= noyau.sum()
    # Prolongement linéaire aux bouts pour éviter de raccourcir la ligne.
    debut = points[0] + (points[0] - points[1:rayon + 1])[::-1]
    fin = points[-1] + (points[-1] - points[-rayon - 1:-1])[::-1]
    etendu = np.vstack([debut, points, fin])
    x = np.convolve(etendu[:, 0], noyau, mode="valid")
    y = np.convolve(etendu[:, 1], noyau, mode="valid")
    return np.column_stack([x, y])


def normales_gauche(points: np.ndarray) -> np.ndarray:
    """Vecteurs unitaires perpendiculaires, à gauche du sens de parcours."""
    tangentes = np.gradient(points, axis=0)
    tangentes /= np.linalg.norm(tangentes, axis=1)[:, None]
    return np.column_stack([-tangentes[:, 1], tangentes[:, 0]])


def decaler(points: np.ndarray, distance_gauche: float) -> np.ndarray:
    return points + normales_gauche(points) * distance_gauche


def projeter_sur_axe(axe: np.ndarray, point: np.ndarray) -> tuple[float, float]:
    """(abscisse curviligne, décalage signé positif à gauche) du point sur l'axe."""
    a, b = axe[:-1], axe[1:]
    ab = b - a
    t = np.clip(np.einsum("ij,ij->i", point - a, ab) / np.einsum("ij,ij->i", ab, ab), 0, 1)
    proches = a + ab * t[:, None]
    d = np.linalg.norm(proches - point, axis=1)
    i = int(np.argmin(d))
    s = abscisses(axe)
    croix = ab[i, 0] * (point[1] - a[i, 1]) - ab[i, 1] * (point[0] - a[i, 0])
    return float(s[i] + t[i] * np.linalg.norm(ab[i])), float(np.sign(croix) * d[i])


def courbure_signee(points: np.ndarray, demi_fenetre: int) -> np.ndarray:
    """Courbure (1/R, positive = virage à gauche) par ajustement de cercle
    (moindres carrés de Kåsa) sur une fenêtre glissante de 2*demi_fenetre+1 points."""
    n = len(points)
    k = np.zeros(n)
    for i in range(n):
        lo, hi = max(0, i - demi_fenetre), min(n, i + demi_fenetre + 1)
        p = points[lo:hi]
        if len(p) < 5:
            continue
        c = p.mean(axis=0)
        q = p - c
        A = np.column_stack([2 * q[:, 0], 2 * q[:, 1], np.ones(len(q))])
        rhs = (q ** 2).sum(axis=1)
        sol, *_ = np.linalg.lstsq(A, rhs, rcond=None)
        r2 = sol[2] + sol[0] ** 2 + sol[1] ** 2
        if r2 <= 0:
            continue
        rayon = np.sqrt(r2)
        if rayon > 1e5:
            continue
        # Signe : produit vectoriel corde début→milieu, milieu→fin.
        m = len(p) // 2
        v1, v2 = p[m] - p[0], p[-1] - p[m]
        signe = np.sign(v1[0] * v2[1] - v1[1] * v2[0])
        k[i] = signe / rayon
    return k


def segments_de_courbe(s: np.ndarray, k: np.ndarray, rayon_max: float,
                       longueur_min: float) -> list[dict]:
    """Regroupe les points de même signe et |R| ≤ rayon_max en courbes."""
    courbes: list[dict] = []
    dans = np.abs(k) >= 1.0 / rayon_max
    i, n = 0, len(k)
    while i < n:
        if not dans[i]:
            i += 1
            continue
        j = i
        while j + 1 < n and dans[j + 1] and np.sign(k[j + 1]) == np.sign(k[i]):
            j += 1
        if s[j] - s[i] >= longueur_min:
            # Rayon représentatif : médiane du tiers central le plus serré.
            valeurs = np.sort(1.0 / np.abs(k[i:j + 1]))
            rayon = float(np.median(valeurs[: max(1, len(valeurs) // 2)]))
            courbes.append({"pk_debut": round(float(s[i]), 1),
                            "pk_fin": round(float(s[j]), 1),
                            "rayon_m": round(rayon, 0),
                            "sens": "gauche" if k[i] > 0 else "droite"})
        i = j + 1
    return courbes
