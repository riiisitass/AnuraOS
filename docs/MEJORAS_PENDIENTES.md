# Mejoras pendientes de las 200 ideas (AnuraOS v2)

Revisión del 18 de diciembre de 2026 (commits `954f19d` y `7756b35`). Se revisó cada pendiente una por una:

- Aplicadas en esta revisión: 37, más 2 a medias.
- Ya existían: 29.
- Descartadas por no ser viables: 17 (el motivo va al lado).
- Siguen pendientes: 14, y 10 necesitan hardware real.

Actualización del 18 de diciembre de 2026 (identidad AnuraOS): se probaron en la VM, con clics reales, el modo avión, «Micrófono sin ruido», el DNS, el límite de carga, MangoHud y gamescope desde el lanzador, la papelera del dock y los Grupos. Se cerraron B7, B16, B17, B21 y B30 (ver cada una).

Actualización del 24 de diciembre de 2026: se comparó cada pendiente con el código. Ocho ya estaban hechas (106, 107, 112, 126, 131, 150, 171 y B91), B38 está a medias y quedan 10 abiertas. Lo que dice «falta probarlo» nunca se vio en un equipo real.

Leyenda:
- `[x]` aplicada o ya existía, `[~]` a medias, `[-]` descartada, `[ ]` pendiente.
- **[VM]**: se puede hacer y probar en la VM.
- **[HW]**: necesita hardware real (batería, GPU dedicada, sensores, otro monitor, ratón especial).
- **[GRANDE]**: es una pantalla nueva o un rediseño grande.

---

## Parte A: rendimiento

### Kernel y CPU
- [x] 102. `preempt=full` o `preempt=lazy` según el kernel. **[VM]** → **ya existía**: el kernel de CachyOS ya trae PREEMPT completo
- [-] 103. `tsc=reliable` y `clocksource=tsc` en hardware moderno. **[HW]** → **descartada**: forzar el TSC puede colgar equipos con un TSC inestable
- [x] 104. Perfil opcional «Rendimiento extremo» sin mitigaciones, con aviso en Personalizar. **[VM]** → **aplicada**: `ribbit mitigaciones on|off` y «Rendimiento extremo» en Modos, con doble confirmación
- [x] 105. EPP dinámico: `balance_performance` en el escritorio y `performance` al jugar. **[HW]** → **aplicada**: el Modo Juego pasa a «Rendimiento» al entrar y vuelve al perfil anterior al salir (no con batería)
- [x] 106. Desactivar los C-states profundos solo en Modo Juego. **[HW]** → **hecho**: `anura-latencia.service` lo hace en Modo Juego y con cargador. Falta medirlo en hardware
- [x] 107. Afinidad automática del juego al CCD con 3D V-Cache (Ryzen X3D). **[HW]** → **hecho**: `anura-x3d.service` en Modo Juego. Falta medirlo en un X3D de dos CCD
- [x] 108. Presión del sistema (PSI) de CPU, RAM y disco en el panel de Rendimiento. **[VM]** → **aplicada**: tres indicadores de PSI en el panel de Rendimiento
- [x] 109. `kernel.sched_autogroup_enabled = 0` con `scx_lavd`. **[VM]** → **aplicada**: en `90-anura-rendimiento.conf`

### Memoria y almacenamiento
- [x] 112. Subvolúmenes Btrfs `@cache` y `@steam` con `nodatacow` opcional. **[GRANDE]** → **hecho de otra forma**: la carpeta de juegos de Steam va sin copia en escritura (`juegos-nocow`), sin subvolúmenes nuevos
- [x] 114. `read_ahead_kb` por tipo de disco (NVMe 128 KB, SATA 256 KB). **[VM]** → **aplicada**: regla udev `60-anura-lectura.rules`
- [-] 116. Precargar las bibliotecas de Qt6 y Hyprland al iniciar. **[VM]** → **descartada**: con zram y la caché de páginas apenas cambia, y gasta RAM
- [ ] 117. Opción f2fs en Calamares para SSD sin snapshots. **[GRANDE]** → **pendiente**: va en el instalador de v1 (Calamares)
- [-] 120. Compactar la memoria en reposo antes de abrir un juego pesado. **[VM]** → **descartada**: necesita root y el kernel ya compacta solo (proactive compaction)

### GPU, Vulkan, Mesa y Wayland
- [x] 121. Revisar RADV GPL/ACO en AMD y la caché de shaders de NVIDIA. **[HW]** → **ya existía**: Mesa usa ACO y GPL por defecto y la caché de shaders de NVIDIA ya está activa
- [ ] 122. Modo de presentación Vulkan por juego (`mailbox` o `immediate`). **[VM]** → **pendiente**: necesita un lanzador por juego
- [x] 123. VRR solo en juegos, no en video ni escritorio (lista blanca). **[HW]** → **ya existía**: `vrr = 2`: solo a pantalla completa
- [x] 124. Comprobar que vienen `vulkan-mesa-layers` y `libva`. **[VM]** → **aplicada**: `vulkan-mesa-layers`, `intel-media-driver` y `libva-nvidia-driver` en las dependencias
- [x] 125. Video por hardware en LibreWolf y Electron (VA-API). **[VM]** → **aplicada**: preferencias de LibreWolf y `electron-flags.conf`
- [x] 126. Pausar o bajar los Hz del monitor secundario al jugar. **[HW]** → **hecho**, apagado de fábrica: Personalizar › Modos › «Otros monitores a 60 Hz al jugar». `monitors.conf` no se toca. Falta probarlo con dos pantallas
- [x] 127. Detectar ReBAR/SAM desactivado en `ribbit doctor`. **[HW]** → **aplicada**: aviso de Resizable BAR en `ribbit doctor` (AMD y NVIDIA)
- [-] 128. Escalado de XWayland por monitor, sin doble reescalado. **[VM]** → **descartada**: Hyprland ya evita el doble escalado con `force_zero_scaling`, y cambiarlo empeora el texto
- [~] 129. `PROTON_ENABLE_WAYLAND=1` como opción por juego. **[VM]** → **a medias**: interruptor global «Proton en Wayland» en Modos; por juego queda pendiente
- [ ] 130. Bajar el desenfoque cuando quede menos de 1 GB de VRAM libre. **[HW]** → **pendiente (HW)**

### Juegos, Proton y entrada
- [x] 131. Polling del mouse y aviso para ratones de 4000–8000 Hz. **[HW]** → **hecho**: `ribbit doctor` avisa si el mouse sondea a 4000 Hz o más
- [x] 133. Variables para DLSS/NVAPI en Proton. **[HW]** → **aplicada**: variables NVAPI en `hyprland.lua` solo con NVIDIA
- [x] 134. NVIDIA Reflex automático en los juegos compatibles. **[HW]** → **aplicada**: `PROTON_ENABLE_NVAPI` y el actualizador de NGX (Reflex depende del juego)
- [x] 135. `WINE_FULLSCREEN_FSR=1` como opción rápida. **[VM]** → **aplicada**: interruptor «Escalado FSR» en Modos
- [x] 136. Accesos directos con MangoHud o gamescope desde la Store o el menú contextual. **[VM]** → **aplicada**: «Abrir con FPS (MangoHud)» y «Abrir en gamescope» en el menú de los juegos del lanzador
- [ ] 139. Compatibilidad con `lsfg-vk` cuando llegue a los repos. **[HW]** → **pendiente (HW)**: esperar a que llegue a los repos
- [ ] 140. Avisar si la precarga de shaders de Steam está apagada. **[VM]** → **pendiente**

### Red
- [x] 142. `systemd-resolved` con caché y DNS rápidos opcionales en Personalizar. **[VM]** → **aplicada**: `ribbit dns` y selector en Modos (resolved ya venía activo)
- [x] 144. Detectar en `ribbit doctor` los timeouts de DNS por IPv6. **[VM]** → **aplicada**: prueba de IPv6 en `ribbit doctor`
- [-] 145. Qdisc CAKE en un «Modo Online». **[VM]** → **descartada**: CAKE sin conocer el ancho de banda real no mejora nada
- [-] 148. Desactivar Wake-on-LAN en portátiles. **[HW]** → **descartada**: el Wake-on-LAN casi siempre viene apagado y no gasta batería notable
- [x] 150. Elegir los mirrors más rápidos de la región al instalar. **[VM]** → **hecho**: `anura-espejos.service` elige los más rápidos en la primera conexión

### Audio
- [x] 153. Supresión de ruido del micrófono con 1 clic (rnnoise). **[VM]** → **aplicada**: «Micrófono sin ruido» con el filtro WebRTC de PipeWire (sin rnnoise), en el mezclador › Entradas
- [x] 154. Calidad de remuestreo distinta para juegos y para música. **[VM]** → **aplicada**: `resample.quality = 10` para los reproductores de música
- [x] 156. Códecs Bluetooth AAC/LDAC/aptX, evitando caer a SBC. **[HW]** → **aplicada**: `libldac` y `libfreeaptx` en las dependencias
- [x] 158. Mezclador por app solo por eventos, sin sondeo. **[VM]** → **ya existía**: el servicio de PipeWire de Quickshell ya es por eventos

### Quickshell, Qt y QML
- [x] 161. Precompilar QML con `qmlcachegen` al empaquetar. **[VM]** → **ya existía**: Quickshell ya guarda la caché de QML compilado
- [x] 163. `layer.enabled` solo durante las transiciones. **[VM]** → **ya existía**
- [x] 164. Un solo demonio liviano para CPU, RAM, temperatura y red. **[VM]** → **ya existía**: SystemStatus junta todo en un proceso
- [x] 165. Listas virtualizadas (`reuseItems`) en la Store, los emojis y el lanzador. **[VM]** → **aplicada**: `reuseItems` en el lanzador, los emojis y la Store
- [x] 166. `asynchronous: true` en los Loader e Image de las ventanas secundarias. **[VM]** → **aplicada**: widgets del escritorio y vista previa del selector
- [ ] 167. Sin sombras ni efectos en lo que se anima cada cuadro. **[VM]** → **pendiente**: revisar componente por componente
- [x] 168. Guardado diferido de los ajustes (500 ms después del último cambio). **[VM]** → **aplicada**: guardado a los 500 ms y escritura atómica
- [-] 170. Perfilado de memoria del shell (heaptrack) antes de cada ISO. **[VM]** → **descartada**: es una tarea manual antes de cada ISO, no un cambio del sistema

### Batería, portátiles y temperatura
- [x] 171. Pasar de 144 Hz a 60 Hz al desenchufar y volver al enchufar. **[HW]** → **hecho** en la pantalla interna (`SystemStatus.hzMode`). Falta probarlo en un portátil
- [x] 172. Límite de carga (60/80/100 %) en Personalizar › Energía. **[HW]** → **aplicada**: botones 60/80/100 % en Modos (solo con batería) y se reaplica al arrancar
- [x] 173. Apagar la luz del teclado tras 30 s sin escribir con batería. **[HW]** → **aplicada**: listener de hypridle a los 30 s, solo con batería
- [x] 174. `thermald` en Intel y sensores `zenpower` en AMD. **[HW]** → **aplicada**: `thermald` solo en Intel físico; zenpower no se agregó (módulo DKMS)
- [x] 176. Apagar la GPU dedicada con batería (`supergfxctl`/`envycontrol`). **[HW]** → **ya existía**: el apagado de la GPU dedicada (RTD3) ya viene configurado
- [x] 179. Detener Bluetooth y CUPS en modo avión. **[VM]** → **aplicada**: el modo avión bloquea todas las radios con rfkill; CUPS ya venía apagado
- [x] 180. Curva de brillo suave, con valores distintos enchufado y con batería. **[HW]** → **aplicada**: brillo distinto con batería y enchufado, con transición suave
- [ ] 198. Historial de batería de las últimas 24 h. **[HW]** → **pendiente (HW)**

### Arranque, servicios y mantenimiento
- [x] 181. systemd-boot, o GRUB con 2 s de espera si no hay arranque dual. **[VM]** → **aplicada**: GRUB con 2 s si no hay otro sistema
- [x] 182. initramfs mínimo (hostonly) después de instalar. **[VM]** → **ya existía**: mkinitcpio con `autodetect`
- [-] 183. Quickshell como servicio `systemd --user`. **[GRANDE]** → **descartada**: `anura-shell` ya lo reinicia si se cae
- [x] 185. Descargar las actualizaciones en segundo plano (necesita root). **[VM]** → **aplicada**: `anura-descargas.timer`: solo enchufado y sin red medida
- [x] 187. Flatpak más rápido (deltas y caché limpia). **[VM]** → **aplicada**: `ribbit clean` quita los runtimes de Flatpak sin uso

### Diagnóstico
- [-] 192. Gráfica de frametime en el panel de Rendimiento. **[GRANDE]** → **descartada**: MangoHud ya muestra el frametime
- [ ] 195. Mostrar qué GPU usa cada ventana. **[HW]** → **pendiente (HW)**
- [x] 200. «Instalación ligera» en Calamares, sin Ollama. **[GRANDE]** → **ya existía**: Ollama ya es opcional

---

## Parte B: estética Liquid Glass

### Vidrio
- [x] B1. Doble borde especular, con un gradiente interior de arriba hacia abajo. **[VM]** → **aplicada**: segundo canto 1 px hacia adentro
- [x] B4. Reflejo curvo en el 20 % superior de las tarjetas grandes. **[VM]** → **aplicada**: reflejo del 20 % en tarjetas de 220 px o más
- [x] B5. Teñir el vidrio con un 6–8 % del color del fondo. **[VM]** → **aplicada**: el vidrio toma un 7 % del color medio del fondo
- [x] B6. Tres niveles de opacidad: escritorio, paneles y diálogos. **[VM]** → **ya existía**
- [x] B7. Modo claro «leche de cristal», sin grises sucios. **[VM]** → **revisada**: vidrio claro y limpio sobre `dunas-dia`; el símbolo y los textos usan la tinta `#11151E`
- [-] B8. Sombra doble: una ambiental y otra de contacto. **[VM]** → **descartada**: otra sombra cuesta mucho en llvmpipe
- [x] B9. Degradado de acento solo en los elementos activos. **[VM]** → **ya existía**
- [-] B10. Radios concéntricos: radio interior = radio exterior − padding. **[VM]** → **descartada**: la regla al pie de la letra deja esquinas cuadradas en tarjetas chicas

### Tipografía y ritmo
- [x] B13. Pesos separados: 600 en títulos, 500 en etiquetas y 400 en el texto. **[VM]** → **ya existía**
- [x] B15. Revisar márgenes sueltos (7, 11, 15 px) en Personalizar, la Store y el Centro de control. **[VM]** → **ya existía**: no quedan márgenes de 7, 11 ni 15 px
- [x] B16. Alineación óptica de ícono y texto en los botones. **[VM]** → **revisada**: ícono y texto quedan centrados en los botones del Centro de control, Personalizar y el lanzador
- [x] B17. Altura de línea pareja en las tarjetas. **[VM]** → **revisada**: título y subtítulo con el mismo ritmo en todas las tarjetas
- [x] B18. Cambiar los separadores duros por espacio o líneas muy finas. **[VM]** → **ya existía**
- [x] B20. Textos cortos en los paneles rápidos. **[VM]** → **ya existía**

### Barra superior e isla
- [-] B21. Cápsulas de 36–38 px de alto y 10 px de margen superior. **[VM]** → **descartada**: miden 44 px con 12 px de margen; a 36–38 px el texto de 15 px queda apretado y las tres islas actuales gustan así
- [x] B22. Transformación elástica de la isla al cambiar de estado. **[VM]** → **ya existía**: la isla ya cambia de ancho con resorte
- [x] B24. Nombre de la ventana activa en la píldora izquierda, con transición. **[VM]** → **ya existía**
- [x] B30. Que la barra oculta no deje sombra residual. **[VM]** → **revisada**: con una ventana en pantalla completa no queda sombra arriba y al salir las islas vuelven bien

### Dock
- [-] B31. Íconos unificados (squircle, misma luz y misma sombra). **[GRANDE]** → **descartada**: necesita redibujar los íconos
- [x] B33. Efecto lupa: el ícono apuntado sube y sus vecinos también, un poco menos. **[VM]** → **ya existía**
- [~] B38. Vista previa de vidrio con botón × que se pone rojo al pasar el mouse. **[VM]** → **en parte**: las miniaturas en vivo están en Alt+Tab y en la vista de ventanas (Super+Tab), no en el dock
- [x] B39. Papelera opcional en el dock. **[VM]** → **aplicada**: «Papelera en el dock» en Personalizar › Escritorio

### Widgets
- [x] B47. Mini gráficas (CPU, RAM, GPU) en el widget de Rendimiento. **[VM]** → **aplicada**: mini gráficas de CPU, RAM y GPU, y GPU opcional
- [ ] B49. Menú contextual de widgets en cápsula compacta. **[VM]** → **pendiente**

### Centro de control y avisos
- [x] B51. Diseño bento: dos bloques grandes, mosaicos de 2×1 y deslizadores gruesos. **[GRANDE]** → **aplicada**: bloque de conexiones, mosaicos 2×1 y deslizadores gruesos
- [x] B53. Tiles encendidos con degradado y un pequeño rebote. **[VM]** → **ya existía**
- [x] B55. Punto rojo y contador mientras se graba la pantalla. **[VM]** → **ya existía**
- [~] B60. Paneles de Wi-Fi, Bluetooth y Audio que se expanden en su lugar. **[GRANDE]** → **a medias**: clic derecho en Wi-Fi o micrófono abre el panel completo; expandir en su lugar queda pendiente

### Lanzador y búsqueda
- [x] B61. Fondo desenfocado y atenuado detrás del lanzador. **[VM]** → **ya existía**
- [x] B64. Grupos que se abren con una transformación animada. **[GRANDE]** → **aplicada**: las cajas de Grupos se abren en cascada
- [x] B65. Entrada en cascada de los íconos (18 ms entre cada uno, 220 ms en total). **[VM]** → **ya existía**

### Ventanas y coherencia GTK/Qt
- [-] B71. Botones de la barra de título que aparecen solo al pasar el mouse. **[VM]** (hyprbars lo limita) → **descartada**: hyprbars no lo permite
- [ ] B74. GTK y Qt con el mismo tema: radios, barras de desplazamiento y selección. **[GRANDE]** → **pendiente**
- [-] B76. Animación de minimizar hacia el dock. **[VM]** (Hyprland lo limita) → **descartada**: Hyprland no lo permite
- [-] B77. Vista previa de las zonas de acople al arrastrar una ventana. **[GRANDE]** → **descartada**: Hyprland no lo permite
- [x] B79. Diálogos de Polkit y de contraseña de vidrio. **[GRANDE]** → **ya existía**: PolkitDialog de vidrio

### Apps propias
- [x] B81. Barra lateral translúcida en Personalizar y la Store. **[VM]** → **ya existía**
- [x] B82. Carrusel de apps destacadas en la Store. **[GRANDE]** → **aplicada**: el foco pasa a la siguiente destacada cada 6 s, con puntos
- [x] B84. Progreso dentro del botón «Instalar», que termina en «Abrir». **[VM]** → **aplicada**: franja de luz dentro del botón y un pequeño salto al pasar a «Abrir»
- [x] B85. Vista previa en vivo de los widgets sobre el fondo actual. **[GRANDE]** → **ya existía**
- [x] B87. Orbe de Ribbit que «respira» mientras piensa y burbujas con degradado. **[VM]** → **ya existía**
- [x] B88. Minimizar Ribbit hacia su orbe en el dock. **[VM]** → **ya existía**

### Arranque, bloqueo y fondos
- [x] B91. Paso de Plymouth a SDDM y al escritorio sin parpadeos negros. **[GRANDE]** → **hecho**: del arranque al bloqueo pasa Fusión Anura sin cortes. Falta verlo en hardware
- [-] B92. Efecto de profundidad en el bloqueo (reloj detrás de la duna). **[GRANDE]** → **descartada**: necesita arte nuevo
- [-] B95. Cursor propio nítido a cualquier escala. **[GRANDE]** → **descartada**: necesita arte nuevo
- [x] B99. Calamares con Liquid Glass v2. **[GRANDE]** → **ya existía**: tema anura-glass de Calamares

---

## Descartadas
- **B62:** el buscador de 56 px supera el máximo de 46 px de las áreas clicables.
- **B72:** el borde en degradado morado-cian se quitó antes porque se veía recargado.
- **B93:** la sacudida o transición al fallar la contraseña no se puede hacer, porque hyprlock no tiene esa opción.
- **3 (irqbalance):** CachyOS no lo recomienda con su planificador.
- **B21:** se mantienen las cápsulas de 44 px (ver arriba).

## Probado en la VM (identidad AnuraOS)
- Modo avión: el botón cambia y ejecuta `rfkill block all`; la VM no tiene radios, así que el apagado real queda para hardware.
- «Micrófono sin ruido»: crea `anura-mic-limpio`, lo deja como micrófono por defecto y al apagarlo vuelve el micrófono real.
- DNS: Cloudflare deja `1.1.1.1` y `1.0.0.1` con DNS sobre TLS; Automático borra la configuración. Necesita el `ribbit` de este repo (el de la ISO del 16/12 no tiene `dns`).
- Límite de carga: en un equipo sin `charge_control_end_threshold` ahora avisa y el botón vuelve al valor anterior (antes `asusctl` respondía «ok» y quedaba marcado sin aplicarse).
- Lanzador: «Abrir con FPS (MangoHud)» arranca el juego con `MANGOHUD=1`. El menú del clic derecho dejaba pasar el clic al ícono de debajo (abría otra app): corregido. gamescope necesita Vulkan y la VM no tiene aceleración 3D, así que queda para hardware.
- Papelera del dock: aparece al final, tras un separador, y abre `trash:///` en Thunar.
- Grupos del lanzador: los seis grupos aparecen bien; la cascada es más rápida de lo que alcanza a capturar `grim` en la VM.
- Escritorio: al soltar un ícono el recuadro de luz ya no sale volando a la esquina; un clic en el escritorio vacío confirma el nombre nuevo, y el ícono renombrado conserva su casilla.
- Pantalla negra de la VM: la causaban `vboxservice` y `systemd-timesyncd` peleándose el reloj (saltos de una hora cada pocos segundos, «soft lockup» de Hyprland). En la ISO, dentro de VirtualBox, la hora queda solo para NTP.

## Qué sigue (lo que más se nota)
1. Probar en hardware real: Wi-Fi MT7922, modo avión, límite de carga, gamescope en equipos con dos gráficas, `ribbit gpu`, brillo y Hz con batería, y ReBAR.
2. B38: vista previa de ventanas en el dock (la pieza ya existe en Alt+Tab).
3. Ajustes por juego en Heroic y Lutris: hoy solo se listan y se abren. `anura-juego` reconoce los juegos por el número de Steam; para los demás hay que usar el identificador que pone cada lanzador.
4. 122: modo de presentación de Vulkan por juego, junto a los demás ajustes de Personalizar › Juegos.
5. 140: avisar si la precarga de shaders de Steam está apagada.
