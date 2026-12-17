# RanitaxOS v2 · Tokens de diseño Liquid Glass

Única fuente de verdad: `shell/theme/Theme.qml` (color, forma, tipo, espacio) y
`shell/theme/Motion.qml` (movimiento). El desenfoque real lo pinta Hyprland
(`hypr/glass.lua`) y las curvas de ventanas están en `hypr/animations.lua`.
Si cambias un valor aquí, cámbialo también allá: este documento solo lo describe.

Reglas:
- En los `.qml` nunca se escriben colores hexadecimales: siempre `Theme.*`.
- Todo texto usa `Txt`, no `Text`.
- Los espacios van en múltiplos de 4 px y las áreas clicables miden de 36 a 46 px de alto.
- Nada de `QtQuick.Shapes` ni de emojis como íconos.

## Color

| Token | Oscuro | Claro | Uso |
|---|---|---|---|
| `accentPurple` | `#8B5CF6` (el usuario puede elegir otro de `accents`) | igual | acento principal, estados activos |
| `accentCyan` | `#38BDF8` | igual | segundo color del degradado de acento |
| `glassBase` | `#0D0F1C` al 42 % | `#F5F7FC` al 75 % | vidrio de islas, dock y paneles |
| `glassElevated` | `#0D0F1C` al 52 % | blanco al 85 % | vidrio de modales y menús encima |
| `glassSmoke` | gris azulado al 26 % | blanco al 40 % | widgets del escritorio |
| `menuSmoke` | casi opaco al 95 % | casi opaco al 96 % | menús contextuales (legibles sobre todo) |
| `borderSpecular` | blanco al 45 % | blanco al 65 % | canto de luz de 1 px: lo que hace leer «cristal» |
| `textPrimary` | blanco al 95 % | `#0E101C` al 92 % | texto principal |
| `textSecondary` | blanco al 60 % | `#0E101C` al 60 % | descripciones, unidades, metadatos |
| `hoverTint` / `pressTint` | blanco al 8 % / 14 % | negro al 6 % / 10 % | fondo al pasar el mouse / al presionar |
| `success` / `warning` / `error` | `#10B981` / `#F59E0B` / `#EF4444` | igual | estados (carga Tranquila/Alta/Muy alta, peligro) |

`glassOpacity` (Personalizar › Apariencia) suma opacidad a todos los vidrios a la vez.

## Forma

| Token | Valor | Uso |
|---|---|---|
| `radiusXs` | 8 px | chips, ítems de menú |
| `radiusSm` | 10 px | carátulas chicas, miniaturas |
| `radiusMd` | 14 px | filas, botones cuadrados, tarjetas chicas |
| `radiusLg` | 20 px | tarjetas |
| `radiusFull` | 999 px | píldoras, islas, interruptores |

Radios concéntricos: un elemento dentro de otro usa `radio interior = radio exterior − margen`
(tarjeta de 20 px con 8 px de margen → botón de 12 px).

## Tipografía

| Token | Valor |
|---|---|
| `fontUi` | Inter: toda la interfaz |
| `fontMono` | JetBrains Mono: código y terminal |
| `titleSize` | 22 px, SemiBold |
| `bodySize` | 13 px, Regular / Medium en controles |
| `labelSize` | 11 px, etiquetas y metadatos |
| `monoSize` | 12 px |

- Las cifras que cambian (relojes, porcentajes, FPS, temporizadores) llevan `font.features: { "tnum": 1 }`, así no «saltan».
- La unidad va más chica y en `textSecondary` (`38` grande + `%` atenuado).

## Espacio y tamaños

| Token | Valor |
|---|---|
| `space1` / `space2` / `space3` / `space4` / `space6` | 4 / 8 / 12 / 16 / 24 px |
| `barHeight` / `barMargin` | 44 px de alto / 12 px del borde |
| `hitSize` | 36 px de área clicable mínima |
| `iconSize` | 18 px |
| `dockHeight` / `dockTile` / `dockGlyph` | 60 / 44 / 24 px |
| `dockHoverScale` / `dockHoverLift` | 1,18× / 4 px |
| `orbIsland` / `orbCapsule` / `orbPanel` | 28 / 44 / 48 px (orbe de Ribbit) |

## Movimiento (`Motion.qml`)

| Token | Valor | Uso |
|---|---|---|
| `fast` | 150 ms, OutCubic | hover, interruptores, cambios de estado |
| `ambient` | 320 ms, InOutQuad | aparecer y desaparecer paneles, colores |
| resorte | masa 1, rigidez 320, amortiguación 26 | elevación del dock, islas que crecen |

Curvas de Hyprland: `ranitax` (0.16, 1, 0.3, 1) para mover ventanas, `liquido`
(0.34, 1.32, 0.5, 1) para abrirlas con un leve rebote, `micro` (0.22, 1, 0.36, 1)
para cerrar y `ambient` para desvanecer.

## Vidrio (Hyprland)

Desenfoque de tamaño 8 con 3 pasadas (se ven unos 24 a 32 px), vibrancy 0,4 (los
colores del fondo brillan a través del vidrio) y noise 0,01 (grano que evita las
bandas en los degradados). Solo las capas con namespace `ranitax-bar`, `ranitax-dock`,
`ranitax-overlay` y `ranitax-widgets` reciben desenfoque, con `ignore_alpha = 0` para que siga
el borde redondeado.

En Modo Juego y en Modo Ligero se apagan el desenfoque, las sombras y las animaciones.
