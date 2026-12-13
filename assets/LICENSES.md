# Licencias de assets — Mundo Zero

Todos los assets visuales y sonoros de esta demo fueron **generados por código
en el propio proyecto** (modelos low-poly construidos con primitivas en
GDScript: `scripts/entities/humanoid_builder.gd`, `scripts/entities/enemy.gd`,
`scripts/world/world_builder.gd`). No se incluye ningún asset de terceros,
por lo que no hay restricciones de derechos de autor sobre el arte del juego.

## Nota sobre packs CC0 externos (no utilizados)

Durante el diseño se evaluaron packs gratuitos de dominio público (CC0):

- Quaternius — *Ultimate Animated Character Pack* (CC0)
- Kenney — *Nature Kit* / *Fantasy Town Kit* (CC0)

La descarga automática desde esta sesión no devolvió los ZIP (las URLs
públicas redirigen a páginas de descarga con JavaScript), por lo que **no se
descargaron ni se incluyen** en el proyecto. Si en el futuro querés usarlos,
descargalos desde sus sitios oficiales, verificá que incluyan su archivo de
licencia CC0, y registrá la fuente en este archivo antes de distribuir.

## Texturas PBR fotográficas (CC0 — Poly Haven)

Para el pase visual realista se descargaron texturas PBR **CC0 / dominio
público** de [Poly Haven](https://polyhaven.com) (difusas JPG 2K, normales
EXR 1K, roughness JPG 2K), guardadas en `res://assets/textures/`:

| Set local | Fuente Poly Haven |
|---|---|
| grass_a | aerial_grass_rock |
| grass_b | grass_ground |
| forest_floor | forest_floor |
| forest_leaves | forest_leaves_04 |
| rock | rock_08 |
| rock_wall | rock_wall_07 |
| mossy_rock | mossy_rock |
| snow | snow_02 |
| sand | coast_sand_02 |
| dirt_path | rocky_trail_02 |
| mud_leaves | brown_mud_leaves_01 |
| bark_willow | bark_willow |
| bark_brown | bark_brown_01 |
| bark_platanus | bark_platanus |
| bamboo_wall | bamboo_wall_02 |
| cobble | cobblestone_05 |
| worn_plaster | worn_mossy_plasterwall |
| wood | brown_planks_08 |
| linen | rough_linen |
| cotton | cotton_jersey |
| denim | denim_fabric |
| wool | poly_wool_herringbone |
| leather | brown_leather (solo normal+roughness; diffuse 404 en la CDN, se usa color sólido tintado) |

Poly Haven publica todo su contenido bajo licencia CC0 (dominio público):
sin atribución requerida y sin restricciones de uso comercial.

## Audio

La generación de audio con IA requiere plan Pro, así que esta demo no incluye
música ni efectos generados. El juego funciona en silencio; podés agregar
archivos propios en `res://assets/generated/` (o cualquier carpeta) y
reproducirlos con `AudioStreamPlayer3D` sin problemas de licencia si son tuyos
o de dominio público.
