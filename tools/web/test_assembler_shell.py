"""Tests de tools/web/assembler_shell.py (python3 -m pytest tools/web)."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import assembler_shell as A  # noqa: E402


def test_marqueurs_godot_presents_une_fois():
    page, maquette = A.assembler()
    for m in A.MARQUEURS_GODOT:
        assert page.count(m) == 1, m
        assert m not in maquette, m
    assert '<script src="$GODOT_URL"></script>' in page
    assert "const GODOT_CONFIG = $GODOT_CONFIG;" in page
    assert "new Engine(" in page and "startGame(" in page


def test_tout_est_en_ligne():
    page, _ = A.assembler()
    assert page.count("@font-face") == 4
    assert "data:font/woff2;base64," in page
    assert "/*@@" not in page
    assert 'id="canvas"' in page
    assert 'content="width=device-width, initial-scale=1"' in page
    assert "viewport-fit" not in page


def test_fichiers_generes_a_jour():
    assert A.main(["--verifier"]) == 0


def test_credits_texte_simple_et_inclus():
    import generer_credits as G
    d = G.convertir(G.SOURCE.read_text(encoding="utf-8"))
    assert d["sections"] and all(s["titre"] and s["lignes"] for s in d["sections"])
    tout = " ".join(l for s in d["sections"] for l in s["lignes"])
    assert "**" not in tout and "`" not in tout and "Atkinson Hyperlegible" in tout
    page, _ = A.assembler()
    assert "window.MetroCreditsDonnees = " in page
