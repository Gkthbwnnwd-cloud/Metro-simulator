#!/usr/bin/env python3
"""Assemble la page web du jeu (modèle « Custom HTML shell » de l'export web Godot 4).

Godot ne copie que le fichier shell.html : tout doit donc être EN LIGNE.
Ce script lit les sources lisibles de web/src/ et produit :
  - web/shell.html    : modèle pour l'export Godot (marqueurs $GODOT_... intacts) ;
  - web/maquette.html : même page, marqueurs remplacés, pour tester les menus sans Godot.
Les polices Atkinson Hyperlegible (assets/fonts/*.woff2) sont incluses en base64, et les
crédits (web/src/credits.json, refait ici à partir de CREDITS.md par generer_credits.py) en JSON.

Lancement : python3 tools/web/assembler_shell.py   (option --verifier : échoue si
les fichiers générés ne sont pas à jour).
"""
from __future__ import annotations

import base64
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generer_credits  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
SRC = RACINE / "web" / "src"
POLICES = RACINE / "assets" / "fonts"

# Ordre de concaténation des scripts (les dépendances d'abord).
SCRIPTS = [
    "stockage.js", "voix.js", "son.js", "icones.js", "ecrans.js",
    "menus_accueil.js", "menus_jeu.js", "menus_depart.js", "menus_reglages.js", "menus_credits.js", "conduite_vo.js",
    "maquette.js", "shell.js",
]

# Plages Unicode reprises du paquet @fontsource/atkinson-hyperlegible.
PLAGE_LATIN = ("U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,"
               "U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD")
PLAGE_LATIN_EXT = ("U+0100-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+0304,U+0308,"
                   "U+0329,U+1D00-1DBF,U+1E00-1E9F,U+1EF2-1EFF,U+2020,U+20A0-20AB,U+20AD-20C0,"
                   "U+2113,U+2C60-2C7F,U+A720-A7FF")

MARQUEURS_GODOT = ["$GODOT_PROJECT_NAME", "$GODOT_HEAD_INCLUDE", "$GODOT_URL", "$GODOT_CONFIG"]

REMPLACEMENTS_MAQUETTE = {
    "$GODOT_PROJECT_NAME": "Métro (maquette)",
    "$GODOT_HEAD_INCLUDE": "",
    "$GODOT_URL": "moteur_absent.js",  # fichier inexistant : Engine reste indéfini
    "$GODOT_CONFIG": "null",
}


def css_polices() -> str:
    """Règles @font-face avec les woff2 en base64."""
    regles = []
    for sous_ensemble, plage in (("latin-ext", PLAGE_LATIN_EXT), ("latin", PLAGE_LATIN)):
        for graisse in (400, 700):
            fichier = POLICES / f"atkinson-hyperlegible-{sous_ensemble}-{graisse}-normal.woff2"
            donnees = base64.b64encode(fichier.read_bytes()).decode("ascii")
            regles.append(
                "@font-face{font-family:'Atkinson Hyperlegible';font-style:normal;font-display:swap;"
                f"font-weight:{graisse};src:url(data:font/woff2;base64,{donnees}) format('woff2');"
                f"unicode-range:{plage};}}"
            )
    return "\n".join(regles)


def donnees_depart() -> str:
    """Trajets de la ligne 6 avec le nom des stations, pour le menu de départ (menus_depart.js)."""
    trajets = json.loads((RACINE / "data" / "trajets.json").read_text(encoding="utf-8"))
    lignes: dict[str, dict] = {}
    sortie = {}
    for ident, t in trajets.items():
        if t.get("ligne") != "M6":
            continue
        code = t["ligne"]
        if code not in lignes:
            ligne = json.loads((RACINE / "data" / "lines" / f"{code}.json").read_text(encoding="utf-8"))
            lignes[code] = {s["id"]: s["nom"] for s in ligne["stations"]}
        sortie[ident] = {"nom": t["nom"], "ligne": code,
                         "stations": [{"id": s, "nom": lignes[code][s]} for s in t["stations"]]}
    return json.dumps(sortie, ensure_ascii=False, sort_keys=True).replace("</", "<\\/")


def verifier_source(nom: str, texte: str) -> None:
    if "$GODOT_" in texte:
        raise SystemExit(f"Erreur : {nom} contient « $GODOT_ » (réservé aux marqueurs de Godot).")
    if "</script" in texte.lower() or "</style" in texte.lower():
        raise SystemExit(f"Erreur : {nom} contient une balise fermante interdite en ligne.")


def assembler() -> tuple[str, str]:
    base = (SRC / "shell_base.html").read_text(encoding="utf-8")
    for m in MARQUEURS_GODOT:
        if m not in base:
            raise SystemExit(f"Erreur : marqueur {m} absent de shell_base.html.")
    css = (SRC / "shell.css").read_text(encoding="utf-8")
    verifier_source("shell.css", css)
    morceaux = []
    for nom in SCRIPTS:
        texte = (SRC / nom).read_text(encoding="utf-8")
        verifier_source(nom, texte)
        morceaux.append(f"// ===== {nom} =====\n{texte}")
    credits = generer_credits.texte_json().strip().replace("</", "<\\/")
    morceaux.insert(0, f"// ===== credits.json (CREDITS.md) =====\nwindow.MetroCreditsDonnees = {credits};")
    morceaux.insert(1, "// ===== data/trajets.json + data/lines/M6.json (ligne 6) =====\n"
                    f"window.MetroDepartDonnees = {donnees_depart()};")
    js = "\n".join(morceaux)
    page = (base.replace("/*@@POLICES@@*/", css_polices())
                .replace("/*@@CSS@@*/", css)
                .replace("/*@@JS@@*/", js))
    maquette = page
    for m, v in REMPLACEMENTS_MAQUETTE.items():
        maquette = maquette.replace(m, v)
    return page, maquette


def main(argv: list[str]) -> int:
    page, maquette = assembler()
    sorties = {RACINE / "web" / "shell.html": page, RACINE / "web" / "maquette.html": maquette,
               generer_credits.SORTIE: generer_credits.texte_json()}
    if "--verifier" in argv:
        perimes = [str(p.relative_to(RACINE)) for p, t in sorties.items()
                   if not p.exists() or p.read_text(encoding="utf-8") != t]
        if perimes:
            print("Pas à jour : " + ", ".join(perimes) + " (lancez tools/web/assembler_shell.py)")
            return 1
        print("web/shell.html, web/maquette.html et web/src/credits.json sont à jour.")
        return 0
    for chemin, texte in sorties.items():
        chemin.write_text(texte, encoding="utf-8")
        print(f"Écrit : {chemin.relative_to(RACINE)} ({len(texte.encode('utf-8')) // 1024} Ko)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
