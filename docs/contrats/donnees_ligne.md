# Contrat : données d'une ligne (`data/lines/<ID>.json`)

Produit par le pipeline `tools/data_pipeline/` (agent Données). Lu par
`world/track/line_data.gd` (jeu). Encodage UTF-8, JSON.

## Conventions

- Unités : mètres, km/h, pour mille (‰).
- **PK** (point kilométrique) : distance en mètres le long de l'axe de la ligne.
  Pour la ligne 1 : PK 0 côté La Défense, PK croissant vers Château de Vincennes.
- **Sens 1** = PK croissant (vers Château de Vincennes). **Sens 2** = PK décroissant.
- Circulation **à droite** : en sens 1, la voie 1 est à droite de l'axe.
- Repère local : `est`, `nord` en mètres depuis `origine` (Lambert-93, EPSG:2154),
  `alt` = niveau du rail en mètres (référence locale arbitraire, 0 = surface moyenne).
- Toute valeur estimée (non tirée directement d'une source) porte `"estime": true`
  et une `"methode"` courte.

## Schéma

```json
{
  "id": "M1",
  "nom": "Ligne 1",
  "epoque": "2010",
  "version_donnees": 1,
  "sources": ["OSM ...", "IDFM GTFS ..."],
  "origine_lambert93": [652000.0, 6862000.0],
  "entraxe_voies_m": 3.3,
  "axe": {
    "pas_m": 5.0,
    "points": [[est, nord, alt], ...]
  },
  "stations": [
    {
      "id": "chateau_de_vincennes",
      "nom": "Château de Vincennes",
      "pk": 16540.0,
      "type_quai": "lateral",
      "cote_quai_sens1": "droite",
      "cote_quai_sens2": "droite",
      "longueur_quai_m": 90.0,
      "profondeur_m": 6.0,
      "terminus": true,
      "correspondances": ["RER A"],
      "style": "classique",
      "estime": {"profondeur_m": true, "type_quai": false}
    }
  ],
  "limites_vitesse": [
    {"pk_debut": 0.0, "pk_fin": 120.0, "kmh": 30, "raison": "terminus", "estime": true}
  ],
  "courbes": [
    {"pk_debut": 0.0, "pk_fin": 0.0, "rayon_m": 0.0, "sens": "gauche"}
  ],
  "profil": [
    {"pk_debut": 0.0, "pk_fin": 0.0, "pente_pour_mille": 0.0, "estime": true}
  ],
  "voies_extremites": [
    {"station": "chateau_de_vincennes", "type": "arriere_gare", "longueur_m": 300.0}
  ]
}
```

## Règles de validation (tests `tools/data_pipeline/test_*.py`)

- 25 stations pour la ligne 1, dans l'ordre des PK croissants.
- Longueur totale entre terminus : 16,6 km à ± 2 %.
- Interstations entre 300 m et 1 500 m.
- `limites_vitesse` couvre tout l'axe sans trou ni chevauchement, valeurs ≤ 70 km/h.
- Rayons de courbe ≥ 40 m. Pentes ≤ 40 ‰ en valeur absolue.
- `cote_quai_*` ∈ {"droite", "gauche"} ; `type_quai` ∈ {"lateral", "central"}.
- Points de l'axe espacés de `pas_m` (± 0,5 m), sans saut.
