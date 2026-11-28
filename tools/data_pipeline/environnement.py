"""Environnement des parties aériennes de la ligne 6 (data/lines/M6_environnement.json).

Pour chaque zone hors tunnel (tranchée de Bel-Air, viaduc de Bercy à Place
d'Italie), objets OSM à moins de RAYON_M de l'axe : bâtiments (emprise, hauteur
ou étages), rues (largeur estimée), Seine (polygone découpé), berges, espaces
verts, arbres, ponts voisins, voies ferrées ; plus une grille d'altitude du sol
(IGN RGE ALTI). Coordonnées dans le repère de M6.json : est / nord en mètres
depuis `origine_lambert93`, altitudes en m au-dessus de `altitude_reference_ngf_m`.
Format compact : polylignes et polygones en listes plates [x0, y0, x1, y1, ...]
arrondies à 0,1 m.
"""
from __future__ import annotations

import math

import numpy as np
from scipy.spatial import cKDTree

import geo_outils
import geometrie
import osm
import sources

RAYON_M = 250.0
PAS_GRILLE_M = 25.0
FUSION_ZONES_M = 60.0

TYPES_RUES = {"motorway": 14.0, "trunk": 14.0, "primary": 12.0, "secondary": 10.0,
              "tertiary": 8.0, "unclassified": 6.0, "residential": 6.0,
              "living_street": 5.0, "pedestrian": 6.0, "service": 4.0, "cycleway": 2.0,
              "footway": 2.0, "path": 2.0, "steps": 2.0, "track": 3.0,
              "motorway_link": 7.0, "trunk_link": 7.0, "primary_link": 7.0,
              "secondary_link": 6.0, "tertiary_link": 6.0}
VERTS = {"leisure": {"park", "garden", "playground", "pitch", "dog_park"},
         "landuse": {"grass", "recreation_ground", "village_green", "meadow", "forest",
                     "flowerbed", "allotments", "cemetery"},
         "natural": {"wood", "scrub", "grassland", "heath"}}
HAUTEURS_DEFAUT = {"garage": 4.0, "garages": 4.0, "shed": 3.0, "kiosk": 3.5, "roof": 5.0,
                   "hut": 3.0, "service": 4.0, "industrial": 9.0, "warehouse": 9.0,
                   "retail": 8.0, "commercial": 18.0, "office": 21.0, "school": 15.0,
                   "church": 20.0, "train_station": 12.0, "transportation": 8.0}
HAUTEUR_DEFAUT_M = 18.0   # immeuble parisien courant (R+5)


def _nombre(texte) -> float | None:
    if texte is None:
        return None
    try:
        return float(str(texte).replace(",", ".").replace("m", "").strip().split(";")[0])
    except ValueError:
        return None


def hauteur_batiment(tags: dict) -> tuple[float, int | None, bool, str]:
    """(hauteur m, étages, estimé ?, méthode courte)."""
    h = _nombre(tags.get("height"))
    niveaux = _nombre(tags.get("building:levels"))
    toit = _nombre(tags.get("roof:levels")) or 0.0
    etages = int(niveaux) if niveaux is not None else None
    if h is not None and h > 0:
        return round(h, 1), etages, False, "height"
    if niveaux is not None:
        return round(3.1 * niveaux + 1.0 + 2.6 * toit, 1), etages, True, "etages"
    defaut = HAUTEURS_DEFAUT.get(tags.get("building", ""), HAUTEUR_DEFAUT_M)
    return defaut, None, True, "defaut"


def polygones_eau(idx: dict) -> list[np.ndarray]:
    """Polygones d'eau (Lambert-93) : anneaux de la Seine (relation complète) et
    surfaces natural=water fermées des tuiles."""
    rel = osm.indexer(sources.relation_complete(sources.RELATION_SEINE))
    seine = rel[("relation", sources.RELATION_SEINE)]
    listes = [rel[("way", m["ref"])]["nodes"] for m in seine["members"]
              if m["type"] == "way" and m["role"] == "outer"]
    anneaux = []
    for ch in geo_outils.assembler_anneaux(listes):
        if ch[0] == ch[-1] and len(ch) > 3:
            anneaux.append(geometrie.projeter([(rel[("node", n)]["lon"], rel[("node", n)]["lat"])
                                               for n in ch]))
    for (genre, _), e in idx.items():
        t = e.get("tags", {})
        if genre == "way" and t.get("natural") == "water" and e["nodes"][0] == e["nodes"][-1]:
            pts = [(idx[("node", n)]["lon"], idx[("node", n)]["lat"]) for n in e["nodes"]
                   if ("node", n) in idx]
            if len(pts) > 3:
                anneaux.append(geometrie.projeter(pts))
    return anneaux


def _zones(sections: list[dict]) -> list[dict]:
    zones: list[dict] = []
    for sec in sections:
        if sec["type"] == "tunnel":
            continue
        if zones and sec["pk_debut"] - zones[-1]["pk_fin"] < FUSION_ZONES_M:
            zones[-1]["pk_fin"] = sec["pk_fin"]
            zones[-1]["types"].append(sec["type"])
        else:
            zones.append({"pk_debut": sec["pk_debut"], "pk_fin": sec["pk_fin"],
                          "types": [sec["type"]]})
    return zones


def _plat(pts: np.ndarray, origine) -> list[float]:
    return [round(float(v), 1) for p in pts for v in (p[0] - origine[0], p[1] - origine[1])]


class _Grille:
    """Grille régulière d'altitude du sol (IGN) sur un rectangle Lambert-93."""

    def __init__(self, nom: str, xmin, ymin, xmax, ymax, ref_ngf: float):
        self.x0 = math.floor(xmin / PAS_GRILLE_M) * PAS_GRILLE_M
        self.y0 = math.floor(ymin / PAS_GRILLE_M) * PAS_GRILLE_M
        self.nx = int(math.ceil((xmax - self.x0) / PAS_GRILLE_M)) + 1
        self.ny = int(math.ceil((ymax - self.y0) / PAS_GRILLE_M)) + 1
        xs = self.x0 + np.arange(self.nx) * PAS_GRILLE_M
        ys = self.y0 + np.arange(self.ny) * PAS_GRILLE_M
        gx, gy = np.meshgrid(xs, ys)
        from pyproj import Transformer
        tr = Transformer.from_crs("EPSG:2154", "EPSG:4326", always_xy=True)
        lon, lat = tr.transform(gx.ravel(), gy.ravel())
        z = np.array(sources.altitudes_ign(list(zip(lon, lat)), nom), dtype=float)
        z[z < -1000] = np.nan
        self.z = z.reshape(self.ny, self.nx) - ref_ngf

    def altitude(self, x: float, y: float) -> float | None:
        fx, fy = (x - self.x0) / PAS_GRILLE_M, (y - self.y0) / PAS_GRILLE_M
        i, j = int(np.clip(np.floor(fx), 0, self.nx - 2)), int(np.clip(np.floor(fy), 0, self.ny - 2))
        tx, ty = np.clip(fx - i, 0, 1), np.clip(fy - j, 0, 1)
        c = self.z[j:j + 2, i:i + 2]
        v = (c[0, 0] * (1 - tx) * (1 - ty) + c[0, 1] * tx * (1 - ty)
             + c[1, 0] * (1 - tx) * ty + c[1, 1] * tx * ty)
        return None if np.isnan(v) else round(float(v), 1)

    def json(self, origine) -> dict:
        return {"est0": round(self.x0 - origine[0], 1), "nord0": round(self.y0 - origine[1], 1),
                "pas_m": PAS_GRILLE_M, "nx": self.nx, "ny": self.ny,
                "z": [None if np.isnan(v) else round(float(v), 1) for v in self.z.ravel()]}


def construire(idx: dict, axe: np.ndarray, s_axe: np.ndarray, sections: list[dict],
               origine, ref_ngf: float, eau: list[np.ndarray], ponts: list[dict]) -> dict:
    zones = _zones(sections)
    masques = [(s_axe >= z["pk_debut"]) & (s_axe <= z["pk_fin"]) for z in zones]
    pts_aer = axe[np.any(masques, axis=0)]
    arbre = cKDTree(pts_aer)
    boites, grilles = [], []
    for k, (z, m) in enumerate(zip(zones, masques)):
        p = axe[m]
        b = (p[:, 0].min() - RAYON_M, p[:, 1].min() - RAYON_M,
             p[:, 0].max() + RAYON_M, p[:, 1].max() + RAYON_M)
        boites.append(b)
        grilles.append(_Grille(f"m6_grille_zone{k}", *b, ref_ngf))

    def proches(pts: np.ndarray) -> np.ndarray:
        return np.isfinite(arbre.query(pts, distance_upper_bound=RAYON_M)[0])

    def sol(x: float, y: float) -> float | None:
        for b, g in zip(boites, grilles):
            if b[0] <= x <= b[2] and b[1] <= y <= b[3]:
                return g.altitude(x, y)
        return None

    def coords_way(e) -> np.ndarray | None:
        pts = [(idx[("node", n)]["lon"], idx[("node", n)]["lat"]) for n in e["nodes"]
               if ("node", n) in idx]
        return geometrie.projeter(pts) if len(pts) >= 2 else None

    def morceaux(pts: np.ndarray) -> list[np.ndarray]:
        """Parties d'une polyligne proches de l'axe (un sommet de marge de chaque côté)."""
        ok = proches(pts)
        ok = ok | np.roll(ok, 1) & (np.arange(len(ok)) > 0) | np.roll(ok, -1) & (
            np.arange(len(ok)) < len(ok) - 1)
        resultat, debut = [], None
        for i, v in enumerate(list(ok) + [False]):
            if v and debut is None:
                debut = i
            elif not v and debut is not None:
                if i - debut >= 2:
                    resultat.append(pts[debut:i])
                debut = None
        return resultat

    def decoupe(poly: np.ndarray) -> list[np.ndarray]:
        sorties = []
        for b in boites:
            c = geo_outils.decouper_rectangle(poly, *b)
            if len(c) >= 3:
                sorties.append(c)
        return sorties

    def anneaux_relation(e) -> list[np.ndarray]:
        listes = [idx[("way", m["ref"])]["nodes"] for m in e["members"]
                  if m["type"] == "way" and m["role"] == "outer" and ("way", m["ref"]) in idx]
        res = []
        for ch in geo_outils.assembler_anneaux(listes):
            if ch[0] == ch[-1]:
                pts = [(idx[("node", n)]["lon"], idx[("node", n)]["lat"]) for n in ch
                       if ("node", n) in idx]
                if len(pts) > 3:
                    res.append(geometrie.projeter(pts))
        return res

    batiments, rues, verts, arbres, alignements, ponts_v, ferre, berges = ([] for _ in range(8))
    sur_eau = lambda poly: any(geo_outils.dans_polygone(poly, w).any() for w in eau)  # noqa: E731
    for (genre, ident), e in idx.items():
        t = e.get("tags", {})
        if genre == "node":
            if t.get("natural") == "tree":
                p = geometrie.projeter([(e["lon"], e["lat"])])
                if proches(p)[0]:
                    arbres += [round(float(p[0, 0] - origine[0]), 1),
                               round(float(p[0, 1] - origine[1]), 1),
                               _nombre(t.get("height"))]
            continue
        polys: list[np.ndarray] = []
        if genre == "way":
            pts = coords_way(e)
            if pts is None:
                continue
            ferme = e["nodes"][0] == e["nodes"][-1]
        else:
            if t.get("type") != "multipolygon":
                continue
            polys = anneaux_relation(e)
            if not polys:
                continue
            pts, ferme = polys[0], True
        if "building" in t and t.get("building") != "no" and ferme:
            for poly in polys or [pts]:
                if not proches(poly).any():
                    continue
                h, etages, estime, methode = hauteur_batiment(t)
                c = poly[:-1].mean(axis=0)
                b = {"id": f"{genre[0]}{ident}", "p": _plat(poly[:-1], origine), "h": h,
                     "et": etages, "he": estime, "hm": methode, "sol": sol(*c),
                     "type": t.get("building")}
                if _nombre(t.get("min_height")):
                    b["h_min"] = _nombre(t.get("min_height"))
                if t.get("name"):
                    b["nom"] = t["name"]
                if t.get("roof:shape"):
                    b["toit"] = t["roof:shape"]
                batiments.append(b)
            continue
        if genre == "way" and t.get("highway") in TYPES_RUES and t.get("area") != "yes":
            if t.get("tunnel") == "yes" or t.get("indoor") == "yes" or \
                    (_nombre(t.get("layer")) or 0) < 0 or (_nombre(t.get("level")) or 0) < 0:
                continue
            largeur = _nombre(t.get("width"))
            voies = _nombre(t.get("lanes"))
            estime = largeur is None
            if largeur is None:
                largeur = voies * 3.25 if voies else TYPES_RUES[t["highway"]]
            for m in morceaux(pts):
                r = {"id": ident, "type": t["highway"], "p": _plat(m, origine),
                     "l": round(largeur, 1), "le": estime}
                for cle, nom in (("name", "nom"), ("oneway", "sens_unique"), ("layer", "layer"),
                                 ("bridge", "pont"), ("lanes", "voies"), ("surface", "surface")):
                    if t.get(cle):
                        r[nom] = t[cle]
                if t.get("name", "").startswith(("Quai", "Port ")):
                    r["quai"] = True
                rues.append(r)
            continue
        if any(t.get(k) in v for k, v in VERTS.items()) and ferme:
            for poly in polys or [pts]:
                if proches(poly).any() or geo_outils.dans_polygone(pts_aer[::20], poly).any():
                    for c in decoupe(poly):
                        v = {"id": f"{genre[0]}{ident}",
                             "type": next(t[k] for k in VERTS if t.get(k) in VERTS[k]),
                             "p": _plat(c, origine)}
                        if t.get("name"):
                            v["nom"] = t["name"]
                        verts.append(v)
            continue
        if genre == "way" and t.get("natural") == "tree_row":
            for m in morceaux(pts):
                alignements.append({"id": ident, "p": _plat(m, origine)})
            continue
        if t.get("man_made") == "bridge" and ferme and proches(pts).any():
            pont = {"id": f"{genre[0]}{ident}", "nom": t.get("name"),
                    "structure": t.get("bridge:structure"), "p": _plat(pts[:-1], origine),
                    "sur_eau": bool(sur_eau(pts))}
            if t.get("wikidata"):
                pont["wikidata"] = t["wikidata"]
            if any(p["osm_way"] == ident for p in ponts):
                pont["porte_la_ligne_6"] = True
            ponts_v.append(pont)
            continue
        if genre == "way" and t.get("railway") in ("rail", "light_rail", "tram", "subway") \
                and t.get("tunnel") != "yes" and t.get("ref") != "6":
            for m in morceaux(pts):
                f = {"id": ident, "type": t["railway"], "p": _plat(m, origine)}
                for cle in ("name", "usage", "service", "bridge", "layer", "ref"):
                    if t.get(cle):
                        f[cle] = t[cle]
                ferre.append(f)
            continue
        if genre == "way" and (t.get("man_made") in ("embankment", "quay", "breakwater")
                               or t.get("barrier") == "retaining_wall"
                               or t.get("natural") == "coastline"):
            for m in morceaux(pts):
                berges.append({"id": ident, "type": t.get("man_made") or t.get("barrier")
                               or t.get("natural"), "p": _plat(m, origine)})

    eau_json = []
    for w in eau:
        for c in decoupe(w):
            eau_json.append({"nom": "La Seine" if len(w) > 200 else None, "p": _plat(c, origine)})
    eau_json = [e for e in eau_json if e["p"]]
    return {
        "id": "M6_environnement", "version": 1, "ligne": "M6",
        "repere": "identique à M6.json : est / nord en m depuis origine_lambert93 (Lambert-93), "
                  "altitudes en m au-dessus de altitude_reference_ngf_m (NGF-IGN69)",
        "origine_lambert93": list(origine), "altitude_reference_ngf_m": ref_ngf,
        "rayon_m": RAYON_M,
        "sources": ["OSM © les contributeurs d'OpenStreetMap (ODbL), API 0.6, tuiles m6_*",
                    "IGN RGE ALTI (Licence Ouverte Etalab 2.0) : grilles d'altitude du sol"],
        "date_extraction": None,
        "format": {
            "p": "liste plate [est0, nord0, est1, nord1, ...] (m, 0,1 m) ; polygones non "
                 "refermés (dernier sommet ≠ premier)",
            "batiments": "h = hauteur (m) ; et = étages OSM ; he = hauteur estimée ; hm = "
                         "source de h (height, etages : 3,1 m × étages + 1 m + 2,6 m × étages "
                         "de toit, defaut : valeur type selon building=*) ; sol = altitude du "
                         "sol au centroïde",
            "rues": "l = largeur de chaussée (m) ; le = largeur estimée (tag width absent : "
                    "lanes × 3,25 m ou valeur type selon highway=*) ; parties à moins de "
                    "rayon_m de l'axe",
            "arbres": "triplets [est, nord, hauteur_m ou null]",
            "terrain": "grilles : z[j * nx + i] = sol au point (est0 + i·pas, nord0 + j·pas)",
        },
        "zones": [{**z, "pk_debut": round(z["pk_debut"], 1), "pk_fin": round(z["pk_fin"], 1),
                   "emprise": [round(b[0] - origine[0], 1), round(b[1] - origine[1], 1),
                               round(b[2] - origine[0], 1), round(b[3] - origine[1], 1)]}
                  for z, b in zip(zones, boites)],
        "terrain": [g.json(origine) for g in grilles],
        "batiments": sorted(batiments, key=lambda b: b["id"]),
        "rues": sorted(rues, key=lambda r: r["id"]),
        "eau": eau_json,
        "berges": sorted(berges, key=lambda b: b["id"]),
        "espaces_verts": sorted(verts, key=lambda v: v["id"]),
        "arbres": arbres,
        "alignements_arbres": sorted(alignements, key=lambda a: a["id"]),
        "ponts": sorted(ponts_v, key=lambda p: p["id"]),
        "voies_ferrees": sorted(ferre, key=lambda f: f["id"]),
    }
