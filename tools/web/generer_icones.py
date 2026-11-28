"""Génère les icônes de l'application (écran d'accueil iPhone) : création originale.
Avant de rame stylisée blanche sur fond noir, phares jaunes. Aucun logo officiel."""
from pathlib import Path
from PIL import Image, ImageDraw

DOSSIER = Path(__file__).resolve().parents[2] / "web" / "icones"
JAUNE = (255, 210, 0)


def icone(taille: int) -> Image.Image:
    im = Image.new("RGB", (taille, taille), (0, 0, 0))
    d = ImageDraw.Draw(im)
    u = taille / 100.0
    d.rounded_rectangle([4 * u, 4 * u, 96 * u, 96 * u], radius=18 * u, outline=JAUNE, width=max(2, int(5 * u)))
    d.rounded_rectangle([22 * u, 18 * u, 78 * u, 82 * u], radius=10 * u, fill=(255, 255, 255))
    d.rectangle([28 * u, 26 * u, 72 * u, 50 * u], fill=(0, 0, 0))
    d.line([50 * u, 26 * u, 50 * u, 50 * u], fill=(255, 255, 255), width=max(1, int(3 * u)))
    for x in (34, 66):
        d.ellipse([(x - 6) * u, 60 * u, (x + 6) * u, 72 * u], fill=JAUNE)
    return im


if __name__ == "__main__":
    DOSSIER.mkdir(parents=True, exist_ok=True)
    for t in (144, 180, 512):
        icone(t).save(DOSSIER / f"icone_{t}.png")
    print("Icônes écrites dans", DOSSIER)
