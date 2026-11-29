# Textures libres (CC0) utiles pour la ligne 6

Toutes les textures ci-dessous sont sous **licence CC0** (domaine public) : utilisables dans le jeu,
modifiables, sans attribution obligatoire (un remerciement discret dans la page Crédits reste
une bonne pratique). Liens vérifiés le 28-29/11/2026 via `api.polyhaven.com` et
`ambientcg.com/api/v2`. Les descriptions marquées « (vérifié) » ont été contrôlées visuellement ;
les autres sont déduites du nom et des mots-clés : **à vérifier avant usage**.

Conseils iPhone 13 : charger en 1K par défaut (remplacer `2k` par `1k` dans les URL Poly Haven,
`2K` par `1K` chez ambientCG), garder le 2K pour les surfaces vues de près (carrelage des quais,
pierre du pont de Bercy). Utiliser les cartes ARM combinées quand elles existent.

**Manques** : aucune texture CC0 d'**eau** animée n'existe sur ces deux sites (seulement de la glace et
des taches d'eau) ; la Seine doit être faite par shader (normal map d'ondes procédurale). Aucune
texture de **carreau biseauté parisien** exacte : partir de `long_white_tiles` ou `Tiles010`, puis
ajouter le biseau dans la normal map. Pas de **façade haussmannienne** complète : assembler pierre de
taille claire + ardoise + garde-corps modélisés.

## Poly Haven (CC0, https://polyhaven.com/license)

Chaque lien est un JPG 2K (2048×2048). Pour Godot 4, prendre la normal map **nor_gl** (convention OpenGL). « arm » = AO + Roughness + Metallic dans un seul fichier (R, G, B), pratique pour économiser la mémoire sur iPhone.

### Carrelage de station (piédroits, banquettes, couloirs)

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [long_white_tiles](https://polyhaven.com/a/long_white_tiles) | carreaux crème allongés posés verticalement (vérifié) : base possible pour le carrelage du métro, à tourner de 90° (pose horizontale à joints décalés), éclaircir et ajouter le biseau dans la normal map | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/long_white_tiles/long_white_tiles_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/long_white_tiles/long_white_tiles_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/long_white_tiles/long_white_tiles_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/long_white_tiles/long_white_tiles_arm_2k.jpg) |
| [square_tiled_wall](https://polyhaven.com/a/square_tiled_wall) | petite mosaïque en bandes alternées (vérifiée : peu fidèle ; utile seulement pour un local technique ou un couloir) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_tiled_wall/square_tiled_wall_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_tiled_wall/square_tiled_wall_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_tiled_wall/square_tiled_wall_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_tiled_wall/square_tiled_wall_arm_2k.jpg) |
| [interior_tiles](https://polyhaven.com/a/interior_tiles) | carrelage intérieur clair | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/interior_tiles/interior_tiles_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/interior_tiles/interior_tiles_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/interior_tiles/interior_tiles_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/interior_tiles/interior_tiles_arm_2k.jpg) |
| [dirty_tiles](https://polyhaven.com/a/dirty_tiles) | carrelage sali : coins, bas de piédroits, couloirs | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_tiles/dirty_tiles_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_tiles/dirty_tiles_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_tiles/dirty_tiles_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_tiles/dirty_tiles_arm_2k.jpg) |
| [worn_tile_floor](https://polyhaven.com/a/worn_tile_floor) | grands carreaux de sol très sales (vérifié) : recoins, couloirs abandonnés | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_tile_floor/worn_tile_floor_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_tile_floor/worn_tile_floor_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_tile_floor/worn_tile_floor_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_tile_floor/worn_tile_floor_arm_2k.jpg) |

### Sol des quais, béton, voûte enduite

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [concrete_floor_worn_001](https://polyhaven.com/a/concrete_floor_worn_001) | sol de quai usé (gris foncé) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/concrete_floor_worn_001/concrete_floor_worn_001_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/concrete_floor_worn_001/concrete_floor_worn_001_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/concrete_floor_worn_001/concrete_floor_worn_001_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/concrete_floor_worn_001/concrete_floor_worn_001_arm_2k.jpg) |
| [rough_concrete](https://polyhaven.com/a/rough_concrete) | béton brut : radier, piédroits de tunnel | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rough_concrete/rough_concrete_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rough_concrete/rough_concrete_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rough_concrete/rough_concrete_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rough_concrete/rough_concrete_arm_2k.jpg) |
| [painted_concrete](https://polyhaven.com/a/painted_concrete) | béton peint : voûte enduite et peinte en blanc (Picpus, Dugommier, Daumesnil) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_concrete/painted_concrete_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_concrete/painted_concrete_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_concrete/painted_concrete_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_concrete/painted_concrete_arm_2k.jpg) |
| [dirty_concrete](https://polyhaven.com/a/dirty_concrete) | béton sale : tunnel, sous le viaduc | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_concrete/dirty_concrete_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_concrete/dirty_concrete_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_concrete/dirty_concrete_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dirty_concrete/dirty_concrete_arm_2k.jpg) |
| [precast_concrete_wall](https://polyhaven.com/a/precast_concrete_wall) | parements béton : quais de Seine, murs de soutènement | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/precast_concrete_wall/precast_concrete_wall_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/precast_concrete_wall/precast_concrete_wall_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/precast_concrete_wall/precast_concrete_wall_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/precast_concrete_wall/precast_concrete_wall_arm_2k.jpg) |
| [anti_skid_tiles](https://polyhaven.com/a/anti_skid_tiles) | dalles antidérapantes : bande podotactile / bord de quai (à adapter) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/anti_skid_tiles/anti_skid_tiles_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/anti_skid_tiles/anti_skid_tiles_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/anti_skid_tiles/anti_skid_tiles_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/anti_skid_tiles/anti_skid_tiles_arm_2k.jpg) |
| [rubber_tiles](https://polyhaven.com/a/rubber_tiles) | dalles caoutchouc : bande d'éveil de vigilance | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rubber_tiles/rubber_tiles_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rubber_tiles/rubber_tiles_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rubber_tiles/rubber_tiles_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rubber_tiles/rubber_tiles_arm_2k.jpg) |

### Pierre de taille (pont de Bercy, piliers, façades haussmanniennes)

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [large_sandstone_blocks](https://polyhaven.com/a/large_sandstone_blocks) | grands blocs de pierre patinés, assez sombres (vérifié) : piles et parapets du pont de Bercy côté Seine (salissures, coulures) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks/large_sandstone_blocks_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks/large_sandstone_blocks_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks/large_sandstone_blocks_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks/large_sandstone_blocks_arm_2k.jpg) |
| [large_sandstone_blocks_01](https://polyhaven.com/a/large_sandstone_blocks_01) | variante blocs clairs | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks_01/large_sandstone_blocks_01_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks_01/large_sandstone_blocks_01_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks_01/large_sandstone_blocks_01_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/large_sandstone_blocks_01/large_sandstone_blocks_01_arm_2k.jpg) |
| [white_sandstone_blocks_02](https://polyhaven.com/a/white_sandstone_blocks_02) | petits blocs blancs irréguliers (vérifié) : soubassements, murs anciens ; pour les façades haussmanniennes, préférer de grands blocs clairs | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_blocks_02/white_sandstone_blocks_02_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_blocks_02/white_sandstone_blocks_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_blocks_02/white_sandstone_blocks_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_blocks_02/white_sandstone_blocks_02_arm_2k.jpg) |
| [white_sandstone_bricks](https://polyhaven.com/a/white_sandstone_bricks) | petits blocs blancs : soubassements | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_bricks/white_sandstone_bricks_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_bricks/white_sandstone_bricks_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_bricks/white_sandstone_bricks_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_sandstone_bricks/white_sandstone_bricks_arm_2k.jpg) |
| [stone_block_wall](https://polyhaven.com/a/stone_block_wall) | mur de pierre : quais de la Seine | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_block_wall/stone_block_wall_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_block_wall/stone_block_wall_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_block_wall/stone_block_wall_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_block_wall/stone_block_wall_arm_2k.jpg) |
| [stone_wall](https://polyhaven.com/a/stone_wall) | mur de moellons : murs de la tranchée de Bel-Air | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_wall/stone_wall_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_wall/stone_wall_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_wall/stone_wall_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/stone_wall/stone_wall_arm_2k.jpg) |

### Brique (murs extérieurs des stations aériennes, piliers)

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [patterned_brick_wall_03](https://polyhaven.com/a/patterned_brick_wall_03) | mosaïque claire en losanges sur fond sombre (vérifiée) : point de départ pour les motifs géométriques en brique des murs extérieurs des stations aériennes (recolorer brique rouge / brique claire) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/patterned_brick_wall_03/patterned_brick_wall_03_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/patterned_brick_wall_03/patterned_brick_wall_03_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/patterned_brick_wall_03/patterned_brick_wall_03_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/patterned_brick_wall_03/patterned_brick_wall_03_arm_2k.jpg) |
| [red_bricks_02](https://polyhaven.com/a/red_bricks_02) | brique rouge simple | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/red_bricks_02/red_bricks_02_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/red_bricks_02/red_bricks_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/red_bricks_02/red_bricks_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/red_bricks_02/red_bricks_02_arm_2k.jpg) |
| [brick_wall_001](https://polyhaven.com/a/brick_wall_001) | brique beige/rouge mêlée | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/brick_wall_001/brick_wall_001_diffuse_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/brick_wall_001/brick_wall_001_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/brick_wall_001/brick_wall_001_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/brick_wall_001/brick_wall_001_arm_2k.jpg) |

### Métal, rouille, peinture (viaduc Vincent-Auriol, garde-corps, rails)

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [rusty_metal_02](https://polyhaven.com/a/rusty_metal_02) | rouille : rails, pistes, tôles sous le tablier | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_metal_02/rusty_metal_02_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_metal_02/rusty_metal_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_metal_02/rusty_metal_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_metal_02/rusty_metal_02_arm_2k.jpg) |
| [rusty_painted_metal](https://polyhaven.com/a/rusty_painted_metal) | peinture rouge très rouillée, coulures (vérifié) : à n'utiliser qu'en masque d'usure ; les poutres du viaduc sont peintes et entretenues | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_painted_metal/rusty_painted_metal_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_painted_metal/rusty_painted_metal_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_painted_metal/rusty_painted_metal_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/rusty_painted_metal/rusty_painted_metal_arm_2k.jpg) |
| [green_metal_rust](https://polyhaven.com/a/green_metal_rust) | métal vert rouillé | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/green_metal_rust/green_metal_rust_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/green_metal_rust/green_metal_rust_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/green_metal_rust/green_metal_rust_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/green_metal_rust/green_metal_rust_arm_2k.jpg) |
| [metal_plate](https://polyhaven.com/a/metal_plate) | tôle d'acier : pistes de roulement, couvre-joints | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_plate/metal_plate_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_plate/metal_plate_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_plate/metal_plate_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_plate/metal_plate_arm_2k.jpg) |
| [metal_grate_rusty](https://polyhaven.com/a/metal_grate_rusty) | caillebotis rouillé : passerelles de service | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_grate_rusty/metal_grate_rusty_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_grate_rusty/metal_grate_rusty_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_grate_rusty/metal_grate_rusty_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/metal_grate_rusty/metal_grate_rusty_arm_2k.jpg) |
| [painted_metal_shutter](https://polyhaven.com/a/painted_metal_shutter) | rideau métallique peint : locaux techniques, commerces | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_metal_shutter/painted_metal_shutter_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_metal_shutter/painted_metal_shutter_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_metal_shutter/painted_metal_shutter_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/painted_metal_shutter/painted_metal_shutter_arm_2k.jpg) |

### Rue, chaussée, pavés, trottoirs

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [cobblestone_floor_01](https://polyhaven.com/a/cobblestone_floor_01) | pavés parisiens (bordures, contre-allées) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/cobblestone_floor_01/cobblestone_floor_01_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/cobblestone_floor_01/cobblestone_floor_01_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/cobblestone_floor_01/cobblestone_floor_01_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/cobblestone_floor_01/cobblestone_floor_01_arm_2k.jpg) |
| [square_cobblestone](https://polyhaven.com/a/square_cobblestone) | pavés carrés | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_cobblestone/square_cobblestone_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_cobblestone/square_cobblestone_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_cobblestone/square_cobblestone_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/square_cobblestone/square_cobblestone_arm_2k.jpg) |
| [granite_tile](https://polyhaven.com/a/granite_tile) | dalles granit : bordures de trottoir | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/granite_tile/granite_tile_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/granite_tile/granite_tile_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/granite_tile/granite_tile_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/granite_tile/granite_tile_arm_2k.jpg) |
| [pavement_02](https://polyhaven.com/a/pavement_02) | trottoir | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/pavement_02/pavement_02_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/pavement_02/pavement_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/pavement_02/pavement_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/pavement_02/pavement_02_arm_2k.jpg) |
| [asphalt_02](https://polyhaven.com/a/asphalt_02) | chaussée | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/asphalt_02/asphalt_02_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/asphalt_02/asphalt_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/asphalt_02/asphalt_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/asphalt_02/asphalt_02_arm_2k.jpg) |
| [worn_asphalt](https://polyhaven.com/a/worn_asphalt) | chaussée usée (boulevards) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_asphalt/worn_asphalt_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_asphalt/worn_asphalt_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_asphalt/worn_asphalt_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/worn_asphalt/worn_asphalt_arm_2k.jpg) |

### Façades, toits, divers

| Texture | Usage prévu | Albedo 2K | Normal GL 2K | Rough 2K | ARM 2K |
|---|---|---|---|---|---|
| [beige_wall_001](https://polyhaven.com/a/beige_wall_001) | enduit beige : façades d'immeubles | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/beige_wall_001/beige_wall_001_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/beige_wall_001/beige_wall_001_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/beige_wall_001/beige_wall_001_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/beige_wall_001/beige_wall_001_arm_2k.jpg) |
| [white_stucco](https://polyhaven.com/a/white_stucco) | enduit blanc : façades 1970-1980 (Picpus, Bercy) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_stucco/white_stucco_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_stucco/white_stucco_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_stucco/white_stucco_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/white_stucco/white_stucco_arm_2k.jpg) |
| [plastered_wall](https://polyhaven.com/a/plastered_wall) | enduit | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/plastered_wall/plastered_wall_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/plastered_wall/plastered_wall_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/plastered_wall/plastered_wall_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/plastered_wall/plastered_wall_arm_2k.jpg) |
| [grey_roof_tiles](https://polyhaven.com/a/grey_roof_tiles) | toiture | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/grey_roof_tiles/grey_roof_tiles_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/grey_roof_tiles/grey_roof_tiles_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/grey_roof_tiles/grey_roof_tiles_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/grey_roof_tiles/grey_roof_tiles_arm_2k.jpg) |
| [roof_slates_02](https://polyhaven.com/a/roof_slates_02) | ardoise : toits mansardés haussmanniens | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/roof_slates_02/roof_slates_02_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/roof_slates_02/roof_slates_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/roof_slates_02/roof_slates_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/roof_slates_02/roof_slates_02_arm_2k.jpg) |
| [gravel](https://polyhaven.com/a/gravel) | ballast (voies de la ligne 6 posées sur ballast aux stations aériennes) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel/gravel_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel/gravel_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel/gravel_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel/gravel_arm_2k.jpg) |
| [gravel_road](https://polyhaven.com/a/gravel_road) | gravier/ballast sale | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel_road/gravel_road_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel_road/gravel_road_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel_road/gravel_road_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/gravel_road/gravel_road_arm_2k.jpg) |
| [leafy_grass](https://polyhaven.com/a/leafy_grass) | pelouse : talus de la tranchée, parc de Bercy | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/leafy_grass/leafy_grass_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/leafy_grass/leafy_grass_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/leafy_grass/leafy_grass_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/leafy_grass/leafy_grass_arm_2k.jpg) |
| [sparse_grass](https://polyhaven.com/a/sparse_grass) | herbe clairsemée entre les voies | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/sparse_grass/sparse_grass_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/sparse_grass/sparse_grass_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/sparse_grass/sparse_grass_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/sparse_grass/sparse_grass_arm_2k.jpg) |
| [forest_leaves_02](https://polyhaven.com/a/forest_leaves_02) | feuilles mortes : sous les platanes des boulevards | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/forest_leaves_02/forest_leaves_02_diffuse_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/forest_leaves_02/forest_leaves_02_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/forest_leaves_02/forest_leaves_02_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/forest_leaves_02/forest_leaves_02_arm_2k.jpg) |
| [wood_floor_worn](https://polyhaven.com/a/wood_floor_worn) | bois usé : bancs à lattes (Bercy, Nationale) | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/wood_floor_worn/wood_floor_worn_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/wood_floor_worn/wood_floor_worn_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/wood_floor_worn/wood_floor_worn_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/wood_floor_worn/wood_floor_worn_arm_2k.jpg) |
| [weathered_plank_siding](https://polyhaven.com/a/weathered_plank_siding) | planches | [diff](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/weathered_plank_siding/weathered_plank_siding_diff_2k.jpg) | [nor_gl](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/weathered_plank_siding/weathered_plank_siding_nor_gl_2k.jpg) | [rough](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/weathered_plank_siding/weathered_plank_siding_rough_2k.jpg) | [arm](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/weathered_plank_siding/weathered_plank_siding_arm_2k.jpg) |


## ambientCG (CC0, https://docs.ambientcg.com/license/)

Chaque lien télécharge un ZIP « 2K-JPG » (Color, NormalGL, Roughness, AO, Displacement). Prendre **NormalGL** pour Godot. Remplacer `2K` par `1K` dans l'URL pour la version légère iPhone.

### Carrelage

| Matériau | Usage prévu | Téléchargement 2K |
|---|---|---|
| [Tiles036](https://ambientcg.com/view?id=Tiles036) | carreaux de type métro (subway) clairs, lisses | https://ambientcg.com/get?file=Tiles036_2K-JPG.zip |
| [Tiles010](https://ambientcg.com/view?id=Tiles010) | carreaux métro blancs muraux | https://ambientcg.com/get?file=Tiles010_2K-JPG.zip |
| [Tiles008](https://ambientcg.com/view?id=Tiles008) | variante carreaux métro blancs | https://ambientcg.com/get?file=Tiles008_2K-JPG.zip |
| [Tiles107](https://ambientcg.com/view?id=Tiles107) | carreaux blancs | https://ambientcg.com/get?file=Tiles107_2K-JPG.zip |
| [Tiles133A](https://ambientcg.com/view?id=Tiles133A) | carreaux blancs neufs | https://ambientcg.com/get?file=Tiles133A_2K-JPG.zip |
| [Tiles133D](https://ambientcg.com/view?id=Tiles133D) | carreaux blancs sales/abîmés : tunnels, couloirs | https://ambientcg.com/get?file=Tiles133D_2K-JPG.zip |
| [Tiles134A](https://ambientcg.com/view?id=Tiles134A) | carreaux métro bleus : tympans de Place d'Italie (à vérifier) | https://ambientcg.com/get?file=Tiles134A_2K-JPG.zip |
| [Tiles143](https://ambientcg.com/view?id=Tiles143) | dalles calcaire beige : bordures de quai, sols de couloir | https://ambientcg.com/get?file=Tiles143_2K-JPG.zip |

### Béton et enduit

| Matériau | Usage prévu | Téléchargement 2K |
|---|---|---|
| [Concrete034](https://ambientcg.com/view?id=Concrete034) | béton/enduit gris clair lisse : voûte peinte | https://ambientcg.com/get?file=Concrete034_2K-JPG.zip |
| [Concrete046](https://ambientcg.com/view?id=Concrete046) | béton blanc-gris lisse | https://ambientcg.com/get?file=Concrete046_2K-JPG.zip |
| [Concrete036](https://ambientcg.com/view?id=Concrete036) | béton ancien sombre : tunnel | https://ambientcg.com/get?file=Concrete036_2K-JPG.zip |
| [Concrete044D](https://ambientcg.com/view?id=Concrete044D) | béton abîmé | https://ambientcg.com/get?file=Concrete044D_2K-JPG.zip |
| [PaintedPlaster006](https://ambientcg.com/view?id=PaintedPlaster006) | enduit peint abîmé : façades, voûte tachée | https://ambientcg.com/get?file=PaintedPlaster006_2K-JPG.zip |

### Pierre et brique

| Matériau | Usage prévu | Téléchargement 2K |
|---|---|---|
| [Bricks099](https://ambientcg.com/view?id=Bricks099) | pierre beige appareillée : piles du pont, façades | https://ambientcg.com/get?file=Bricks099_2K-JPG.zip |
| [Bricks100](https://ambientcg.com/view?id=Bricks100) | pierre beige ancienne | https://ambientcg.com/get?file=Bricks100_2K-JPG.zip |
| [Bricks085](https://ambientcg.com/view?id=Bricks085) | brique rouge industrielle : murs des stations aériennes | https://ambientcg.com/get?file=Bricks085_2K-JPG.zip |
| [Bricks090](https://ambientcg.com/view?id=Bricks090) | brique orange/rouge sale | https://ambientcg.com/get?file=Bricks090_2K-JPG.zip |
| [Bricks105](https://ambientcg.com/view?id=Bricks105) | brique beige urbaine | https://ambientcg.com/get?file=Bricks105_2K-JPG.zip |

### Métal et rouille

| Matériau | Usage prévu | Téléchargement 2K |
|---|---|---|
| [Metal021](https://ambientcg.com/view?id=Metal021) | acier ancien avec coulures de rouille : poutres du viaduc | https://ambientcg.com/get?file=Metal021_2K-JPG.zip |
| [Metal041B](https://ambientcg.com/view?id=Metal041B) | fer rouillé | https://ambientcg.com/get?file=Metal041B_2K-JPG.zip |
| [Rust009](https://ambientcg.com/view?id=Rust009) | rouille | https://ambientcg.com/get?file=Rust009_2K-JPG.zip |
| [MetalPlates013](https://ambientcg.com/view?id=MetalPlates013) | tôles rivées rouillées : tablier | https://ambientcg.com/get?file=MetalPlates013_2K-JPG.zip |
| [PaintedMetal006](https://ambientcg.com/view?id=PaintedMetal006) | métal peint vert avec rouille : charpentes, garde-corps | https://ambientcg.com/get?file=PaintedMetal006_2K-JPG.zip |
| [PaintedMetal012](https://ambientcg.com/view?id=PaintedMetal012) | métal peint blanc rouillé : colonnes et marquises de Bel-Air | https://ambientcg.com/get?file=PaintedMetal012_2K-JPG.zip |
| [DiamondPlate008A](https://ambientcg.com/view?id=DiamondPlate008A) | tôle larmée : trappes, passerelles | https://ambientcg.com/get?file=DiamondPlate008A_2K-JPG.zip |
| [Metal028](https://ambientcg.com/view?id=Metal028) | métal peint noir (poudre) : mobilier | https://ambientcg.com/get?file=Metal028_2K-JPG.zip |

### Rue et sol

| Matériau | Usage prévu | Téléchargement 2K |
|---|---|---|
| [PavingStones142](https://ambientcg.com/view?id=PavingStones142) | pavés gris de ville | https://ambientcg.com/get?file=PavingStones142_2K-JPG.zip |
| [PavingStones136](https://ambientcg.com/view?id=PavingStones136) | dalles de trottoir modernes | https://ambientcg.com/get?file=PavingStones136_2K-JPG.zip |
| [PavingStones070](https://ambientcg.com/view?id=PavingStones070) | vieux pavés | https://ambientcg.com/get?file=PavingStones070_2K-JPG.zip |
| [Asphalt031](https://ambientcg.com/view?id=Asphalt031) | asphalte clair de trottoir | https://ambientcg.com/get?file=Asphalt031_2K-JPG.zip |
| [Road008A](https://ambientcg.com/view?id=Road008A) | chaussée | https://ambientcg.com/get?file=Road008A_2K-JPG.zip |
| [Asphalt025C](https://ambientcg.com/view?id=Asphalt025C) | asphalte mouillé (pluie) | https://ambientcg.com/get?file=Asphalt025C_2K-JPG.zip |
| [Gravel022](https://ambientcg.com/view?id=Gravel022) | gravier/ballast gris | https://ambientcg.com/get?file=Gravel022_2K-JPG.zip |
| [Gravel040](https://ambientcg.com/view?id=Gravel040) | ballast | https://ambientcg.com/get?file=Gravel040_2K-JPG.zip |
| [SurfaceImperfections011](https://ambientcg.com/view?id=SurfaceImperfections011) | taches d'eau (overlay pluie, vitres de verrière) | https://ambientcg.com/get?file=SurfaceImperfections011_2K-JPG.zip |

### Toits

| Matériau | Usage prévu | Téléchargement 2K |
|---|---|---|
| [RoofingTiles001](https://ambientcg.com/view?id=RoofingTiles001) | ardoise de ville : toits mansardés haussmanniens | https://ambientcg.com/get?file=RoofingTiles001_2K-JPG.zip |
| [RoofingTiles003](https://ambientcg.com/view?id=RoofingTiles003) | ardoise carrée | https://ambientcg.com/get?file=RoofingTiles003_2K-JPG.zip |

