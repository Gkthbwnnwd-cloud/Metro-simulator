# Contrat : rendu (matériaux, éclairage, textures, qualité)

Agent **Rendu**. Dossiers : `world/environment/`, `assets/textures/`, `tools/textures/`.
Consommateurs : agent **Environnement 3D** (géométrie) et le chef de projet (`game/main.gd`).

## Principes

- Rendu **Compatibilité** (WebGL 2 sur iPhone 13, Safari). La 3D est rendue dans la fenêtre
  principale, **en pleine résolution** (`allow_hidpi`), sans vue intermédiaire.
- Un **shader commun** `world/environment/monde.gdshader` (non éclairé par Godot : l'éclairage
  est calculé dans le shader), un seul `ShaderMaterial` partagé par tous les morceaux.
- **Textures réelles** générées par code (Python, CC0, `tools/textures/generer_textures.py`) :
  PNG répétables, avec **mipmaps** et filtrage **anisotrope** (`filter_linear_mipmap_anisotropic`,
  `repeat_enable`), cartes de normales pour la maçonnerie et le carrelage.

## Attributs des sommets (inchangés dans leur forme, sens précisé)

| Attribut | Sens |
|---|---|
| `COLOR.rgb` | teinte multipliée à la texture (blanc = texture seule) ; couleur d'émission si émissif |
| `COLOR.a` | **matériau** (voir tableau) |
| `UV` | coordonnées en **mètres** (u le long de la voie, v autour du profil) |
| `UV2.x` | ambiance de zone : 0 = tunnel noir, 1 = station éclairée (valeurs intermédiaires aux abords) |
| `UV2.y` | force d'émission (0 = aucune ; > 1 pour les lampes et feux) |

Matériaux (`COLOR.a`) — constantes dans `world/geometrie/maillage.gd` :

| Valeur | Nom | Usage |
|---|---|---|
| 0.0 | `UNI` | peinture, plastique, objets simples (teinte seule) |
| 0.125 | `MACONNERIE` | voûte et piédroits du tunnel (pierre / béton gris, suie, humidité) |
| 0.25 | `CARRELAGE` | carrelage blanc biseauté des stations |
| 0.375 | `BETON` | sol de voie, radier, banquettes |
| 0.5 | `ACIER` | rails de sécurité, barres de guidage, chemins de câbles |
| 0.625 | `BOIS` | traverses |
| 0.75 | `DALLES` | sol des quais |
| 0.875 | `PISTE` | pistes de roulement des pneus |
| 1.0 | `EMISSIF` | lampes, feux de signaux, bandes lumineuses (pas de brouillard fort) |

## Éclairage (dans le shader)

- Tunnel **sombre** : ambiance ≈ 0,015 × `luminosite_tunnel` ; le fond est noir.
- **Phares** : deux projecteurs (uniformes globaux `metro_phare_g/d`, `metro_phare_dir`,
  `metro_phare_puissance`), cône d'environ 25°, portée utile 60 à 100 m, puis le noir.
- **Lampes de tunnel** : tableau uniforme `lampes` (8 positions les plus proches, mis à jour par
  `Monde` à chaque image), petites flaques de lumière chaude sur les parois.
- **Stations** : ambiance forte (`UV2.x` ≈ 1), reflets légers (spéculaire) sur le sol et le
  carrelage. Vue depuis le tunnel noir, la station apparaît comme un **point de lumière blanche**
  au loin : le brouillard atténue beaucoup moins les surfaces très lumineuses.
- **Brouillard** calculé dans le shader (poussière légère, couleur presque noire).
- **Exposition des stations** (déc. 2026, agent Nation) : constantes `LUM_STATION` (0,62),
  `HEMI_BAS`/`HEMI_HAUT`, `K_REFLET_STATION`, `EPAULE` dans `monde.gdshader` ; le test
  `tests/unit/test_eclairage_exposition.gd` les relit et vérifie toutes les stations
  souterraines (piédroits et voûte < 0,6 linéaire, lampes < 1,6). Les phares sont atténués de
  75 % en pleine station.
- **Adaptation de l'œil** : uniforme de matériau `exposition` (multiplie la couleur finale),
  réglé par `EclairageMonde.adapter_exposition(zone, delta)` (appelé par `Monde.mettre_a_jour`) :
  1,18 dans le tunnel, 1 en station et à l'air libre, réponse 0,8 s vers la lumière, 2,5 s vers le noir.

## API (`world/environment/eclairage.gd`, `class_name EclairageMonde`)

```gdscript
static func materiau() -> ShaderMaterial          # matériau partagé
static func regler(param: String, valeur) -> void  # uniformes globaux
static func regler_lampes(positions: PackedVector3Array) -> void
static func creer_environnement(qualite: String) -> Environment
```

## Qualité graphique (`world/environment/qualite.gd`, `class_name QualiteGraphique`)

Niveaux `economie`, `normal`, `beau`, `auto` (défaut). Appliqué à la fenêtre principale :

| Niveau | Résolution 3D | MSAA | Distance chargée | Halo |
|---|---|---|---|---|
| beau | 100 % | 4× | 400 m | oui |
| normal | 100 % | 2× | 350 m | oui |
| reduit (auto) | 100 % | 2× | 300 m | oui |
| economie | 80 % | aucun | 250 m | non |

`auto` démarre en `normal`, passe en `economie` si moins de 28 images/s pendant 5 s, en `beau`
si plus de 55 images/s pendant 10 s. On baisse la distance avant la résolution.

```gdscript
func appliquer(niveau: String, viewport: Viewport, monde: Monde) -> void
func surveiller(delta: float) -> void   # mode auto
```
