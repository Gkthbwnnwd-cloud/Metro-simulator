"""Outils communs aux textures générées (bruits répétables, normales, enregistrement).

Toutes les fonctions sont déterministes (graine explicite) et produisent des images
PÉRIODIQUES : le bord droit se raccorde au bord gauche, le bas au haut.
Les bruits sont fabriqués dans le domaine fréquentiel (FFT), donc naturellement
périodiques sur la taille de l'image.

Convention des cartes de normales (lue par world/environment/monde.gdshader) :
  R = -dh/dx (x = colonnes = u, le long de la voie)
  G = -dh/dy (y = lignes  = v, autour du profil ; v croît vers le BAS de l'image)
  B = composante normale. Codage (n * 0,5 + 0,5) * 255.
"""
from pathlib import Path

import numpy as np


def bruit(taille: int, graine: int, periode: float, largeur: float = 0.7,
          aniso: tuple = (1.0, 1.0)) -> np.ndarray:
    """Bruit gaussien répétable centré-réduit, détails de taille ≈ `periode` pixels.

    Filtre passe-bande log-normal autour de la fréquence 1/periode.
    `aniso` = (ax, ay) étire les motifs : ax < 1 allonge selon x.
    """
    rng = np.random.default_rng(graine)
    blanc = rng.standard_normal((taille, taille))
    fx = np.fft.fftfreq(taille)[None, :] / max(aniso[0], 1e-6)
    fy = np.fft.fftfreq(taille)[:, None] / max(aniso[1], 1e-6)
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1e-9
    f0 = 1.0 / periode
    filtre = np.exp(-(np.log(f / f0) ** 2) / (2.0 * largeur * largeur))
    filtre[0, 0] = 0.0
    x = np.real(np.fft.ifft2(np.fft.fft2(blanc) * filtre))
    return (x - x.mean()) / (x.std() + 1e-12)


def fbm(taille: int, graine: int, periode: float, octaves: int = 4,
        aniso: tuple = (1.0, 1.0)) -> np.ndarray:
    """Somme d'octaves de bruit (relief naturel), centrée-réduite."""
    total = np.zeros((taille, taille))
    amp = 1.0
    for k in range(octaves):
        total += amp * bruit(taille, graine + 101 * k, periode / (2 ** k), 0.6, aniso)
        amp *= 0.5
    return (total - total.mean()) / (total.std() + 1e-12)


def lisse(a: float, b: float, x: np.ndarray) -> np.ndarray:
    """smoothstep comme en GLSL."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def flou(img: np.ndarray, rayon: float) -> np.ndarray:
    """Flou gaussien périodique (FFT), pour adoucir les arêtes du relief."""
    n = img.shape[0]
    f = np.fft.fftfreq(n)
    g = np.exp(-2.0 * (np.pi * rayon) ** 2 * (f[None, :] ** 2 + f[:, None] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(img) * g))


def normales(hauteur: np.ndarray, force: float) -> np.ndarray:
    """Carte de normales RGB uint8 depuis une hauteur (pixels), dérivées périodiques."""
    dx = (np.roll(hauteur, -1, axis=1) - np.roll(hauteur, 1, axis=1)) * 0.5 * force
    dy = (np.roll(hauteur, -1, axis=0) - np.roll(hauteur, 1, axis=0)) * 0.5 * force
    n = np.stack([-dx, -dy, np.ones_like(dx)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.clip(np.round((n * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)


def vers_srgb(lineaire: np.ndarray) -> np.ndarray:
    """Couleur linéaire [0, 1] → sRGB 8 bits (les textures sont lues avec source_color)."""
    x = np.clip(lineaire, 0.0, 1.0)
    s = np.where(x <= 0.0031308, 12.92 * x, 1.055 * np.power(x, 1.0 / 2.4) - 0.055)
    return np.clip(np.round(s * 255.0), 0, 255).astype(np.uint8)


def couleur(rgb_lineaire: np.ndarray, brillance: np.ndarray) -> np.ndarray:
    """Assemble RGBA uint8 : RGB en sRGB, A = brillance (linéaire, 0 mat → 1 brillant)."""
    a = np.clip(np.round(np.clip(brillance, 0.0, 1.0) * 255.0), 0, 255).astype(np.uint8)
    return np.concatenate([vers_srgb(rgb_lineaire), a[..., None]], axis=-1)


def gris(valeur: np.ndarray, teinte: tuple) -> np.ndarray:
    """Image RGB linéaire = valeur (H×W) × teinte (r, g, b)."""
    return valeur[..., None] * np.asarray(teinte, dtype=np.float64)[None, None, :]


def partition(rng: np.random.Generator, total: int, mini: int, maxi: int) -> list:
    """Découpe `total` pixels en morceaux de longueur entre mini et maxi (somme exacte)."""
    tailles = []
    reste = total
    while reste > maxi:
        t = int(rng.integers(mini, maxi + 1))
        if reste - t < mini:
            t = reste - mini
        tailles.append(t)
        reste -= t
    tailles.append(reste)
    return tailles


def enregistrer(chemin: Path, pixels: np.ndarray) -> None:
    """Écrit un PNG (Pillow, compression maximale). Import local : les tests n'en ont pas besoin."""
    from PIL import Image

    chemin.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.ascontiguousarray(pixels)).save(chemin, format="PNG", optimize=True, compress_level=9)
