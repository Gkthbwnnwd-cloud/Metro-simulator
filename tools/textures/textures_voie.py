"""Textures de la voie et des sols (512 × 512, répétables, sans carte de normales).

Chaque fonction renvoie une image RGBA uint8 (A = brillance). Échelles (monde.gdshader) :
  béton 2 m, acier 1 m, bois 1 m, dalles 1,2 m (4 × 4 dalles de 30 cm), piste 1 m.
x (colonnes) = u, le long de la voie ; y (lignes) = v, en travers / autour du profil.
"""
import numpy as np

import tex_commun as tc


def beton(n: int = 512, graine: int = 3100):
    """Béton de radier : gris, granulats, taches d'huile et de suie, usure."""
    base = 0.20 + 0.025 * tc.fbm(n, graine, 120, 4) + 0.012 * tc.bruit(n, graine + 1, 3, 0.9)
    # Granulats : petits points clairs ou sombres.
    g = tc.bruit(n, graine + 2, 5, 0.5)
    base += 0.035 * tc.lisse(1.6, 2.4, g) - 0.03 * tc.lisse(1.8, 2.6, -g)
    rgb = tc.gris(base, (1.0, 0.99, 0.96))
    huile = tc.lisse(1.3, 2.6, tc.fbm(n, graine + 3, 180, 2))
    suie = tc.lisse(-0.4, 1.8, tc.bruit(n, graine + 4, 220))
    rgb *= (1.0 - 0.4 * huile - 0.3 * suie)[..., None]
    # Traînées brun-rouille (poussière de freinage) le long de la voie.
    rouille = tc.lisse(0.8, 2.0, tc.bruit(n, graine + 5, 30, 0.5, aniso=(0.12, 1.0)))
    rgb = rgb * (1.0 - 0.3 * rouille[..., None]) + 0.3 * rouille[..., None] * np.array([0.12, 0.06, 0.03])
    brillance = 0.06 + 0.35 * huile
    return tc.couleur(rgb, brillance)


def acier(n: int = 512, graine: int = 3200):
    """Acier de rail ou de barre de guidage : brossé le long de la voie, rouille légère."""
    brosse = tc.bruit(n, graine, 6, 0.6, aniso=(0.04, 1.0))
    base = 0.30 + 0.03 * brosse + 0.03 * tc.fbm(n, graine + 1, 90, 3)
    rgb = tc.gris(base, (0.97, 0.99, 1.02))
    rouille = tc.lisse(1.4, 2.4, tc.fbm(n, graine + 2, 140, 3))
    piqure = tc.lisse(1.8, 2.6, tc.bruit(n, graine + 3, 4, 0.8))
    r = np.clip(0.7 * rouille + 0.4 * piqure, 0.0, 1.0)[..., None]
    c_rouille = tc.gris(0.10 + 0.04 * tc.bruit(n, graine + 4, 8), (1.0, 0.55, 0.28))
    rgb = rgb * (1.0 - 0.8 * r) + c_rouille * 0.8 * r
    brillance = 0.75 * (1.0 - r[..., 0]) + 0.08 * r[..., 0]
    return tc.couleur(rgb, brillance)


def bois(n: int = 512, graine: int = 3300):
    """Bois de traverse créosoté : brun très sombre, fil le long de x, fentes."""
    y = np.arange(n)[:, None] / n
    deformation = 0.03 * tc.bruit(n, graine, 160, 0.6, aniso=(0.3, 1.0))
    # Cernes : sinusoïde en y déformée (nombre entier de cernes → raccord parfait).
    cernes = 0.5 + 0.5 * np.sin(2.0 * np.pi * (11.0 * y + deformation * 11.0))
    fil = tc.bruit(n, graine + 1, 3, 0.7, aniso=(0.06, 1.0))
    base = 0.055 + 0.03 * cernes ** 3 + 0.012 * fil + 0.01 * tc.fbm(n, graine + 2, 120, 3)
    rgb = tc.gris(base, (1.0, 0.72, 0.48))
    fentes = tc.lisse(2.2, 2.9, tc.bruit(n, graine + 3, 9, 0.4, aniso=(0.05, 1.0)))
    rgb *= (1.0 - 0.7 * fentes)[..., None]
    gris_use = tc.lisse(0.5, 2.0, tc.fbm(n, graine + 4, 150, 3))
    rgb = rgb * (1.0 - 0.3 * gris_use[..., None]) + 0.3 * gris_use[..., None] * 0.09
    brillance = 0.12 + 0.18 * (1.0 - gris_use)
    return tc.couleur(rgb, brillance)


def dalles(n: int = 512, graine: int = 3400):
    """Dalles de quai 30 × 30 cm (4 × 4), pierre grise polie par les pas, joints fins."""
    pas = n // 4
    rng = np.random.default_rng(graine)
    x = np.arange(n)
    xs = x % pas
    ex = np.minimum(xs, pas - 1 - xs) + 0.5
    e = np.minimum(ex[None, :], ex[:, None])
    ident = (x // pas)[:, None] * 10 + (x // pas)[None, :]
    v = rng.random(16)[ident // 10 * 4 + ident % 10]
    dalle = tc.lisse(1.0, 2.5, e)
    base = 0.13 + 0.04 * v + 0.015 * tc.fbm(n, graine + 1, 60, 4)
    mouche = tc.bruit(n, graine + 2, 3, 0.8)  # grain de granit
    base += 0.03 * tc.lisse(1.5, 2.5, mouche) - 0.02 * tc.lisse(1.5, 2.5, -mouche)
    rgb = tc.gris(base, (1.0, 1.0, 1.01))
    usure = tc.lisse(-0.5, 1.5, tc.fbm(n, graine + 3, 200, 3))
    rgb *= (0.92 + 0.08 * usure)[..., None]
    c_joint = tc.gris(np.full((n, n), 0.05), (1.0, 0.98, 0.95))
    d = dalle[..., None]
    rgb = rgb * d + c_joint * (1.0 - d)
    taches = tc.lisse(1.4, 2.4, tc.bruit(n, graine + 4, 25))
    rgb *= (1.0 - 0.25 * taches)[..., None]
    brillance = dalle * (0.25 + 0.35 * usure) + (1.0 - dalle) * 0.02
    return tc.couleur(rgb, brillance)


def piste(n: int = 512, graine: int = 3500):
    """Piste de roulement en acier : bande polie et noircie par les pneus au centre."""
    y = np.arange(n)[:, None] / n
    # Bande de roulement centrée en travers (v), répétée une fois par texture.
    bande = 0.5 + 0.5 * np.cos(2.0 * np.pi * (y - 0.5))
    bande = tc.lisse(0.35, 0.85, bande) * np.ones((1, n))
    stries = tc.bruit(n, graine, 5, 0.6, aniso=(0.03, 1.0))
    base = 0.26 + 0.03 * stries + 0.03 * tc.fbm(n, graine + 1, 80, 3)
    rgb = tc.gris(base, (0.98, 0.99, 1.0))
    gomme = tc.lisse(-1.0, 1.0, tc.bruit(n, graine + 2, 20, 0.6, aniso=(0.1, 1.0)))
    noir = bande * (0.55 + 0.35 * gomme)
    rgb *= (1.0 - 0.6 * noir)[..., None]
    rouille = tc.lisse(1.0, 2.2, tc.fbm(n, graine + 3, 100, 3)) * (1.0 - bande)
    r = rouille[..., None]
    rgb = rgb * (1.0 - 0.7 * r) + 0.7 * r * np.array([0.11, 0.06, 0.03])
    brillance = 0.25 + 0.4 * bande - 0.2 * rouille
    return tc.couleur(rgb, brillance)
