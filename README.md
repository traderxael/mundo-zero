# 🌏 Mundo Zero — Isekai 3D en Tianheng

**Mundo Zero** es un RPG de acción isekai en 3D (tercera persona) construido en **Godot 4.7.2**.
Lin Xiao, un joven chino transportado a otro mundo, despierta con un **Sistema** holográfico:
niveles, XP, habilidades, misiones y títulos. Explora un continente abierto de **7 biomas**,
habla con 4 razas (humanos, elfos silvanos, enanos herreros y el clan kitsune), cosecha
materiales, construye estructuras tipo Fortnite y enfréntate al **Guardián Long**, un dragón
oriental legendario.

![Godot](https://img.shields.io/badge/Godot-4.7.2-blue) ![License](https://img.shields.io/badge/License-CC0%20assets-green)

## ✨ Características

- **Mundo abierto de 240 × 240 m** generado por código: Aldea de Bambú, Bosque Esmeralda,
  Montañas de Hierro, Lago Espiritual, Valle de Setas Luminosas, Desierto de Cristal y Caldera Volcánica.
- **7 biomas con terreno PBR real**: shader triplanar que mezcla 12 capas fotográficas CC0
  (pasto, bosque, roca, nieve, arena, volcánica con **lava emisiva**) por altura/pendiente/bioma.
- **Fotorrealismo Godot 4.7**: cielo físico Preetham, SDFGI, SSAO, niebla volumétrica,
  DOF fotográfico, glow y tonemapper ACES. ~9.000 briznas de pasto instanciado con viento.
- **El Sistema**: niveles 1→10, títulos evolutivos, stats, oro, inventario de pociones
  y **materiales de construcción** (madera/piedra), con ventana de estado (Tab).
- **6 habilidades**: Dash de Viento, Corte de Qi, Pasos de Bruma, Palma de Jade,
  Respiración de Dragón y Espada del Cielo.
- **Shooter tipo Fortnite**: blaster de qi automático (cargador 24, recarga con R),
  **ADS con mira y zoom** (RMB), headshots ×2, daño flotante y tracers.
- **Construcción tipo Fortnite**: cosechá madera/piedra pegando a árboles, rocas y plantas
  exóticas; modo build (X) con preview verde/roja — pared, rampa y suelo.
- **Plantas exóticas isekai**: setas gigantes luminosas, carnívoras que muerden,
  slimes saltarines, flores de cristal y frutos de maná.
- **Cadena de 7 misiones principales + 4 secundarias**, diálogos por raza y jefe final.

## 🎮 Controles

| Tecla | Acción |
|---|---|
| `WASD` + ratón | Moverse / cámara en tercera persona |
| `Click izq.` | Atacar con la espada · Disparar con el blaster (mantener = auto) |
| `F` | Cambiar espada ↔ blaster de qi |
| `Click der.` | Apuntar (ADS con zoom y precisión) |
| `R` | Recargar el blaster |
| `X` | Modo construcción |
| `1 / 2 / 3` (build) | Pared / Rampa / Suelo — click colocar, click der. desmontar |
| `Shift` | Dash de Viento · Sprint |
| `1–5` | Habilidades (Corte de Qi, Pasos de Bruma, Palma de Jade, Respiración de Dragón, Espada del Cielo) |
| `Shift + Click` | Pasos de Bruma (dash intangible) |
| `E` | Hablar / interactuar |
| `Q` / `R` (sin blaster) | Poción de vida / Poción de qi |
| `Tab` | Ventana del Sistema |
| `Espacio` | Saltar |
| `Esc` | Soltar el ratón |

## 🚀 Cómo jugar

1. Abrí el proyecto en **Godot 4.7.2+** (Forward+).
2. La escena principal es `scenes/main.tscn` (ya registrada en `project.godot`).
3. Pulsá **Play (F6/F5)**. Al entrar, hacé click en **“COMENZAR LA AVENTURA”** y seguí el
   pilar de luz hasta la Anciana Mei.

> Primera carga: las texturas PBR (≈190 MB) tardan unos segundos en importar.

## 🛠️ Estructura

```
scenes/main.tscn                 Escena principal (mundo + jugador + HUD)
scenes/player/player.gd          Lin Xiao: movimiento, cámara, combate, habilidades
scenes/player/blaster_system.gd  Blaster hitscan (ADS, recarga, headshots, tracers)
scenes/player/build_system.gd    Construcción (preview fantasma, piezas, coste)
scripts/world/world_builder.gd   Generación procedural de Tianheng (7 biomas)
scripts/world/materials_realistic.gd  Materiales PBR CC0 compartidos
scripts/entities/humanoid_real.gd     Personajes con proporciones reales y telas reales
scripts/entities/enemy.gd        Lobos, gólems, espíritus y el dragón Long
scripts/entities/exotic_flora.gd Plantas exóticas (setas, carnívoras, slimes, cactus)
scripts/autoload/game_system.gd  XP, niveles, stats, inventario y materiales
scripts/autoload/quest_manager.gd Misiones del Sistema
shaders/terrain.gdshader         Terreno triplanar PBR (12 capas + lava)
shaders/grass.gdshader           Pasto instanciado con viento
assets/textures/                 Texturas PBR CC0 (ver assets/LICENSES.md)
tests/test_systems.gd            Tests de XP/misiones/materiales
```

## 📜 Licencias

- **Código y arte procedural**: modelos y mundo generados por código en este repo.
- **Texturas fotográficas**: **CC0 / dominio público** de [Poly Haven](https://polyhaven.com)
  (detalle completo en [`assets/LICENSES.md`](assets/LICENSES.md)).

## 👤 Autor

Hecho con Godot 4.7.2 y Ziva.
