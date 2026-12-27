# Instalar AnuraOS desde Windows

Asistente liviano para Windows 10/11 (incluyendo ediciones IoT Enterprise LTSC) con el lenguaje visual **Tonal Translúcido** de AnuraOS 2, elevación automática (UAC), soporte para arrastrar y soltar `.iso` y cero dependencias externas:

1. **Instalar directo en el PC sin pendrive USB (UEFI):** consulta antes con `shrink querymax` cuánto deja reducir Windows; si no alcanzan 5 GB, ofrece (con una advertencia) apagar la hibernación, borrar puntos de restauración y, si hace falta, desactivar un rato la memoria virtual y reiniciar: el asistente se reabre solo tras el reinicio y al terminar deja todo como estaba. Un control deja elegir cuánto espacio reservar para AnuraOS (desde 60 GB, dejando siempre más de 20 GB libres a Windows). Luego reduce `C:` una sola vez, crea una partición FAT32 `ANURABOOT` de 5,5 GB pegada a `C:` y deja lo reservado sin asignar detrás, donde el instalador lo elige solo; extrae la ISO con `tar.exe` nativo, ajusta `archisolabel=ANURABOOT` en todas las entradas UEFI y programa un único arranque UEFI reversible (`bcdedit /set {fwbootmgr} bootsequence`) sin tocar el cargador de Windows.
2. **Grabar en pendrive USB (UEFI y BIOS) en 1 clic:** sin Ventoy ni Rufus, con bloqueo/desmontaje Win32 y escritura directa a `\\.\PhysicalDriveN`.
3. **Limpiar partición temporal:** detecta tanto `ANURABOOT` como la etiqueta heredada `RANITAXBOOT`, borra su entrada UEFI, restaura Inicio rápido y devuelve a `C:` el espacio contiguo: los 5,5 GB si AnuraOS ya está instalado, o todo lo reservado si no.

## Rendimiento en hardware modesto (Celeron + HDD + LTSC)

- **Diagnóstico inicial en < 0,5 s:** usa llamadas Win32 nativas (`GlobalMemoryStatusEx`, `GetDiskFreeSpaceExW`, `GetFirmwareType`, Registro y `DeviceIoControl`) en lugar de PowerShell/WMI síncrono.
- **Sin escaneo lento del HDD al abrir:** no ejecuta `Get-PartitionSupportedSize` en la pantalla «Analizando tu PC».
- **Tolerancia a LTSC:** `manage-bde` corre con tiempo límite estricto de 2,5 s y cierre inmediato de `stdin` para evitar bloqueos cuando el servicio BitLocker está ausente.

## Compilación

Requiere Windows (`.NET Framework 4.8` incluido en el sistema, cero descargas externas):

```powershell
powershell -ExecutionPolicy Bypass -File win-installer\build.ps1
```

Genera `out\Instalar-AnuraOS.exe` y `out\Instalar-AnuraOS.exe.sha256`.

## Pruebas

```powershell
powershell -ExecutionPolicy Bypass -File win-installer\pruebas\probar.ps1          # cálculos y capturas, sin permisos
powershell -ExecutionPolicy Bypass -File win-installer\pruebas\probar.ps1 -Disco   # administrador: particiones en un .vhdx que se crea y se borra
```

## Pruebas CLI de diagnóstico (sin modificar discos)

```powershell
.\out\Instalar-AnuraOS.exe --diag out\win-installer\diag.txt
.\out\Instalar-AnuraOS.exe --check-iso out\anuraos-2026.12.20-x86_64.iso out\win-installer\iso-check.txt
```
