#!/usr/bin/env python3
"""Tests des textures générées (pytest, ou exécution directe : python3 test_textures.py).

Sans Pillow : les images sont recalculées en mémoire ; les PNG livrés sont seulement
contrôlés par leur en-tête (dimensions) et leur taille.
Vérifie : raccord des bords (répétabilité), dimensions puissances de 2, déterminisme,
présence des fichiers et des .import (mipmaps), taille totale < 8 Mo.
"""
import struct
import sys
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))

import generer_textures as gen  # noqa: E402

TAILLE_MAX = 8 * 1024 * 1024
_CACHE = {}


def _images() -> dict:
    if not _CACHE:
        _CACHE.update(gen.calculer())
    return _CACHE


def _ecart_moyen(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.mean(np.abs(a.astype(np.float64) - b.astype(np.float64))))


def test_bords_raccordes():
    """Le saut entre le dernier et le premier pixel ne dépasse pas les sauts intérieurs.

    Les joints réguliers (carrelage, dalles) tombent exactement sur le bord : le saut
    du raccord est alors celui d'un joint ordinaire, d'où la comparaison au maximum.
    """
    for nom, img in _images().items():
        x = img.astype(np.float64)
        for axe in (0, 1):
            sauts = np.mean(np.abs(np.diff(x, axis=axe)), axis=tuple(a for a in (0, 1, 2) if a != axe))
            raccord = _ecart_moyen(np.take(img, -1, axis=axe), np.take(img, 0, axis=axe))
            assert raccord <= 1.05 * sauts.max() + 0.5, (
                f"{nom} : raccord axe {axe} = {raccord:.2f} (max intérieur {sauts.max():.2f})")
            assert raccord <= 4.0 * np.median(sauts) + 0.5 or raccord <= np.percentile(sauts, 99.5), (
                f"{nom} : raccord axe {axe} = {raccord:.2f} anormal")


def test_dimensions_puissances_de_deux():
    for nom, img in _images().items():
        h, w = img.shape[:2]
        assert h == w, f"{nom} : image non carrée"
        assert h & (h - 1) == 0, f"{nom} : {h} n'est pas une puissance de 2"
        attendu = 1024 if nom.split("_")[0] in ("maconnerie", "carrelage") else 512
        assert h == attendu, f"{nom} : {h} px au lieu de {attendu}"


def test_canaux_et_contenu():
    for nom, img in _images().items():
        assert img.dtype == np.uint8
        if nom.endswith("_normales"):
            assert img.shape[2] == 3, f"{nom} : normales en RGB"
            bleu = img[..., 2].astype(float)
            assert bleu.min() > 128, f"{nom} : normales retournées"
        else:
            assert img.shape[2] == 4, f"{nom} : couleur + brillance (RGBA)"
        assert img[..., :3].std() > 2.0, f"{nom} : image trop uniforme"


def test_tunnel_sombre_station_claire():
    """La maçonnerie est grise et sombre, le carrelage nettement blanc."""
    mac = _images()["maconnerie"][..., :3].mean()
    car = _images()["carrelage"][..., :3].mean()
    assert 50 < mac < 140, f"maçonnerie : moyenne {mac:.0f}"
    assert car > 200, f"carrelage : moyenne {car:.0f}"


def test_deterministe():
    a = gen.TEXTURES["beton"][0](512)
    b = gen.TEXTURES["beton"][0](512)
    assert np.array_equal(a, b), "béton : deux calculs différents"
    c1, n1 = gen.TEXTURES["carrelage"][0](1024)
    assert np.array_equal(c1, _images()["carrelage"]) and np.array_equal(n1, _images()["carrelage_normales"])


def _dimensions_png(chemin: Path) -> tuple:
    with open(chemin, "rb") as f:
        tete = f.read(24)
    assert tete[:8] == b"\x89PNG\r\n\x1a\n", f"{chemin.name} : pas un PNG"
    return struct.unpack(">II", tete[16:24])


def test_fichiers_livres():
    total = 0
    for nom, img in _images().items():
        chemin = gen.DOSSIER / (nom + ".png")
        assert chemin.is_file(), f"manquant : {chemin.name} (lancer generer_textures.py)"
        w, h = _dimensions_png(chemin)
        assert (h, w) == img.shape[:2], f"{chemin.name} : dimensions {w}×{h}"
        imp = chemin.with_name(chemin.name + ".import")
        assert imp.is_file(), f"manquant : {imp.name}"
        texte = imp.read_text(encoding="utf-8")
        assert "mipmaps/generate=true" in texte, f"{imp.name} : mipmaps non activés"
        assert 'importer="texture"' in texte
        total += chemin.stat().st_size
    assert total < TAILLE_MAX, f"textures trop lourdes : {total / 1e6:.1f} Mo"


if __name__ == "__main__":
    for nom_test, f in list(globals().items()):
        if nom_test.startswith("test_") and callable(f):
            f()
            print("ok", nom_test)
