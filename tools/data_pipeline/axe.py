"""Construction de l'axe de la ligne à partir des voies OSM."""
from __future__ import annotations

import numpy as np

import extremites
import geometrie
import osm

PAS_M = 5.0
SIGMA_LISSAGE_M = 8.0
MARGE_TERMINUS_M = 100.0   # axe prolongé au-delà du centre des terminus


def voie_sens1_prolongee(sens1: osm.Itineraire, sens2: osm.Itineraire,
                         longueur_m: float = 400.0) -> tuple[np.ndarray, dict]:
    """Voie 1 (itinéraire La Défense → Château de Vincennes) en Lambert-93,
    prolongée au-delà de Château de Vincennes sur la voie d'accès à l'atelier
    (l'itinéraire OSM s'arrête au point d'arrêt du terminus)."""
    ligne = set(sens1.noeuds) | set(sens2.noeuds)
    fin = sens1.noeuds[-1]
    graphe, brut = extremites.collecter("est", sens1.points[-1])
    suite = extremites.prolongement(graphe, brut["coords"], fin, ligne - {fin}, longueur_m)
    lonlat = list(sens1.points) + [brut["coords"][n] for n in suite[1:]]
    return geometrie.projeter(lonlat), {"noeuds_prolongement": suite}


def axe_depuis_voie1(voie1: np.ndarray, entraxe: float) -> np.ndarray:
    """Axe = voie 1 lissée décalée vers la gauche d'un demi-entraxe
    (en sens 1, la voie 1 est à droite de l'axe), rééchantillonnée à PAS_M."""
    fin = geometrie.reechantillonner(voie1, 1.0)
    lisse = geometrie.lisser(fin, SIGMA_LISSAGE_M, 1.0)
    decale = geometrie.decaler(lisse, entraxe / 2)
    return geometrie.reechantillonner(decale, PAS_M)


def rogner(axe: np.ndarray, pk_debut: float, pk_fin: float) -> np.ndarray:
    """Portion d'axe entre deux PK, rééchantillonnée à PAS_M depuis pk_debut."""
    s = geometrie.abscisses(axe)
    pk_fin = min(pk_fin, s[-1])
    n = int(np.floor((pk_fin - pk_debut) / PAS_M)) + 1
    cibles = pk_debut + np.arange(n) * PAS_M
    return np.column_stack([np.interp(cibles, s, axe[:, 0]), np.interp(cibles, s, axe[:, 1])])


def origine_ronde(points: np.ndarray, pas: float = 1000.0) -> tuple[float, float]:
    """Point rond (multiple de `pas`) le plus proche du milieu de l'emprise."""
    centre = (points.min(axis=0) + points.max(axis=0)) / 2
    return float(np.round(centre[0] / pas) * pas), float(np.round(centre[1] / pas) * pas)
