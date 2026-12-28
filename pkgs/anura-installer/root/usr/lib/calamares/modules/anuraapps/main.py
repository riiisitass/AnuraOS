#!/usr/bin/env python3
"""Instalador de AnuraOS: instala las apps elegidas en el paso «Tus apps» (tus-apps.qml).

Lee de Global Storage anuraApps (ids de Flathub separados por espacio), anuraAppNames (nombres separados
por «;») y anuraAppsWhen (now | later | none).
Con «now» instala cada app con el flatpak del sistema en vivo (que tiene internet) dentro del disco nuevo,
mostrando el avance. Se usa el modo «usuario» apuntando a /var/lib/flatpak del disco nuevo (FLATPAK_USER_DIR):
así flatpak crea solo su repositorio y el sistema instalado lo ve como instalación del sistema.
Lo que falle, tarde demasiado o se haya pedido «later» queda en ~/.local/state/anura/apps-pendientes del
usuario nuevo: anura-apps-pendientes lo instala al primer inicio de sesión. Nunca detiene la instalación.
"""
import os
import re
import select
import subprocess
import time

import libcalamares

PER_APP_TIMEOUT = 15 * 60      # segundos por app antes de dejarla para el primer inicio
STALL = 180                    # sin avanzar nada (internet cortado): no se espera más
RESERVE = 9 * 1024 ** 3        # espacio que necesitan los pasos que siguen (intercambio, arranque) y un poco de aire
ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*")
USER = re.compile(r"[a-z_][a-z0-9_-]*")
status = "Preparando tus apps"
names = {}


def pretty_name():
    return "Instalando tus apps"


def pretty_status_message():
    return status


def used_bytes(path):
    st = os.statvfs(path)
    return (st.f_blocks - st.f_bfree) * st.f_frsize


def free_bytes(path):
    st = os.statvfs(path)
    return st.f_bavail * st.f_frsize


def install_one(app_id, env, k, total):
    """Instala una app; devuelve True si quedó instalada."""
    global status
    cmd = ["flatpak", "install", "--user", "-y", "--noninteractive", "flathub", app_id]
    p = subprocess.Popen(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    start, buf, pct = time.time(), b"", 0
    disk = env["FLATPAK_USER_DIR"]
    base = used_bytes(disk)
    seen, moved = None, start
    while True:
        # llenar el disco haría fallar la instalación entera: la app queda para después
        full = free_bytes(disk) < RESERVE
        if full or time.time() - start > PER_APP_TIMEOUT or time.time() - moved > STALL:
            p.kill()
            p.wait()
            libcalamares.utils.warning(f"anuraapps: {app_id} {"no cabe" if full else "tardó demasiado"}; queda para el primer inicio")
            return False
        r, _, _ = select.select([p.stdout], [], [], 1.0)
        if r:
            chunk = os.read(p.stdout.fileno(), 4096)
            if not chunk:
                break
            buf = (buf + chunk)[-2048:]
            found = re.findall(rb"(\d{1,3})%", buf)
            if found:
                pct = min(100, int(found[-1]))
        elif p.poll() is not None:
            break
        mb = max(0, used_bytes(disk) - base) // (1024 * 1024)
        if (pct, mb) != seen:
            seen, moved = (pct, mb), time.time()
        extra = f" · {pct} %" if pct else (f" · {mb} MB descargados" if mb else "")
        status = f"Instalando {names.get(app_id, app_id)} ({k + 1} de {total}){extra}"
        libcalamares.job.setprogress((k + pct / 100.0) / total)
    p.wait()
    for line in buf.decode(errors="ignore").replace("\r", "\n").splitlines()[-6:]:
        libcalamares.utils.debug(f"anuraapps [{app_id}] {line}")
    return p.returncode == 0


def save_pending(root, user, pending):
    """Deja la lista en la carpeta del usuario nuevo (suya, para que la vacíe al instalarlas)."""
    if not USER.fullmatch(user or ""):
        libcalamares.utils.warning("anuraapps: sin usuario válido; no quedan apps pendientes")
        return
    rel = f"home/{user}/.local/state/anura"
    path = os.path.join(root, rel)
    os.makedirs(path, exist_ok=True)
    with open(os.path.join(path, "apps-pendientes"), "a", encoding="utf-8") as f:
        for app_id in pending:
            f.write(f"{app_id}\t{names.get(app_id, app_id)}\n")
    libcalamares.utils.target_env_call(["chown", "-R", f"{user}:", f"/home/{user}/.local"])


def run():
    global status
    gs = libcalamares.globalstorage
    when = str(gs.value("anuraAppsWhen") or "none")
    ids = [i for i in str(gs.value("anuraApps") or "").split() if ID.fullmatch(i)]
    labels = str(gs.value("anuraAppNames") or "").split(";")
    names.update({i: (labels[k] if k < len(labels) and labels[k] else i) for k, i in enumerate(ids)})
    if when == "none" or not ids:
        return None
    root = gs.value("rootMountPoint")
    user = str(gs.value("username") or "")
    pending = []

    if when == "now":
        env = dict(os.environ, FLATPAK_USER_DIR=os.path.join(root, "var/lib/flatpak"))
        os.makedirs(env["FLATPAK_USER_DIR"], exist_ok=True)
        status = "Conectando con Flathub"
        libcalamares.job.setprogress(0.0)
        try:
            subprocess.run(["flatpak", "remote-add", "--user", "--if-not-exists", "flathub",
                            "https://dl.flathub.org/repo/flathub.flatpakrepo"], env=env,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
        except Exception as e:  # sin internet: todo queda para el primer inicio
            libcalamares.utils.warning(f"anuraapps: Flathub: {e}")
        failed = 0          # seguidas: sin internet no se prueba una por una
        for k, app_id in enumerate(ids):
            if failed >= 2 or free_bytes(env["FLATPAK_USER_DIR"]) < RESERVE:
                pending.append(app_id)
                continue
            try:
                ok = install_one(app_id, env, k, len(ids))
            except Exception as e:  # nunca romper la instalación por una app
                libcalamares.utils.warning(f"anuraapps: {app_id}: {e}")
                ok = False
            failed = 0 if ok else failed + 1
            if not ok:
                pending.append(app_id)
            libcalamares.job.setprogress((k + 1) / len(ids))
    else:
        pending = ids

    if pending:
        try:
            save_pending(root, user, pending)
        except Exception as e:
            libcalamares.utils.warning(f"anuraapps: no se pudo anotar las apps pendientes: {e}")
    status = "Tus apps están listas" if not pending else "Algunas apps se instalarán al primer inicio"
    return None
