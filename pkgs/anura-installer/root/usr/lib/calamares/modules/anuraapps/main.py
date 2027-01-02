#!/usr/bin/env python3
"""Paso «Tus apps» del instalador de AnuraOS: pone en el disco nuevo las apps de Flathub que se eligieron.

Datos de entrada (Global Storage, los deja tus-apps.qml):
  anuraApps       ids de Flathub separados por espacios
  anuraAppNames   nombres para mostrar, en el mismo orden, separados por «;»
  anuraAppsWhen   now (instalar ahora) | later (al primer inicio) | none

Con «now» se usa el flatpak de la sesión en vivo, que ya tiene internet, apuntando al /var/lib/flatpak del disco
nuevo como si fuera una instalación de usuario (FLATPAK_USER_DIR). El sistema instalado lo ve después como
instalación del sistema. Lo que no se pudo instalar queda anotado para anura-apps-pendientes, que lo termina en la
primera sesión. Este paso jamás hace fallar la instalación.
"""
import os
import re
import select
import subprocess
import time

import libcalamares

FLATHUB = "https://dl.flathub.org/repo/flathub.flatpakrepo"
LIMITE_APP = 900            # s: una app que tarda más queda para después
SIN_AVANCE = 180            # s sin que cambie nada: probablemente se cortó internet
ESPACIO_MINIMO = 9 << 30    # lo que necesitan los pasos siguientes (intercambio, arranque) con margen
APP_VALIDA = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
CUENTA_VALIDA = re.compile(r"^[a-z_][a-z0-9_-]*$")
PORCENTAJE = re.compile(rb"(\d{1,3})%")

_mensaje = "Preparando tus apps"


def pretty_name():
    return "Instalando tus apps"


def pretty_status_message():
    return _mensaje


def _avisar(texto, avance=None):
    global _mensaje
    _mensaje = texto
    if avance is not None:
        libcalamares.job.setprogress(max(0.0, min(1.0, avance)))


class Disco:
    """Cuánto ocupa y cuánto queda libre en la carpeta de flatpak del disco nuevo."""

    def __init__(self, ruta):
        self.ruta = ruta

    def usado(self):
        v = os.statvfs(self.ruta)
        return (v.f_blocks - v.f_bfree) * v.f_frsize

    def libre(self):
        v = os.statvfs(self.ruta)
        return v.f_bavail * v.f_frsize

    def alcanza(self):
        return self.libre() >= ESPACIO_MINIMO


class Instalador:
    def __init__(self, raiz, apps, nombres):
        self.apps = apps
        self.nombres = nombres
        carpeta = os.path.join(raiz, "var/lib/flatpak")
        os.makedirs(carpeta, exist_ok=True)
        self.env = dict(os.environ, FLATPAK_USER_DIR=carpeta)
        self.disco = Disco(carpeta)

    def nombre(self, app):
        return self.nombres.get(app, app)

    def preparar_flathub(self):
        _avisar("Conectando con Flathub", 0.0)
        try:
            subprocess.run(["flatpak", "remote-add", "--user", "--if-not-exists", "flathub", FLATHUB],
                           env=self.env, capture_output=True, timeout=120)
        except (OSError, subprocess.SubprocessError) as e:
            libcalamares.utils.warning(f"anuraapps: no se pudo agregar Flathub ({e})")

    def _cortar(self, proc, app, motivo):
        proc.kill()
        proc.wait()
        libcalamares.utils.warning(f"anuraapps: {app}: {motivo}, se instalará al primer inicio")
        return False

    def instalar(self, i, app):
        """Instala una app mostrando su avance. True si terminó bien."""
        total = len(self.apps)
        proc = subprocess.Popen(["flatpak", "install", "--user", "--assumeyes", "--noninteractive", "flathub", app],
                                env=self.env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        inicio = ultimo_cambio = time.monotonic()
        usado_antes = self.disco.usado()
        cola, por_ciento, estado = b"", 0, None
        while True:
            ahora = time.monotonic()
            if not self.disco.alcanza():
                return self._cortar(proc, app, "no queda espacio suficiente")
            if ahora - inicio > LIMITE_APP or ahora - ultimo_cambio > SIN_AVANCE:
                return self._cortar(proc, app, "demoró demasiado")
            listo, _, _ = select.select([proc.stdout], [], [], 1.0)
            if listo:
                trozo = os.read(proc.stdout.fileno(), 4096)
                if not trozo:
                    break
                cola = (cola + trozo)[-2048:]
                hallados = PORCENTAJE.findall(cola)
                if hallados:
                    por_ciento = min(100, int(hallados[-1]))
            elif proc.poll() is not None:
                break
            megas = max(0, self.disco.usado() - usado_antes) >> 20
            if (por_ciento, megas) != estado:
                estado, ultimo_cambio = (por_ciento, megas), ahora
            detalle = f", {por_ciento} %" if por_ciento else (f", {megas} MB" if megas else "")
            _avisar(f"{self.nombre(app)}: app {i + 1} de {total}{detalle}", (i + por_ciento / 100) / total)
        proc.wait()
        for linea in cola.decode(errors="replace").replace("\r", "\n").splitlines()[-6:]:
            libcalamares.utils.debug(f"anuraapps {app}: {linea}")
        return proc.returncode == 0

    def instalar_todas(self):
        """Devuelve las que quedaron sin instalar."""
        self.preparar_flathub()
        faltan, errores_seguidos = [], 0
        for i, app in enumerate(self.apps):
            # dos errores seguidos suelen ser falta de internet: el resto va directo a pendientes
            if errores_seguidos >= 2 or not self.disco.alcanza():
                faltan.append(app)
                continue
            try:
                bien = self.instalar(i, app)
            except Exception as e:  # una app con problemas no puede detener la instalación
                libcalamares.utils.warning(f"anuraapps: {app}: {e}")
                bien = False
            errores_seguidos = 0 if bien else errores_seguidos + 1
            if not bien:
                faltan.append(app)
            libcalamares.job.setprogress((i + 1) / len(self.apps))
        return faltan


def anotar_pendientes(raiz, cuenta, apps, nombres):
    """Deja la lista en la carpeta de la cuenta nueva para anura-apps-pendientes (una app por línea: id y nombre)."""
    if not CUENTA_VALIDA.match(cuenta or ""):
        libcalamares.utils.warning("anuraapps: la cuenta no es válida, no se anotan pendientes")
        return
    carpeta = os.path.join(raiz, "home", cuenta, ".local/state/anura")
    os.makedirs(carpeta, exist_ok=True)
    with open(os.path.join(carpeta, "apps-pendientes"), "a", encoding="utf-8") as f:
        f.writelines(f"{app}\t{nombres.get(app, app)}\n" for app in apps)
    libcalamares.utils.target_env_call(["chown", "-R", f"{cuenta}:", f"/home/{cuenta}/.local"])


def leer_eleccion(gs):
    cuando = str(gs.value("anuraAppsWhen") or "none")
    apps = [a for a in str(gs.value("anuraApps") or "").split() if APP_VALIDA.match(a)]
    rotulos = str(gs.value("anuraAppNames") or "").split(";")
    nombres = {}
    for i, app in enumerate(apps):
        rotulo = rotulos[i].strip() if i < len(rotulos) else ""
        nombres[app] = rotulo or app
    return cuando, apps, nombres


def run():
    gs = libcalamares.globalstorage
    cuando, apps, nombres = leer_eleccion(gs)
    if cuando not in ("now", "later") or not apps:
        return None
    raiz = gs.value("rootMountPoint")
    cuenta = str(gs.value("username") or "")

    faltan = Instalador(raiz, apps, nombres).instalar_todas() if cuando == "now" else list(apps)

    if faltan:
        try:
            anotar_pendientes(raiz, cuenta, faltan, nombres)
        except OSError as e:
            libcalamares.utils.warning(f"anuraapps: no se pudieron anotar las pendientes ({e})")
        _avisar("Algunas apps se terminarán de instalar en tu primera sesión", 1.0)
    else:
        _avisar("Apps instaladas", 1.0)
    return None
