# AnuraOS v2 · Tokens de diseño Tonal Translúcido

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
| `accentPurple` | `#3B82F6`, Azul Zafiro (el usuario puede elegir otro de `accents`) | igual | acento principal, estados activos. El nombre es histórico |
| `accentCyan` | `#60A5FA` | igual | segundo tono del acento |
| `accentSolid` | el acento | el acento, 18 % más oscuro | llamadas a la acción con texto blanco |
| `surfaceLowest` | `#0F131B` al 68 % | `#EAF2FC` al 72 % | islas de la barra, dock, lateral de las ventanas |
| `surfaceBase` | `#171C26` al 76 % | `#F4F9FF` al 76 % | centro de control, menús, lanzador, widgets, OSD |
| `windowContent` | `#131822` al 88 % | `#F4F8FE` al 86 % | área de trabajo de Personalizar y Anura Store |
| `surfaceHigh` / `surfaceHighest` | blanco al 8 % / 14 % | blanco al 72 % / 88 % | tarjetas / al pasar el mouse |
| `menuSmoke` | `#171C26` al 94 % | `#F4F8FE` al 94 % | menús sin desenfoque detrás |
| `tonalContainer` / `inkOnTonal` | mezcla con el acento | mezcla con el acento | elemento activo y su texto |
| `textPrimary` / `textSecondary` | blanco al 95 % / 60 % | `#11151E` al 96 % / 62 % | texto principal / descripciones |
| `separator` / `dividerColor` | blanco al 16 % / 4 % | tinta al 14 % / 4 % | raya entre grupos / entre filas |
| `hoverTint` / `pressTint` | blanco al 14 % / 18 % | blanco al 88 % / tinta al 13 % | al pasar el mouse / al presionar |
| `success` / `warning` / `error` | `#10B981` / `#F59E0B` / `#EF4444` | igual | estados, en texto e íconos |
| `errorFill` | `#B3261E` | igual | relleno rojo con texto blanco encima |
| `modalVeil` | negro al 45 % | `#EAEFF7` al 55 % | velo detrás de una pregunta |
| `sunken(a)` | negro con esa opacidad | `surfaceHigh` | campos y huecos dentro de un panel |
| `bootBlack` / `bootBase` | `#0B0B10` / `#0B1220` | `#0B0B10` / `#CFE0F5` | arranque, antes de que haya fondo |

Las superficies llevan un 10 % del color medio del fondo (`wallTint`). `glassBase`, `glassElevated`, `glassSmoke` y
`cardFill` son nombres anteriores de las de arriba. `glassOpacity` (Personalizar › Estilos) las espesa a todas a la vez.
No hay bordes de 1 px adentro: `borderSpecular` e `innerBorder` son transparentes.

## Forma

| Token | Valor | Uso |
|---|---|---|
| `radiusXs` | 10 px | chips, ítems de menú |
| `radiusSm` | 14 px | carátulas chicas, miniaturas |
| `radiusMd` | 16 px | filas y tarjetas chicas |
| `radiusLg` | 22 px | tarjetas |
| `radiusXl` | 24 px | paneles |
| `radiusFull` | 999 px | píldoras, islas, interruptores |

Radios concéntricos: un elemento dentro de otro usa `radio interior = radio exterior − margen`
(tarjeta de 22 px con 8 px de margen → botón de 14 px).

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

| Token | ms | Uso |
|---|---|---|
| `shake` / `nudge` | 55 / 80 | vaivén de un «no» |
| `press` / `release` | 110 / 220 | hundirse al hacer clic / volver |
| `fast` | 160, OutQuint | hover, interruptores, cambios de estado |
| `ambient` | 300, OutQuart | aparecer y desaparecer paneles, colores |
| `settle` / `enter` | 420 / 500 | asentarse / entrar algo grande |
| `pulse` / `reveal` / `spin` | 700 / 900 / 1100 | latido de un aviso / cascada / vuelta de «cargando» |
| `breath` / `drift` / `orbit` | 1600 / 2400 / 11000 | respiración del logo / vaivén / órbita de íconos |
| `fusionBoot` / `fusionWave` / `setupIntro` | 1300 / 1250 / 1500 | Fusión Anura y bienvenida |
| resorte | masa 1, rigidez 360, amortiguación 29 | elevación del dock, islas que crecen |

Lo que se repite sin fin solo corre a la vista y fuera de Modo Juego (`running: visible && …`).

Curvas de Hyprland (`hypr/animations.lua`): `anura` (0.16, 1, 0.3, 1) para mover ventanas, `liquido`
(0.34, 1.18, 0.5, 1) para abrirlas con un leve rebote, `micro` (0.22, 1, 0.36, 1) para cerrar y `ambient` para desvanecer.

## Teclado y lector de pantalla

`KeyArea.qml` va dentro de todo lo que se pulsa sin ser un botón de la casa (`GlassButton`, `Switch` e `IslandButton`
ya lo traen): lo pone en el orden de Tab, dibuja el anillo de foco, responde a Enter y Espacio y le da nombre (`label`).

## Vidrio (Hyprland)

Desenfoque de tamaño 10 con 3 pasadas, vibrancy 0,45 y noise 0,01 (`hypr/glass.lua`). Solo lo reciben las capas
`anura-bar`, `anura-dock`, `anura-overlay` y `anura-widgets`, con `ignore_alpha = 0` para que siga el borde redondeado.

En Modo Juego y en Modo Ligero se apagan el desenfoque, las sombras y las animaciones.
