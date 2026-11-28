"""Textures des parois : maçonnerie de tunnel et carrelage blanc biseauté de station.

Chaque fonction renvoie (couleur RGBA uint8, normales RGB uint8). Images répétables.
Échelles (doivent correspondre à monde.gdshader) :
  maçonnerie 1024 px = 1,8 m (≈ 1,8 mm / pixel) ; carrelage 1024 px = 1,2 m
  (8 × 16 carreaux de 15 × 7,5 cm).
"""
import numpy as np

import tex_commun as tc


def _rangs(rng: np.random.Generator, n: int, h_min: int, h_max: int, l_min: int, l_max: int):
    """Appareil irrégulier de moellons : renvoie (distance au bord, identifiant de pierre).

    Rangs de hauteur variable (somme = n), pierres de largeur variable dans chaque
    rang, décalage aléatoire par rang ; tout est calculé modulo n (raccord parfait).
    """
    dist = np.zeros((n, n))
    ident = np.zeros((n, n), dtype=np.int64)
    xs = np.arange(n)
    y0 = 0
    rayon = 18.0  # arrondi des coins (pixels)
    for r, haut in enumerate(tc.partition(rng, n, h_min, h_max)):
        largeurs = np.array(tc.partition(rng, n, l_min, l_max))
        bornes = np.concatenate([[0], np.cumsum(largeurs)])
        decal = int(rng.integers(0, n))
        x = (xs + decal) % n
        k = np.searchsorted(bornes, x, side="right") - 1
        ex = np.minimum(x - bornes[k], bornes[k + 1] - 1 - x) + 0.5
        ys = np.arange(haut)
        ey = np.minimum(ys, haut - 1 - ys) + 0.5
        exx = ex[None, :]
        eyy = ey[:, None]
        coin = np.sqrt(np.maximum(rayon - exx, 0) ** 2 + np.maximum(rayon - eyy, 0) ** 2)
        dans_coin = (exx < rayon) & (eyy < rayon)
        dist[y0:y0 + haut] = np.where(dans_coin, rayon - coin, np.minimum(exx, eyy))
        ident[y0:y0 + haut] = (r * 1000 + k)[None, :]
        y0 += haut
    return dist, ident


def _par_pierre(rng: np.random.Generator, ident: np.ndarray) -> np.ndarray:
    """Valeur aléatoire uniforme [0, 1) par pierre (même valeur sur toute la pierre)."""
    uniques, inverse = np.unique(ident, return_inverse=True)
    return rng.random(uniques.size)[inverse].reshape(ident.shape)


def maconnerie(n: int = 1024, graine: int = 1900):
    """Voûte maçonnée ancienne : moellons gris-brun, joints creux, suie, coulures humides."""
    rng = np.random.default_rng(graine)
    dist, ident = _rangs(rng, n, 100, 150, 150, 300)
    # Bords des pierres irréguliers (taille à la main, épaufrures).
    d = dist + 5.0 * tc.bruit(n, graine + 1, 22) + 2.0 * tc.bruit(n, graine + 2, 7)
    joint = 7.0
    pierre = tc.lisse(joint - 2.0, joint + 5.0, d)
    bombe = tc.lisse(joint, joint + 38.0, d)
    # Relief (pixels) : pierres bombées et bosselées, mortier en creux et granuleux.
    v1 = _par_pierre(rng, ident)
    v2 = _par_pierre(rng, ident)
    bosses = tc.fbm(n, graine + 3, 90, 3)
    grain = tc.bruit(n, graine + 4, 4, 0.8)
    h_pierre = 5.0 + 4.0 * bombe + 1.8 * bosses + 0.2 * grain + 1.5 * (v1 - 0.5)
    h_mortier = 0.6 * tc.bruit(n, graine + 5, 10) + 0.4 * grain
    hauteur = tc.flou(pierre * h_pierre + (1.0 - pierre) * h_mortier, 1.2)

    # Couleur linéaire : pierre grise à brune selon la pierre, mortier gris.
    teinte_chaude = np.array([1.06, 1.0, 0.90])
    teinte_froide = np.array([0.97, 1.0, 1.04])
    t = v2[..., None]
    teinte = teinte_chaude[None, None, :] * t + teinte_froide[None, None, :] * (1.0 - t)
    clair = 0.17 + 0.07 * v1 + 0.025 * bosses + 0.012 * grain
    c_pierre = clair[..., None] * teinte
    c_mortier = tc.gris(0.15 + 0.02 * tc.bruit(n, graine + 6, 12), (1.0, 0.99, 0.96))
    p = pierre[..., None]
    rgb = c_pierre * p + c_mortier * (1.0 - p)
    # Crasse au fond des joints et au bord des pierres (occlusion).
    rgb *= (0.62 + 0.38 * tc.lisse(joint - 3.0, joint + 22.0, d))[..., None]
    # Suie : grandes plaques noires irrégulières.
    suie = tc.lisse(-0.8, 1.6, tc.fbm(n, graine + 7, 300, 3))
    rgb *= (1.0 - 0.5 * suie)[..., None]
    # Coulures d'humidité verticales (le long de v) : sombres et brillantes.
    coul = tc.bruit(n, graine + 8, 30, 0.5, aniso=(1.0, 0.08))
    mod = tc.lisse(-0.5, 1.0, tc.bruit(n, graine + 9, 200, 0.6))
    humide = tc.lisse(0.7, 1.8, coul) * mod
    rgb *= (1.0 - 0.5 * humide)[..., None]
    # Efflorescences blanchâtres (calcite) en bordure de certaines coulures.
    calcite = tc.lisse(0.6, 1.2, coul) * (1.0 - tc.lisse(1.2, 1.8, coul))
    calcite *= tc.lisse(1.2, 2.2, tc.bruit(n, graine + 10, 90))
    rgb = rgb * (1.0 - 0.5 * calcite[..., None]) + 0.36 * 0.5 * calcite[..., None]
    brillance = 0.10 * pierre + 0.04 * (1.0 - pierre) + 0.65 * humide
    hauteur = hauteur - 0.6 * humide  # surface lissée par l'eau
    return tc.couleur(rgb, brillance), tc.normales(hauteur, 1.0)


def carrelage(n: int = 1024, graine: int = 1900 + 2):
    """Carreaux blancs biseautés 15 × 7,5 cm posés à joints alignés, légère salissure."""
    lx, ly = n // 8, n // 16  # 128 × 64 px par carreau
    rng = np.random.default_rng(graine)
    x = np.arange(n)
    xs = x % lx
    ys = x % ly
    ex = np.minimum(xs, lx - 1 - xs)[None, :] + 0.5
    ey = np.minimum(ys, ly - 1 - ys)[:, None] + 0.5
    e = np.minimum(ex, ey)
    ident = (x // ly)[:, None] * 100 + (x // lx)[None, :]
    v = _par_pierre(rng, ident)
    carreau = tc.lisse(1.0, 2.2, e)
    biseau = tc.lisse(1.6, 12.0, e)
    # Profil du biseau légèrement arrondi, émail ondulé (reflets vivants).
    profil = np.sin(biseau * np.pi * 0.5)
    ondule = 0.35 * tc.bruit(n, graine + 1, 160) + 0.08 * tc.bruit(n, graine + 2, 12)
    hauteur = carreau * (5.5 * profil + ondule) - (1.0 - carreau) * 1.2
    hauteur = tc.flou(hauteur, 0.6)
    # Émail blanc légèrement crème, variations d'un carreau à l'autre.
    blanc = 0.80 + 0.03 * (v - 0.5) + 0.006 * tc.bruit(n, graine + 3, 30)
    c_carreau = tc.gris(blanc, (1.0, 0.985, 0.95))
    c_carreau *= (0.965 + 0.035 * biseau)[..., None]  # émail plus épais au pied du biseau
    salete_joint = 0.75 + 0.25 * tc.lisse(-1.0, 1.0, tc.bruit(n, graine + 4, 40))
    c_joint = tc.gris(0.30 * salete_joint, (1.0, 0.97, 0.9))
    c = carreau[..., None]
    rgb = c_carreau * c + c_joint * (1.0 - c)
    # Salissure légère : voile gris par plaques, plus marqué près des joints.
    voile = tc.lisse(0.0, 2.0, tc.fbm(n, graine + 5, 260, 3))
    pres_joint = 1.0 - tc.lisse(2.0, 9.0, e)
    rgb *= (1.0 - 0.07 * voile - 0.08 * pres_joint * carreau)[..., None]
    brillance = carreau * (0.85 - 0.25 * voile) + (1.0 - carreau) * 0.05
    return tc.couleur(rgb, brillance), tc.normales(hauteur, 1.0)
