#!/usr/bin/env python3
"""Génère toutes les textures du monde 3D dans assets/textures/ (licence CC0).

Usage : python3 tools/textures/generer_textures.py [dossier_sortie]

Déterministe (graines fixes). Images répétables (bords qui se raccordent).
Écrit aussi, pour chaque PNG, le fichier .import de Godot avec les mipmaps activés
et une compression sans perte (pas de VRAM : sûr sur Safari / WebGL 2).
Le nom des fichiers est lu par world/environment/eclairage.gd.
"""
import hashlib
import sys
from pathlib import Path

import numpy as np

ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI))

import tex_commun as tc  # noqa: E402
import textures_murs as murs  # noqa: E402
import textures_voie as voie  # noqa: E402

DOSSIER = ICI.parents[1] / "assets" / "textures"
RES = "res://assets/textures/"

# nom → (fonction, taille). Les fonctions « murs » renvoient (couleur, normales).
TEXTURES = {
    "maconnerie": (murs.maconnerie, 1024),
    "carrelage": (murs.carrelage, 1024),
    "beton": (voie.beton, 512),
    "acier": (voie.acier, 512),
    "bois": (voie.bois, 512),
    "dalles": (voie.dalles, 512),
    "piste": (voie.piste, 512),
}


def calculer() -> dict:
    """Calcule toutes les images en mémoire : nom de fichier (sans .png) → tableau uint8."""
    images = {}
    for nom, (fonction, taille) in TEXTURES.items():
        res = fonction(taille)
        if isinstance(res, tuple):
            images[nom] = res[0]
            images[nom + "_normales"] = res[1]
        else:
            images[nom] = res
    return images


def texte_import(nom_fichier: str, normale: bool) -> str:
    """Fichier .import de Godot 4 (importeur « texture ») : mipmaps, sans perte."""
    chemin = RES + nom_fichier
    dest = "res://.godot/imported/%s-%s.ctex" % (nom_fichier, hashlib.md5(chemin.encode()).hexdigest())
    return "\n".join([
        "[remap]",
        "",
        'importer="texture"',
        'type="CompressedTexture2D"',
        'path="%s"' % dest,
        "metadata={",
        '"vram_texture": false',
        "}",
        "",
        "[deps]",
        "",
        'source_file="%s"' % chemin,
        'dest_files=["%s"]' % dest,
        "",
        "[params]",
        "",
        "compress/mode=0",
        "compress/high_quality=false",
        "compress/lossy_quality=0.7",
        "compress/hdr_compression=1",
        "compress/normal_map=%d" % (1 if normale else 2),
        "compress/channel_pack=0",
        "mipmaps/generate=true",
        "mipmaps/limit=-1",
        "roughness/mode=0",
        'roughness/src_normal=""',
        "process/fix_alpha_border=false",
        "process/premult_alpha=false",
        "process/normal_map_invert_y=false",
        "process/hdr_as_srgb=false",
        "process/hdr_clamp_exposure=false",
        "process/size_limit=0",
        "detect_3d/compress_to=0",
        "",
    ])


def generer(dossier: Path = DOSSIER) -> list:
    """Écrit les PNG et leurs .import ; renvoie la liste des fichiers PNG écrits."""
    ecrits = []
    for nom, pixels in calculer().items():
        chemin = dossier / (nom + ".png")
        tc.enregistrer(chemin, pixels)
        imp = chemin.with_name(chemin.name + ".import")
        imp.write_text(texte_import(chemin.name, nom.endswith("_normales")), encoding="utf-8")
        ecrits.append(chemin)
    return ecrits


def main() -> None:
    dossier = Path(sys.argv[1]) if len(sys.argv) > 1 else DOSSIER
    total = 0
    for chemin in generer(dossier):
        taille = chemin.stat().st_size
        total += taille
        print("%-28s %7.0f ko" % (chemin.name, taille / 1024))
    print("Total : %.2f Mo" % (total / 1024 / 1024))


if __name__ == "__main__":
    main()
