#!/usr/bin/env python3
"""Convertit CREDITS.md en web/src/credits.json : une liste de sections en texte simple,
lisible par la page « Crédits » des menus (Réglages → Crédits) et par VoiceOver.

Format produit : {"titre": "Crédits", "sections": [{"titre": "...", "lignes": ["...", ...]}]}
Le Markdown est simplifié : pas de `code`, de **gras** ni de liens (« texte (adresse) »),
chemins réduits au nom du fichier, commandes de développement retirées.

Lancement : python3 tools/web/generer_credits.py   (option --verifier : échoue si
web/src/credits.json n'est pas à jour). tools/web/assembler_shell.py l'appelle aussi.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
SOURCE = RACINE / "CREDITS.md"
SORTIE = RACINE / "web" / "src" / "credits.json"


def nettoyer(texte: str) -> str:
    """Markdown → texte simple, lisible à voix haute."""
    t = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r"\1 (\2)", texte)
    t = re.sub(r"\(`?python3 [^)]*\)", "", t)  # commandes pour les développeurs
    t = t.replace("**", "").replace("`", "")
    # Chemins de fichiers du dépôt : seulement le nom du fichier (les adresses web restent entières).
    t = re.sub(r"(?<![\w/:.])(?:[\w{},.-]+/)+([\w{},.-]+\.\w+)", r"\1", t)
    t = re.sub(r"\s+([,.)])", r"\1", t)
    t = re.sub(r"\(\s+", "(", t)
    return re.sub(r"\s{2,}", " ", t).strip()


def convertir(markdown: str) -> dict:
    sections: list[dict] = []
    courante: dict | None = None
    morceau: list[str] = []

    def fermer() -> None:
        if morceau and courante is not None:
            ligne = nettoyer(" ".join(morceau))
            if ligne:
                courante["lignes"].append(ligne)
        morceau.clear()

    for brute in markdown.splitlines():
        ligne = brute.rstrip()
        titre = re.match(r"^(#{1,3})\s+(.*)$", ligne)
        if titre:
            fermer()
            niveau, texte = len(titre.group(1)), nettoyer(titre.group(2))
            if niveau == 1:
                continue
            courante = {"titre": texte, "lignes": []}
            sections.append(courante)
            continue
        if not ligne.strip():
            fermer()
            continue
        if re.match(r"^\s*[-*]\s+", ligne):
            fermer()
            morceau.append(re.sub(r"^\s*[-*]\s+", "", ligne))
        else:
            morceau.append(ligne.strip())
    fermer()
    return {"titre": "Crédits", "sections": [s for s in sections if s["lignes"]]}


def texte_json() -> str:
    donnees = convertir(SOURCE.read_text(encoding="utf-8"))
    return json.dumps(donnees, ensure_ascii=False, indent=1) + "\n"


def main(argv: list[str]) -> int:
    texte = texte_json()
    if "--verifier" in argv:
        if not SORTIE.exists() or SORTIE.read_text(encoding="utf-8") != texte:
            print("Pas à jour : web/src/credits.json (lancez tools/web/generer_credits.py)")
            return 1
        print("web/src/credits.json est à jour.")
        return 0
    SORTIE.write_text(texte, encoding="utf-8")
    print(f"Écrit : {SORTIE.relative_to(RACINE)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
