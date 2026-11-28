"""Contrôle visuel : tracé en plan + profil en long de data/lines/M1.json (PNG).

Usage : python3 tools/data_pipeline/tracer.py [sortie.png]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]


def tracer(chemin_json: Path, sortie: Path) -> None:
    ligne = json.loads(chemin_json.read_text(encoding="utf-8"))
    pts = np.array(ligne["axe"]["points"])
    pas = ligne["axe"]["pas_m"]
    pk = np.arange(len(pts)) * pas
    fig, (plan, prof) = plt.subplots(2, 1, figsize=(16, 11),
                                     gridspec_kw={"height_ratios": [3, 1]})
    plan.plot(pts[:, 0], pts[:, 1], color="#c9a000", lw=2, label="axe")
    for c in ligne["courbes"]:
        if c["rayon_m"] < 150:
            i0, i1 = int(c["pk_debut"] / pas), int(c["pk_fin"] / pas) + 1
            plan.plot(pts[i0:i1, 0], pts[i0:i1, 1], color="#d00000", lw=4)
    for st in ligne["stations"]:
        i = int(round(st["pk"] / pas))
        x, y = pts[i, 0], pts[i, 1]
        marque = "s" if st["type_quai"] == "central" else "o"
        plan.plot(x, y, marque, color="#1f3a93", ms=7)
        plan.annotate(f"{st['nom']}\nPK {st['pk']:.0f}", (x, y), fontsize=7,
                      xytext=(4, 8 if len(plan.texts) % 2 else -18), textcoords="offset points")
    plan.set_aspect("equal")
    plan.set_title("Ligne 1 — axe (rouge : courbes R < 150 m ; carré : quai central)")
    plan.set_xlabel("est (m)")
    plan.set_ylabel("nord (m)")
    plan.grid(alpha=0.3)
    prof.plot(pk, pts[:, 2], color="#444")
    for st in ligne["stations"]:
        prof.axvline(st["pk"], color="#1f3a93", alpha=0.25)
    vit = ligne["limites_vitesse"]
    ax2 = prof.twinx()
    for v in vit:
        ax2.plot([v["pk_debut"], v["pk_fin"]], [v["kmh"]] * 2, color="#d00000", lw=1)
    ax2.set_ylabel("limite (km/h)", color="#d00000")
    ax2.set_ylim(0, 80)
    prof.set_xlabel("PK (m)")
    prof.set_ylabel("niveau du rail (m, estimé)")
    prof.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(sortie, dpi=110)


if __name__ == "__main__":
    destination = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("trace_m1.png")
    tracer(RACINE / "data" / "lines" / "M1.json", destination)
    print(f"Image écrite : {destination}")
