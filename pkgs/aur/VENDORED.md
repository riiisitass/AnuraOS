# Paquetes de AUR vendorizados

Cada carpeta es una copia del repositorio de AUR en el commit indicado, **leída entera** antes de copiarla
(PKGBUILD, `.install`, parches y archivos auxiliares). Fuentes y sumas comprobadas con `makepkg --verifysource`.
Revisión: 2026-12-02. Para actualizar un paquete: volver a clonar, leer el diff contra esta copia, copiar y anotar aquí.

Uso: **R** = runtime del sistema instalado, **I** = solo instalador/ISO, **M** = mantenimiento.

## supergfxctl
- AUR `076da26a50354f6a64763f152cc4e6523bc5181d` (2025-06-18), versión 5.2.7-2. Uso: R (hardware).
- Sigue haciendo falta aunque `asusctl` esté en `[extra]`: `asusctl` no cambia el modo de GPU (Híbrido/Integrado).
- Compila Rust (`makedepends=rust`). Fuente: tarball de GitLab, sha512.

## calamares
- AUR `167151beb537c06cb75c8dbfd409799ba308bb66` (2026-03-23), versión 3.4.2-2. Uso: I (solo la ISO).
- **No se copian** `0001-support-paru.patch` ni `0001-support-yay.patch`: el PKGBUILD no los aplica y crean
  `/etc/sudoers.d/autoupdate` con `NOPASSWD` (prohibido por el diseño).
- Dependencias Qt6/KF6 (`kpmcore`, `kcoreaddons`, `qt6-declarative`, `qt6-svg`, `yaml-cpp`) desde `[extra]`.
- **Cambio local** (`pkgrel=2.1`): se añaden `python` (sus módulos `main.py` y `libpython3.14` los usan) y
  `hicolor-icon-theme` a `depends`; namcap los marcaba como errores (`E:`) en el PKGBUILD de AUR.
- **Parche local** `anura-particiones.patch` (`pkgrel=2.2`, Task 10), en `ChoicePage.cpp`: Calamares 3.4.2 no tiene
  opción para lo que exige §3.9, así que (1) la opción "Instalar junto a" (redimensiona NTFS) se oculta siempre;
  (2) si os-prober encuentra Windows, "Borrar disco" se llama «Reemplazar Windows por AnuraOS» y avisa que borra todo
  (desde `pkgrel=2.12`; antes se ocultaba y no había cómo quitar Windows); y (3) en ese disco "Reemplazar" solo
  acepta el espacio libre (nunca una partición existente). Al actualizar Calamares hay que rehacerlo.
- **Particiones más claras** (`pkgrel=2.6`, mismo parche): con «Reemplazar una partición» se elige solo el espacio libre
  más grande donde cabe el sistema (si no hay, el usuario hace clic), y sobre la barra «Actual» se explica en dos pasos
  qué hacer. Antes «Siguiente» quedaba gris hasta hacer clic en la barra, sin nada que lo indicara.
- **Traducción** (`pkgrel=2.3`, en `prepare()`): `es_MX` viene a medias (489 de 882 cadenas sin traducir) y Calamares
  no recurre a `es`, así que el instalador mezclaba inglés. Se usa la traducción completa de `es` para `es_MX`
  (C++ y Python), y el ejemplo del nombre de usuario dice «nombre de usuario» en vez de «minombredeusuario».
- **Avisos y teclado** (`pkgrel=2.13`): `ckbcomp` (de `[cachyos]`) entra en `depends`, porque Calamares lo usa para poner las
  letras en el dibujo del teclado y sin él salía vacío; el aviso sin espacio libre solo recomienda «Reemplazar Windows» si la
  opción está a la vista; el rojo de los textos de borrado pasa a `#f87171`.
- Nunca debe quedar en el sistema instalado (lo quita el propio instalador, Task 10).

## bibata-cursor-theme-bin
- AUR `5d418e2c328f988b0b5c4fc51e6ca9619bfda293` (2025-08-02), versión 2.0.7-2. Uso: R (tema).
- Tarball oficial de GitHub (sha256). `[cachyos]` tiene `bibata-cursor-theme`, pero queda fuera de su alcance (§3.2).
- **Cambio local (`pkgrel=3`):** empaqueta únicamente `Bibata-Modern-Classic`, el cursor de AnuraOS.

## heroic-games-launcher-bin
- AUR `023df02bf8f8621ebb64de895062b934e2e8304f` (2026-10-15), versión 2.22.4-1. Uso: R (juegos).
- Reempaqueta el `.pacman` oficial de GitHub (sha256).
- `namcap-ignore`: se acepta "ELF files outside of a valid path ('opt/')": es una app Electron autocontenida en
  `/opt/Heroic`, como permite la política de Arch para software empaquetado entero.
- `[cachyos]` lo tiene (2.22.1), pero queda fuera de su alcance (§3.2).
- La clave `defaultSettings.nvidiaPrime` sigue igual en 2.22.4 (`src/backend/config.ts` y `launcher.ts`, comprobado).

## paru
- AUR `f8bb12fcd306aef6a6a8f8790d63e729a76849c9` (2026-11-18), versión 2.2.1-1. Uso: M.
- Compila Rust (`cargo`); `build-repo.sh` no lo recompila si no cambia (`out/.built-state`).

## Avisos de namcap
Build del 2026-12-03 (`out/namcap.log`). Ningún aviso pide cambios; los errores aceptados están en cada `namcap-ignore`.
- **Todos**: "Dependency … detected and implicitly satisfied" (glibc, libgcc…) e "included, but may not be needed": normales.
- **calamares**: librerías y módulos Python/QML propios (`libcalamares*`). `toml` lo importa solo el modo greetd de
  `displaymanager/main.py`; con SDDM no hace falta `python-toml`.
- **heroic-games-launcher-bin**: binarios de Electron en `/opt` y librerías sin usar (`libpthread`, `libdl`).
- **paru**: solo dependencias implícitas.
- **bibata-cursor-theme-bin**, **supergfxctl**: sin avisos relevantes.

## quickshell
- **No es de AUR**: PKGBUILD oficial de Arch (`[extra]`), commit `341378af3c7a59abd642842b61a2831f89220ae9`
  (2026-10-08), versión 0.3.2-1. Uso: R (la interfaz Charca). El repositorio de Arch no trae otros archivos que usar.
- **Por qué se recompila** (`pkgrel=1.1`): el de `[extra]` se compiló con Qt 6.12.0 y el sistema ya trae
  Qt 6.12.1; Quickshell usa APIs privadas de Qt y avisa "This is likely to cause crashes" (visto en la VM,
  Task 11). Recompilado en el chroot limpio queda enlazado a las Qt actuales.
- Único cambio además del `pkgrel`: `DISTRIBUTOR` (sale en `qs --version` y en los informes de fallos).
- Cuando Arch publique `0.3.2-2` o una versión nueva, la suya gana (2 > 1.1) y esta carpeta se puede borrar.
  Si las Qt vuelven a avanzar sin que Arch recompile, subir `pkgrel` (1.2…) y volver a construir.

## whitesur-icon-theme
- AUR `96a14475f7e05f7e0315b416c7faf03b5f2b5c60` (2026-09-10), versión 2026.09.10-1. Uso: R (escritorio).
- Íconos estilo macOS (2026-12-03). Fuente: tarball de GitHub, sha256 comprobada.
- Se leyó el `install.sh` de upstream que ejecuta el PKGBUILD: solo copia archivos, crea enlaces y regenera la caché.
- **Cambio local** (`pkgrel=1.3`): solo la variante azul (`-t default`), la única que usa el escritorio; la verde sumaba
  134 MB y 44.700 archivos.
- **Cambio local** (`pkgrel=1.2`): borra los enlaces rotos de verdad (`find -xtype l`, en bucle). namcap además
  marca como rotos enlaces que pasan por enlaces a carpetas (p. ej. `WhiteSur-dark/status/22 → ../../WhiteSur/status/22`),
  que sí funcionan: excepción en `namcap-ignore`, limitada a enlaces dentro de `usr/share/icons/WhiteSur*`.
