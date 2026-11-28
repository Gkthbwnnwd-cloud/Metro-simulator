"""Valeurs ESTIMÉES (non tirées directement d'une source) : vitesses, profil
en long, profondeurs, style. Chaque sortie porte « estime » et une « methode »."""
from __future__ import annotations

import math

import numpy as np

V_MAX_KMH = 70
V_MIN_COURBE_KMH = 20
V_TERMINUS_KMH = 30
MARGE_TERMINUS_M = 50.0
LONGUEUR_TROU_MAX_M = 60.0  # retour à 70 km/h ignoré entre deux courbes proches     # zone à 30 km/h prolongée au-delà du quai terminus
PENTE_MAX = 40.0            # ‰
LONGUEUR_PALIER_STATION = 110.0  # palier (pente nulle) centré sur chaque station

# Niveau du rail estimé (m, 0 = surface moyenne). Stations de 1900 construites
# juste sous la chaussée (≈ -6 à -8 m) ; prolongements 1992 sous la dalle de
# La Défense plus profonds ; Bastille à l'air libre au-dessus du canal.
PROFONDEURS = {
    "la_defense": 10.0, "esplanade_de_la_defense": 6.0, "pont_de_neuilly": 6.0,
    "les_sablons": 7.0, "porte_maillot": 8.0, "argentine": 7.0,
    "charles_de_gaulle_etoile": 8.0, "george_v": 7.0, "franklin_d_roosevelt": 7.0,
    "champs_elysees_clemenceau": 7.0, "concorde": 6.0, "tuileries": 6.0,
    "palais_royal_musee_du_louvre": 6.0, "louvre_rivoli": 6.0, "chatelet": 7.0,
    "hotel_de_ville": 7.0, "saint_paul": 6.0, "bastille": 0.0, "gare_de_lyon": 7.0,
    "reuilly_diderot": 6.0, "nation": 7.0, "porte_de_vincennes": 6.0,
    "saint_mande": 8.0, "berault": 8.0, "chateau_de_vincennes": 8.0,
}
METHODE_PROFONDEUR = ("estimation : stations de 1900 sous chaussée -6 à -8 m, "
                      "terminus de La Défense (1992) sous la dalle -10 m, Esplanade (1992) en tranchée couverte -6 m, "
                      "Bastille à l'air libre (tags OSM tunnel/bridge)")
ALT_PONT_NEUILLY = 1.0      # rail sur le pont de Neuilly ≈ niveau des quais de Seine
ALT_AIR_LIBRE_BASTILLE = 0.0


def vitesse_courbe(rayon: float) -> int:
    """v = 3,6·√(0,65·R) km/h arrondi aux 5 km/h inférieurs, bornée [20 ; 70]."""
    v = 3.6 * math.sqrt(0.65 * rayon)
    return int(max(V_MIN_COURBE_KMH, min(V_MAX_KMH, math.floor(v / 5) * 5)))


def limites_vitesse(longueur: float, pas: float, courbes: list[dict],
                    pk_terminus_debut: float, pk_terminus_fin: float) -> list[dict]:
    """Limites par tronçons contigus couvrant [0 ; longueur] sans trou."""
    n = int(round(longueur / pas)) + 1
    s = np.arange(n) * pas
    s[-1] = longueur
    v = np.full(n, V_MAX_KMH)
    raison = np.array(["ligne"] * n, dtype=object)
    for c in courbes:
        vc = vitesse_courbe(c["rayon_m"])
        masque = (s >= c["pk_debut"]) & (s <= c["pk_fin"]) & (vc < v)
        v[masque], raison[masque] = vc, "courbe"
    _combler_trous(v, raison, int(LONGUEUR_TROU_MAX_M / pas))
    terminus = (s <= pk_terminus_debut) | (s >= pk_terminus_fin)
    v[terminus], raison[terminus] = V_TERMINUS_KMH, "terminus"
    tronçons: list[dict] = []
    debut = 0
    for i in range(1, n + 1):
        if i == n or v[i] != v[debut] or raison[i] != raison[debut]:
            fin_pk = float(s[i]) if i < n else float(longueur)
            tronçons.append({"pk_debut": round(float(s[debut]), 1), "pk_fin": round(fin_pk, 1),
                             "kmh": int(v[debut]), "raison": str(raison[debut]),
                             "estime": True, "methode": _methode_vitesse(str(raison[debut]))})
            debut = i
    return tronçons


def _combler_trous(v: np.ndarray, raison: np.ndarray, n_max: int) -> None:
    """Un retour à 70 km/h plus court que n_max points entre deux courbes est
    supprimé : on garde la plus élevée des deux limites voisines."""
    i, n = 0, len(v)
    while i < n:
        if raison[i] != "ligne":
            i += 1
            continue
        j = i
        while j + 1 < n and raison[j + 1] == "ligne":
            j += 1
        if 0 < i and j + 1 < n and j - i + 1 <= n_max:
            v[i:j + 1] = max(v[i - 1], v[j + 1])
            raison[i:j + 1] = "courbe"
        i = j + 1


def _methode_vitesse(raison: str) -> str:
    return {"ligne": "vitesse maximale supposée de la ligne (70 km/h)",
            "courbe": "v = 3,6·√(0,65·R) arrondi aux 5 km/h inférieurs, min 20",
            "terminus": "30 km/h supposés dans les zones terminus et arrière-gares"}[raison]


def points_de_controle(stations: list[dict], plages_air_libre: list[tuple[float, float, str]]
                       ) -> list[tuple[float, float, str]]:
    """Points (pk, altitude, origine) du profil : paliers de station, pont, Bastille."""
    points = []
    demi = LONGUEUR_PALIER_STATION / 2
    for st in stations:
        alt = -st["profondeur_m"]
        points += [(st["pk"] - demi, alt, st["id"]), (st["pk"] + demi, alt, st["id"])]
    for debut, fin, genre in plages_air_libre:
        alt = ALT_PONT_NEUILLY if genre == "seine" else ALT_AIR_LIBRE_BASTILLE
        points += [(debut, alt, genre), (fin, alt, genre)]
    points.sort()
    return points


def profil(longueur: float, controles: list[tuple[float, float, str]]) -> tuple[list[dict], callable]:
    """Profil en long par interpolation linéaire des points de contrôle, pentes
    écrêtées à ±PENTE_MAX ‰ (en décalant l'altitude du point suivant)."""
    pks = [0.0] + [p for p, _, _ in controles] + [longueur]
    alts = [controles[0][1]] + [a for _, a, _ in controles] + [controles[-1][1]]
    # Fusion des points trop proches (moins d'1 m) et écrêtage des pentes.
    pk_ok, alt_ok = [pks[0]], [alts[0]]
    for p, a in zip(pks[1:], alts[1:]):
        if p - pk_ok[-1] < 1.0:
            continue
        pente = (a - alt_ok[-1]) / (p - pk_ok[-1]) * 1000
        if abs(pente) > PENTE_MAX:
            a = alt_ok[-1] + math.copysign(PENTE_MAX, pente) * (p - pk_ok[-1]) / 1000
        pk_ok.append(p)
        alt_ok.append(a)
    segments = []
    for (p0, a0), (p1, a1) in zip(zip(pk_ok, alt_ok), zip(pk_ok[1:], alt_ok[1:])):
        pente = round((a1 - a0) / (p1 - p0) * 1000, 1)
        if segments and segments[-1]["pente_pour_mille"] == pente:
            segments[-1]["pk_fin"] = round(p1, 1)
            continue
        segments.append({"pk_debut": round(p0, 1), "pk_fin": round(p1, 1),
                         "pente_pour_mille": pente, "estime": True,
                         "methode": "interpolation linéaire entre paliers de station "
                                    "(profondeurs estimées), pont de Neuilly et Bastille "
                                    "(tronçons hors tunnel OSM), pente ≤ 40 ‰"})
    pk_arr, alt_arr = np.array(pk_ok), np.array(alt_ok)
    return segments, lambda pk: np.interp(pk, pk_arr, alt_arr)


def style(identifiant: str, terminus: bool) -> str:
    if terminus:
        return "terminus"
    if identifiant == "bastille":
        return "aerienne"
    return "classique"
