# Contrat : le monde 3D (tunnels, stations, rame vue de la cabine)

Agent Environnement 3D. Dossiers : `world/` (sauf `world/track/line_data.gd`, fourni),
`trains/`, `assets/textures/`.

## Contraintes

- Rendu **Compatibilité** (web, WebGL 2 sur iPhone) : pas de SSR, SSAO, SDFGI,
  brouillard volumétrique. Brouillard de profondeur et glow autorisés.
- Géométrie **générée par code** (`ArrayMesh` / `SurfaceTool`) à partir de `LineData`
  et `Trajet`. Pas de modèle importé.
- Éclairage : un shader commun `world/environment/monde.gdshader` (éclairage simulé :
  lumière ambiante par zone + phares de la rame via uniformes globaux + parties
  émissives). Peu ou pas de `Light3D` (coût et limites sur mobile).
- Performance visée : 60 images/s sur iPhone 13 dans Safari. Morceaux de 50 m,
  seulement ±400 m chargés autour du train, construits sur plusieurs images.
- **Accessibilité (charte)** : bord de quai = bande lumineuse épaisse ; repère d'arrêt =
  grand panneau lumineux bien visible ; nom de la station en très grand sur les murs ;
  le tunnel est sombre mais jamais noir (`luminosite_tunnel`).

## Interface `world/monde.gd` (`class_name Monde`, `extends Node3D`)

```gdscript
func construire(trajet: Trajet) -> void          # trajet.ligne : LineData
func mettre_a_jour(r_tete: float, delta: float, etat: Dictionary) -> void
# etat : vitesse_ms, portes_etat (Portes.Etat), portes_cote ("droite"/"gauche"), phares_forts (bool)
func regler(reglages: Dictionary) -> void        # luminosite_tunnel, puissance_phares, economie_batterie, secousses_camera
func camera_cabine() -> Camera3D
func zone(r_tete: float) -> String               # "tunnel" ou "station"
func definir_distance(m: float) -> void          # distance de chargement (qualité graphique)
func positions_lampes() -> PackedVector3Array    # lampes de tunnel (éclairage)
func signaux() -> Array                          # signaux posés (logique : étape 2)
```

La rame du joueur suit `trajet.transform(r)` : la tête est à `r_tete`, la caméra à la
place du conducteur (≈ 1,9 m au-dessus du rail, 1 m derrière la tête, à gauche de l'axe
de la rame comme une vraie cabine MP89). Légères oscillations de caisse selon la vitesse
et les courbes (désactivables : `secousses_camera`).

## Ce qui est attendu pour le prototype 1A

- Tunnel maçonné à deux voies (voûte), pistes de roulement + rails de sécurité + barres
  de guidage latérales (alimentation) pour le roulement sur pneus, chemins de câbles,
  lampes de tunnel régulières, niches de sécurité, panneaux de PK.
- Stations « classiques » : voûte elliptique, carrelage blanc biseauté (shader),
  quais latéraux ou central selon les données, bande lumineuse de bord de quai,
  repère d'arrêt lumineux, nom de station (police Atkinson Hyperlegible), bancs et
  sièges simples, éclairage fort.
- Terminus : fin de voie au-delà de l'arrière-gare avec heurtoir lumineux.
- Intérieur de cabine minimal : bas du pare-brise, montants, pupitre sombre.
