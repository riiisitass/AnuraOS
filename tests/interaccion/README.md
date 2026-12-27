# Pruebas de interacción

`probar.py` mueve un ratón y un teclado virtuales dentro de una sesión de AnuraOS y comprueba qué recibió cada ventana.
**Solo para una máquina virtual o la sesión en vivo**: cierra las ventanas abiertas.

| Grupo | Qué revisa |
|---|---|
| `ventanas` | mover, redimensionar, maximizar, minimizar, cerrar, apilado, Alt + Tab (también rápido), Super + D |
| `acople` | Super + flechas, esquinas, centrar |
| `capas` | la isla, el lanzador y los paneles no dejan pasar clics ni teclas, y devuelven el teclado al cerrarse |
| `widgets`, `notas` | un clic en un widget no llega a la ventana de atrás ni le quita el teclado para siempre |
| `juego`, `modojuego` | pantalla completa, avisos, otra ventana encima, nada pasa al frente solo |
| `muchas` | seis terminales, cerrarlas en orden, cambiar de escritorio |
| `titulos` | «OpenTTD» no se trata como un diálogo de abrir archivos |
| `apps` | escribir en LibreWolf y en el editor de texto, también después del escritorio y del lanzador |
| `atajos` | ninguna combinación repetida |

Dentro de la sesión, con los tres archivos en la misma carpeta:

```bash
sudo env XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR HYPRLAND_INSTANCE_SIGNATURE=$HYPRLAND_INSTANCE_SIGNATURE \
    python3 probar.py            # todo, unos 5 minutos
    python3 probar.py ventanas   # un grupo
```

Los clics suponen una pantalla de 1920×1080 y teclado latinoamericano. Apaga antes el bloqueo por inactividad
(`pkill hypridle`): con la sesión bloqueada la prueba no empieza. Sin widgets puestos, `widgets` y `notas` no miden nada.
