#!/usr/bin/env python3
"""Pruebas de interacción del escritorio de AnuraOS: ventanas, foco, teclado, widgets y paneles.

Mueve un ratón y un teclado de verdad (uinput) dentro de una sesión abierta y comprueba qué recibió cada ventana.
SOLO para una máquina virtual o la sesión en vivo: cierra las ventanas abiertas.

    sudo env XDG_RUNTIME_DIR=/run/user/1000 HYPRLAND_INSTANCE_SIGNATURE=$HYPRLAND_INSTANCE_SIGNATURE \\
        python3 tests/interaccion/probar.py [grupo…]        (sin grupos: todos)
Sale 1 si algo falla. Desde Windows o Linux con la VM de pruebas: tests/interaccion/README.md"""
import json, os, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from manos import Manos

AQUI = os.path.dirname(os.path.abspath(__file__))
UID = int(os.path.basename(os.environ["XDG_RUNTIME_DIR"]))
BARRA = 38
fallas, hechas = [], 0


def sh(*a, t=10):
    try:
        return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout
    except subprocess.TimeoutExpired:
        return ""


def hc(*a):
    return sh("hyprctl", *a)


def j(que):
    try:
        return json.loads(hc("-j", que))
    except ValueError:
        return {}


def lua(x):
    hc("dispatch", x)


def lanzar(orden):
    lua('hl.dsp.exec_cmd("%s")' % orden.replace("\\", "\\\\").replace('"', '\\"'))


def pantalla():
    """El zócalo de Wayland de la sesión (sin él, qs no encuentra el escritorio)."""
    return next((f for f in sorted(os.listdir(os.environ["XDG_RUNTIME_DIR"])) if f.startswith("wayland-") and not f.endswith(".lock")), "wayland-1")


def bloqueada():
    return bool(sh("pgrep", "-x", "hyprlock")) or (j("locked") or {}).get("locked", False)


def ipc(*a):
    """Le habla al escritorio como el usuario de la sesión."""
    casa = sh("getent", "passwd", str(UID)).split(":")[5]
    return sh("setpriv", f"--reuid={UID}", f"--regid={UID}", "--clear-groups", "env", f"HOME={casa}",
              f"WAYLAND_DISPLAY={pantalla()}", "qs", "-p", f"{casa}/.config/anura/shell/shell.qml", "ipc", "call", *a)


def espera(f, seg=8):
    fin = time.monotonic() + seg
    while time.monotonic() < fin:
        r = f()
        if r:
            return r
        time.sleep(0.15)
    return f()


def ok(cond, que, nota=""):
    global hechas
    hechas += 1
    print(("bien   " if cond else "FALLA  ") + que + ("" if cond or not nota else f"  [{nota}]"), flush=True)
    if not cond:
        fallas.append(que)
    return bool(cond)


def ventana(clase):
    return next((c for c in j("clients") or [] if c["class"] == clase), None)


def activa():
    return (j("activewindow") or {}).get("class", "")


class Testigo:
    """Terminal que anota lo que recibe."""

    def __init__(self, nombre, x=None, y=None, w=700, h=420):
        self.c, self.f = "prueba-" + nombre, f"/tmp/prueba-{nombre}.log"
        if os.path.exists(self.f):
            os.remove(self.f)
        lanzar(f"kitty --class {self.c} python3 {AQUI}/ojo.py {self.f}")
        espera(lambda: os.path.exists(self.f) and "listo" in self.leer(), 25)
        time.sleep(0.9)                     # encajar, tamaño recordado y foco (anura-ventana vigilar)
        if x is not None:
            self.poner(x, y, w, h)

    def leer(self):
        with open(self.f, encoding="utf-8") as f:
            return f.read()

    def poner(self, x, y, w, h):
        v = f"window = 'class:^({self.c})$'"
        lua(f"hl.dsp.window.resize({{ x = {w}, y = {h}, relative = false, {v} }})")
        lua(f"hl.dsp.window.move({{ x = {x}, y = {y}, relative = false, {v} }})")
        time.sleep(0.5)

    @property
    def g(self):
        v = ventana(self.c)
        return (*v["at"], *v["size"]) if v else None

    def limpiar(self):
        with open(self.f, "r+", encoding="utf-8") as f:
            f.truncate(0)

    def texto(self):
        return "".join(l[2:] for l in self.leer().replace("\0", "").split("\n") if l.startswith("t "))

    def clics(self):
        return sum(l.startswith("c ") for l in self.leer().replace("\0", "").split("\n"))

    def boton(self, cual):
        x, y, w, _ = self.g
        return x + w - {"x": 23, "max": 51, "min": 79}[cual], y - BARRA // 2


def cerrar_todo():
    ipc("overlay", "close")
    for c in j("clients") or []:
        lua(f"hl.dsp.window.close({{ window = 'address:{c['address']}' }})")
    espera(lambda: not j("clients"), 6)
    for c in j("clients") or []:
        lua(f"hl.dsp.window.kill({{ window = 'address:{c['address']}' }})")
    time.sleep(0.3)


def recibe(m, t, palabra, que):
    """Lo que se escribe ahora llega a esa ventana, entero y solo ahí."""
    t.limpiar()
    m.escribir(palabra)
    espera(lambda: palabra in t.texto(), 3)
    return ok(t.texto() == palabra, que, f"llegó «{t.texto()}», activa {activa()}")


def cerca(a, b, tol=4):
    return a is not None and b is not None and all(abs(p - q) <= tol for p, q in zip(a, b))


# ── grupos ──
def ventanas(m):
    a = Testigo("a", 300, 250)
    recibe(m, a, "uno", "una ventana nueva recibe el teclado sin hacerle clic")
    recibe(m, a, "camión ñandú", "tildes y ñ")
    g = a.g
    m.arrastrar(g[0] + 200, g[1] - 19, g[0] + 420, g[1] + 81)
    ok(cerca(a.g, (g[0] + 220, g[1] + 100, g[2], g[3]), 12), "arrastrar la barra mueve la ventana sin cambiar su tamaño", f"{g} → {a.g}")
    g = a.g
    m.arrastrar(g[0] + g[2] + 3, g[1] + g[3] + 3, g[0] + g[2] + 123, g[1] + g[3] + 63)
    n = a.g
    ok(cerca(n[:2], g[:2]) and n[2] - g[2] > 80 and n[3] - g[3] > 35, "arrastrar la esquina cambia el tamaño", f"{g} → {n}")
    a.poner(300, 100, 700, 420)
    g = a.g
    m.arrastrar(g[0] + 350, g[1] + g[3] + 4, g[0] + 350, 950)
    ok(a.g[1] + a.g[3] > 935, "se puede estirar hasta el dock", f"abajo en {a.g[1] + a.g[3]}")
    a.poner(300, 250, 700, 420)
    g = a.g
    m.clic(*a.boton("max"))
    time.sleep(0.7)
    ok(ventana(a.c)["fullscreen"] == 1, "□ maximiza")
    recibe(m, a, "max", "maximizada sigue escribiendo")
    x, y, w, _ = a.g
    m.clic(x + w - 51, max(y - 19, 5))
    time.sleep(0.7)
    ok(ventana(a.c)["fullscreen"] == 0 and cerca(a.g, g), "□ otra vez la devuelve a su sitio", f"{g} → {a.g}")
    m.doble(g[0] + 200, g[1] - 19)
    time.sleep(0.9)
    ok(ventana(a.c)["fullscreen"] == 1, "doble clic en la barra maximiza")
    m.tecla("super+up")
    time.sleep(0.7)
    ok(cerca(a.g, g), "Super + ↑ la restaura", f"{a.g}")

    b = Testigo("b", 600, 400)
    ok(activa() == b.c, "la segunda ventana queda activa")
    a.limpiar(), b.limpiar()
    m.clic(800, 500)                                    # zona donde se tapan
    ok(b.clics() == 1 and a.clics() == 0, "el clic en la zona tapada es de la de arriba", f"a {a.clics()} b {b.clics()}")
    m.clic(340, 300)
    ok(activa() == a.c, "clic en la de atrás la activa")
    a.limpiar(), b.limpiar()
    m.clic(800, 500)
    ok(a.clics() == 1 and b.clics() == 0, "y pasa adelante", f"a {a.clics()} b {b.clics()}")
    recibe(m, a, "dos", "y recibe el teclado")
    m.ir(1200, 780)
    recibe(m, a, "tres", "pasar el ratón por otra ventana no se lleva el teclado")
    m.clic(b.g[0] + 500, b.g[1] - 19)
    ok(activa() == b.c, "clic en la barra de título activa la ventana")
    m.tecla("alt+tab")
    time.sleep(1.2)
    ok(activa() == a.c, "Alt + Tab cambia a la anterior", activa())
    recibe(m, a, "cuatro", "tras Alt + Tab se puede escribir")
    m.tecla("alt+tab")
    m.tecla("alt+tab")
    time.sleep(1.2)
    ok(activa() == a.c, "dos Alt + Tab seguidos: va y vuelve", activa())
    m.clic(*a.boton("min"))
    time.sleep(0.9)
    ok("special" in ventana(a.c)["workspace"]["name"], "− minimiza")
    recibe(m, b, "cinco", "al minimizar, la de atrás recibe el teclado")
    m.tecla("super+d")
    time.sleep(1.2)
    ok("special" in ventana(b.c)["workspace"]["name"], "Super + D muestra el escritorio")
    m.tecla("super+d")
    time.sleep(1.2)
    ok("special" not in ventana(b.c)["workspace"]["name"], "Super + D otra vez las trae")
    recibe(m, b, "seis", "y se puede seguir escribiendo")
    m.clic(*b.boton("x"))
    ok(espera(lambda: not ventana(b.c), 4), "× cierra la ventana")
    ok(ventana(a.c), "× no cierra ninguna otra")


def acople(m):
    a = Testigo("a", 400, 300)
    g = a.g
    m.tecla("super+left")
    time.sleep(0.9)
    i = a.g
    ok(i[0] < 20 and 900 < i[2] < 960, "Super + ← la acopla a la izquierda", str(i))
    ok(i[1] - BARRA >= 40 and i[1] + i[3] > 940, "ocupa todo el alto libre", str(i))
    m.tecla("super+left")
    time.sleep(0.9)
    ok(cerca(a.g, g), "Super + ← otra vez la devuelve", f"{g} → {a.g}")
    m.tecla("super+right")
    time.sleep(0.9)
    ok(a.g[0] > 940, "Super + → a la derecha", str(a.g))
    m.tecla("super+shift+up")
    time.sleep(0.9)
    ok(a.g[0] > 940 and a.g[3] < 470, "Super + Mayús + ↑ a la esquina", str(a.g))
    recibe(m, a, "zona", "acoplada sigue escribiendo")
    m.tecla("super+c")
    time.sleep(0.9)
    x, _, w, _ = a.g
    ok(abs(x + w / 2 - 960) < 8, "Super + C la centra", str(a.g))


def capas(m):
    a = Testigo("a", 600, 300)
    recibe(m, a, "uno", "teclado al empezar")
    m.ir(150, 700)
    recibe(m, a, "dos", "pasar el ratón por el fondo no roba el teclado")
    m.clic(960, 24)                                      # isla
    time.sleep(1.2)
    a.limpiar()
    m.tecla("esc")
    time.sleep(0.9)
    ok("␛" not in a.texto(), "Esc que cierra un panel no le llega a la ventana", a.texto())
    recibe(m, a, "tres", "al cerrar un panel con Esc la ventana recupera el teclado")
    for panel in ("launcher", "control", "clipboard", "network", "volume", "keys", "dashboard"):
        ipc("overlay", "open", panel)
        time.sleep(1.1)
        a.limpiar()
        m.escribir("zz")
        dentro = a.texto()
        m.clic(620, 860)                                 # fuera de la tarjeta
        time.sleep(0.6)
        ok(not dentro and a.clics() == 0, f"con «{panel}» abierto nada pasa a la ventana", f"«{dentro}», {a.clics()} clics")
        ipc("overlay", "close")
        time.sleep(0.6)
        recibe(m, a, "ya", f"tras «{panel}» se puede escribir")
    a.poner(600, 60 + BARRA, 1000, 500)
    ipc("toast", "send", "Prueba", "un aviso encima de la ventana")
    time.sleep(1.2)
    recibe(m, a, "aviso", "un aviso no roba el teclado")
    m.clic(120, 700)
    time.sleep(0.4)
    m.clic(900, 400)
    time.sleep(0.4)
    recibe(m, a, "cuatro", "tras un clic en el fondo, un clic en la ventana le devuelve el teclado")


def widgets(m):
    """Cada widget: un clic no pasa a lo de atrás ni quita el teclado (salvo los que escriben)."""
    a = Testigo("a", 900, 480)
    capas_w = [c for mon in (j("layers") or {}).values() for n in mon["levels"].values() for c in n if c["namespace"] == "anura-widgets"]
    print(f"       widgets a la vista: {len(capas_w)}")
    for c in capas_w:
        if c["w"] >= 1900:
            continue
        x, y = c["x"] + c["w"] / 2, c["y"] + 14
        g = a.g
        if g[0] - 4 < x < g[0] + g[2] + 4 and g[1] - BARRA - 4 < y < g[1] + g[3] + 4:
            continue                                    # tapado por la ventana
        a.limpiar()
        m.clic(x, y)
        time.sleep(0.5)
        ok(a.clics() == 0, f"el clic en el widget de {c['x']},{c['y']} no pasa a la ventana")
        ok(activa() in (a.c, ""), f"clic en el widget de {c['x']},{c['y']} no activa otra ventana", activa())
        m.clic(a.g[0] + 300, a.g[1] + 200)
        time.sleep(0.4)
        recibe(m, a, "wid", f"tras el widget de {c['x']},{c['y']} la ventana recupera el teclado con un clic")


def notas(m):
    """Los widgets que sí escriben (hace falta tener puesto el de Notas): toman el teclado con un clic y lo sueltan."""
    casa = sh("getent", "passwd", str(UID)).split(":")[5]
    guardado = f"{casa}/.local/state/anura/desk.json"
    leer = lambda: json.load(open(guardado, encoding="utf-8"))
    n = next((w for w in leer().get("widgets", []) if w["id"] == "notes"), None)
    if not n:
        print("       sin widget de Notas: no se prueba")
        return
    a = Testigo("a", 1150, 480, 600, 380)
    antes = leer().get("notes", "")
    m.clic(n["x"] + 150, n["y"] + 110)
    time.sleep(0.5)
    a.limpiar()
    m.escribir("nota")
    ok(espera(lambda: leer().get("notes", "") != antes and "nota" in leer()["notes"], 5), "se puede escribir en el widget Notas", leer().get("notes", ""))
    ok(a.texto() == "", "y no le llega a la ventana", a.texto())
    m.clic(1400, 650)
    recibe(m, a, "vuelta", "al volver a la ventana, el teclado es de ella")


def modojuego(m):
    foco = lambda: hc("getoption", "misc:focus_on_activate").split("\n")[0].split()[-1:] in (["true"], ["1"])
    ok(foco(), "normal: un enlace puede traer el navegador al frente")
    ipc("gamemode", "toggle")
    ok(espera(lambda: not foco(), 6), "Modo Juego: nada pasa al frente solo")
    hc("reload")
    time.sleep(2)
    ok(espera(lambda: not foco(), 5), "y sigue así tras recargar Hyprland")
    ipc("gamemode", "toggle")
    ok(espera(foco, 6), "al salir vuelve a lo normal")


def juego(m):
    j_ = Testigo("juego", 300, 250)
    m.tecla("super+f")
    time.sleep(1)
    ok(ventana(j_.c)["fullscreen"] == 2, "Super + F: pantalla completa")
    recibe(m, j_, "wasd", "a pantalla completa recibe el teclado")
    j_.limpiar()
    m.clic(960, 6)
    m.clic(960, 1072)
    m.clic(6, 540)
    ok(j_.clics() == 3, "los clics en los bordes son del juego, no de la barra ni del dock", str(j_.clics()))
    recibe(m, j_, "wasd", "y no pierde el teclado")
    ipc("toast", "send", "Prueba", "aviso en plena partida")
    time.sleep(1)
    recibe(m, j_, "wasd", "un aviso no le quita el teclado")
    m.tecla("alt+tab")
    time.sleep(1)
    m.tecla("esc")
    time.sleep(0.5)
    recibe(m, j_, "wasd", "Alt + Tab sin otra ventana no lo deja sin teclado")
    b = Testigo("b")
    ok(ventana(j_.c)["fullscreen"] == 2, "abrir otra ventana no saca al juego de pantalla completa")
    m.tecla("alt+tab")
    time.sleep(1.2)
    recibe(m, j_, "wasd", "al volver al juego recibe el teclado")
    b.limpiar(), j_.limpiar()
    m.clic(b.g[0] + 300, b.g[1] + 200)
    ok(j_.clics() == 1 and b.clics() == 0, "y la otra ya no queda delante del juego", f"juego {j_.clics()} otra {b.clics()}")
    lua(f"hl.dsp.window.close({{ window = 'class:^({b.c})$' }})")
    time.sleep(0.8)
    recibe(m, j_, "wasd", "al cerrarse la otra, sigue el juego")
    m.tecla("super+f")
    time.sleep(1)
    ok(ventana(j_.c)["fullscreen"] == 0, "Super + F sale de pantalla completa")


def muchas(m):
    """Programador: varias terminales a la vez."""
    ts = [Testigo(f"n{i}") for i in range(6)]
    sitios = {t.g[:2] for t in ts}
    ok(len(sitios) == len(ts), "las terminales nuevas no quedan exactamente una sobre otra", f"{len(sitios)} sitios para {len(ts)}")
    recibe(m, ts[-1], "ult", "la última abierta recibe el teclado")
    for t in reversed(ts[1:]):
        m.tecla("super+q")
        espera(lambda: not ventana(t.c), 4)
    ok([bool(ventana(t.c)) for t in ts] == [True] + [False] * 5, "Super + Q las cierra en orden, de a una")
    recibe(m, ts[0], "pri", "la primera vuelve a recibir el teclado")
    m.tecla("super+2")
    time.sleep(0.8)
    otra = Testigo("otra")
    recibe(m, otra, "dos", "en otro escritorio se puede escribir")
    m.tecla("super+1")
    time.sleep(0.8)
    recibe(m, ts[0], "uno", "al volver al primero, la ventana de ahí recibe el teclado")


def titulos(m):
    """Qué título se trata como diálogo de archivos (900×600) y cuál no."""
    for i, (t, dialogo) in enumerate((("OpenTTD", False), ("OpenRGB", False), ("Savegame Manager", False), ("Abrir archivo", True), ("Guardar", True), ("Save As…", True))):
        lanzar(f"kitty --class prueba-t{i} --title '{t}' -o initial_window_width=700 -o initial_window_height=420 -o remember_window_size=no sleep 30")
        v = espera(lambda: ventana(f"prueba-t{i}"), 20)
        time.sleep(0.8)
        v = ventana(f"prueba-t{i}") or v
        ok(v and (v["size"] == [900, 600]) == dialogo, f"«{t}» {'es' if dialogo else 'no es'} un diálogo de archivos", str(v and v["size"]))
        cerrar_todo()


def apps(m):
    """Uso común y programación: escribir en apps de verdad (el título de la ventana dice qué recibieron)."""
    pagina = "/tmp/prueba-escribir.html"
    with open(pagina, "w", encoding="utf-8") as f:
        f.write("<meta charset=utf-8><title>vacío</title><textarea style='position:fixed;inset:0;width:100%;height:100%' "
                "oninput='document.title=\"T:\"+this.value'></textarea>")
    os.chmod(pagina, 0o644)
    for orden, clase in ((f"librewolf --new-window file://{pagina}", "librewolf"), ("gnome-text-editor --new-window", "org.gnome.TextEditor")):
        nombre = orden.split()[0]
        lanzar(orden)
        v = espera(lambda: ventana(clase), 60)
        if not ok(v, f"{nombre} abre"):
            continue
        titulo = lambda: (ventana(clase) or {}).get("title", "")
        espera(lambda: clase != "librewolf" or "vacío" in titulo(), 60)     # la primera vez tarda en mostrar la página
        time.sleep(3)
        v = ventana(clase)
        cx, cy = v["at"][0] + v["size"][0] / 2, v["at"][1] + v["size"][1] * 0.6
        m.clic(cx, cy)
        m.escribir("primera")
        ok(espera(lambda: "primera" in titulo(), 6), f"{nombre}: se puede escribir", titulo())
        m.clic(60, 700)                                 # fondo
        time.sleep(0.5)
        m.clic(cx, cy)
        time.sleep(0.4)
        m.escribir("segunda")
        ok(espera(lambda: "primerasegunda" in titulo(), 6), f"{nombre}: también después de tocar el escritorio", titulo())
        ipc("overlay", "open", "launcher")
        time.sleep(1.2)
        m.escribir("sober")
        ipc("overlay", "close")
        time.sleep(0.8)
        m.escribir("tercera")
        ok(espera(lambda: "primerasegundatercera" in titulo(), 6), f"{nombre}: y después del lanzador, sin otro clic", titulo())
        cerrar_todo()


def atajos(m):
    """Ninguna combinación con dos acciones (las que no se consumen acompañan a otra a propósito)."""
    vistos, dobles = set(), []
    for b in j("binds") or []:
        if b.get("non_consuming") or b.get("mouse"):
            continue
        k = (b.get("submap"), b["modmask"], str(b.get("key") or b.get("keycode")).lower(), b.get("release"))
        dobles += [k] if k in vistos else []
        vistos.add(k)
    ok(len(vistos) > 40, f"atajos cargados: {len(vistos)}")
    ok(not dobles, "ninguna combinación repetida", str(dobles))


def main():
    todos = {f.__name__: f for f in (ventanas, acople, capas, widgets, notas, juego, modojuego, muchas, titulos, apps, atajos)}
    pedidos = sys.argv[1:] or list(todos)
    if bloqueada() or not all(m.get("dpmsStatus", True) for m in j("monitors")):
        sys.exit("La sesión está bloqueada o con la pantalla apagada: así la prueba no mide nada.")
    if not any(c["namespace"] == "anura-bar" for mon in j("layers").values() for n in mon["levels"].values() for c in n):
        sys.exit("El escritorio (anura-shell) no está corriendo.")
    m = Manos(*[int(v) for v in (j("monitors")[0]["width"], j("monitors")[0]["height"])])
    try:
        for n in pedidos:
            print(f"── {n}", flush=True)
            cerrar_todo()
            try:
                todos[n](m)
            except Exception as e:
                ok(False, f"{n}: la prueba se cortó", repr(e))
        cerrar_todo()
    finally:
        m.cerrar()
    print(f"{hechas - len(fallas)} de {hechas} bien")
    return bool(fallas)


if __name__ == "__main__":
    sys.exit(main())
