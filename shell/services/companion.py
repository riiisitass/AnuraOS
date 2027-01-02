#!/usr/bin/env python3
# AnuraOS · Tu celular sin instalar nada: una página en la red local, abierta con un QR, para mandar fotos,
# archivos y texto al equipo y manejar la música y el volumen. Solo existe mientras se usa.
#
# Quién entra: la dirección lleva un código al azar (sin él, 404) y además cada celular se aprueba a mano en el
# equipo, comparando un número de 4 cifras. Un celular a la vez. La conexión es HTTP dentro de la red local: no
# va cifrada, por eso dura poco y no permite apagar, escribir ni ver nada del equipo.
#
# Escribe en stdout, una por línea:            Lee de stdin:
#   url <dirección>                              permitir <n>  |  rechazar <n>
#   pide <n> <número> <equipo>                   estado <json>   (lo que suena y el volumen)
#   conectado                                  Si stdin se cierra (el shell murió), termina.
#   archivo <ruta>  |  texto <json>
#   orden <toggle|next|prev|vol> [0-1]
#   fin <motivo>    |  error <motivo>
import http.server
import json
import os
import re
import secrets
import shutil
import signal
import socket
import subprocess
import sys
import threading
import time
import urllib.parse

PUERTO = 53319                 # el mismo de «Compartir por QR»: abierto en ufw solo para redes locales
MAX_ARCHIVO = 8 * 1024 ** 3
RESERVA = 512 * 1024 ** 2      # nunca llenar el disco del todo
MAX_TEXTO = 20000
SIN_APROBAR, SIN_CELULAR, TOPE = 5 * 60, 5 * 60, 60 * 60      # cierres automáticos, en segundos

AQUI = os.path.dirname(os.path.abspath(__file__))
candado = threading.Lock()
salida = threading.Lock()
pedidos = {}                   # n -> {token, ip, num, estado: espera|si|no}
estado = {}
visto = inicio = time.monotonic()
subiendo = 0


def di(t):
    with salida:
        print(t, flush=True)


def terminar(motivo, tipo="fin"):
    di(f"{tipo} {motivo}")
    limpiar()
    os._exit(0)


def ip_local():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))      # no se envía nada
        ip = s.getsockname()[0]
    except OSError:
        ip = ""
    finally:
        s.close()
    return "" if ip.startswith("127.") else ip


def carpeta():
    r = subprocess.run(["xdg-user-dir", "DOWNLOAD"], capture_output=True, text=True).stdout.strip() if shutil.which("xdg-user-dir") else ""
    casa = os.path.expanduser("~")
    if not r or os.path.realpath(r) == os.path.realpath(casa):
        r = os.path.join(casa, "Descargas")
    return os.path.join(r, "Del celular")


DESTINO = carpeta()


def limpiar():
    """Lo que quedó a medias al cerrar."""
    try:
        for n in os.listdir(DESTINO):
            if n.startswith(".anura-") and n.endswith(".parte"):
                os.unlink(os.path.join(DESTINO, n))
    except OSError:
        pass


def nombre_seguro(n):
    """Solo el nombre: sin carpetas, sin ocultos y sin caracteres raros."""
    n = n.replace("\\", "/").split("/")[-1]
    n = re.sub(r"[\x00-\x1f\x7f\u200e\u200f\u202a-\u202e\u2066-\u2069]", "", n).strip().lstrip(".").strip()
    raiz, ext = os.path.splitext(n)
    while len((raiz + ext).encode()) > 200:
        raiz, ext = raiz[:-1], ext[:20]
    return (raiz + ext) or "archivo"


def guardar(parte, nombre):
    """Pone el nombre final sin pisar nada: link() falla si ya existe."""
    raiz, ext = os.path.splitext(nombre)
    for i in range(1, 10000):
        fin = os.path.join(DESTINO, nombre if i == 1 else f"{raiz} ({i}){ext}")
        try:
            os.link(parte, fin)
        except FileExistsError:
            continue
        except OSError:            # discos sin enlaces (exFAT)
            if os.path.lexists(fin):
                continue
            os.rename(parte, fin)
            return fin
        os.unlink(parte)
        return fin
    raise OSError("sin nombre libre")


def modelo(agente):
    if "iPhone" in agente:
        return "iPhone"
    if "iPad" in agente:
        return "iPad"
    return "Android" if "Android" in agente else "Otro equipo"


class Manejador(http.server.BaseHTTPRequestHandler):
    timeout = 30                    # una conexión que no manda nada no se queda abierta
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def responder(self, codigo, cuerpo=b"", tipo="application/json; charset=utf-8"):
        if isinstance(cuerpo, dict):
            cuerpo = json.dumps(cuerpo, ensure_ascii=False).encode()
        if codigo >= 400:
            self.close_connection = True      # puede quedar cuerpo sin leer
        self.send_response(codigo)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(cuerpo)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Security-Policy", "default-src 'none'; style-src 'self' 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")
        if self.close_connection:
            self.send_header("Connection", "close")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(cuerpo)

    def ruta(self):
        """Lo que va después del código, o None si el código o la dirección no son los nuestros."""
        if self.headers.get("Host", "") != SITIO:      # otra web apuntando a este equipo (DNS rebinding)
            return None
        partes = self.path.split("?", 1)[0].split("/", 2)
        if len(partes) != 3 or not secrets.compare_digest(partes[1].encode(), CODIGO.encode()):
            return None
        return partes[2]

    def pedido(self):
        """El pedido de este celular. La clave va en una cabecera propia: otra página no la puede mandar."""
        t = self.headers.get("X-Anura", "")
        with candado:
            for p in pedidos.values():
                if t and p["ip"] == self.client_address[0] and secrets.compare_digest(p["token"].encode(), t.encode("utf-8", "replace")):
                    return p
        return None

    def largo(self, tope):
        t = self.headers.get("Content-Length", "")
        if not t.isascii() or not t.isdigit() or self.headers.get("Transfer-Encoding"):
            self.responder(411, {"error": "Falta el tamaño"})
            return None
        if int(t) > tope:
            self.responder(413, {"error": "Es demasiado grande"})
            return None
        return int(t)

    def do_GET(self):
        global visto
        r = self.ruta()
        if r is None:
            return self.responder(404)
        if r == "":
            return self.responder(200, PAGINA, "text/html; charset=utf-8")
        if r == "tokens.css":
            return self.responder(200, TOKENS_CSS, "text/css; charset=utf-8")
        if r == "estado":
            p = self.pedido()
            if not p:
                return self.responder(403, {"estado": "no"})
            if p["estado"] == "si":
                visto = time.monotonic()
                return self.responder(200, {"estado": "si", **estado})
            return self.responder(200, {"estado": p["estado"]})
        self.responder(404)

    def do_POST(self):
        global visto
        r = self.ruta()
        if r is None:
            return self.responder(404)
        if r == "hola":
            return self.hola()
        p = self.pedido()
        if not p or p["estado"] != "si":
            return self.responder(403, {"error": "Falta permiso"})
        visto = time.monotonic()
        if r == "subir":
            return self.subir()
        if r not in ("texto", "orden"):
            return self.responder(404)
        n = self.largo(MAX_TEXTO * 4 + 100)
        if n is None:
            return
        try:
            d = json.loads(self.rfile.read(n))
            if r == "texto":
                t = d["t"]
                if not isinstance(t, str) or not t.strip() or len(t) > MAX_TEXTO:
                    raise ValueError
                di("texto " + json.dumps(t))
            elif d["o"] in ("toggle", "next", "prev"):
                di("orden " + d["o"])
            elif d["o"] == "vol" and type(d["v"]) in (int, float) and 0 <= d["v"] <= 1:
                di("orden vol %.3f" % d["v"])
            else:
                raise ValueError
        except (ValueError, KeyError, TypeError):
            return self.responder(400, {"error": "No se entendió"})
        self.responder(200, {"ok": True})

    def hola(self):
        if self.largo(0) is None:
            return
        ip = self.client_address[0]
        with candado:
            if any(p["estado"] == "si" for p in pedidos.values()):
                motivo = "Ya hay un celular conectado"
            elif sum(p["estado"] == "espera" for p in pedidos.values()) >= 3 or len(pedidos) >= 12:
                motivo = "Hay demasiados pedidos: cierra la tarjeta en el equipo y vuelve a abrirla"
            else:
                motivo = ""
                # el mismo celular recargó la página: su pedido anterior ya no sirve
                for p in pedidos.values():
                    if p["ip"] == ip and p["estado"] == "espera":
                        p["estado"] = "no"
                n = len(pedidos) + 1
                usados = {p["num"] for p in pedidos.values()}
                num = next(x for x in iter(lambda: "%04d" % secrets.randbelow(10000), None) if x not in usados)
                pedidos[n] = {"token": secrets.token_urlsafe(24), "ip": ip, "num": num, "estado": "espera"}
                token = pedidos[n]["token"]
        if motivo:
            return self.responder(429, {"error": motivo})
        di("pide %d %s %s" % (n, num, modelo(self.headers.get("User-Agent", ""))))
        self.responder(200, {"token": token, "num": num})

    def subir(self):
        global subiendo, visto
        n = self.largo(MAX_ARCHIVO)
        if n is None:
            return
        q = urllib.parse.parse_qs(self.path.partition("?")[2])
        nombre = nombre_seguro(q.get("n", ["archivo"])[0])
        parte = None
        try:
            os.makedirs(DESTINO, exist_ok=True)
            if shutil.disk_usage(DESTINO).free < n + RESERVA:
                return self.responder(507, {"error": "No queda espacio en el equipo"})
            parte = os.path.join(DESTINO, ".anura-%s.parte" % secrets.token_hex(8))
            with candado:
                subiendo += 1
            try:
                with open(os.open(parte, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "wb") as f:
                    falta = n
                    while falta:
                        b = self.rfile.read(min(falta, 1 << 18))
                        if not b:
                            raise ConnectionError
                        f.write(b)
                        falta -= len(b)
                        visto = time.monotonic()
                os.chmod(parte, 0o644)
                fin = guardar(parte, nombre)
                parte = None
            finally:
                with candado:
                    subiendo -= 1
            di("archivo " + fin)
            self.responder(200, {"ok": True})
        except (ConnectionError, TimeoutError):
            self.close_connection = True
        except OSError:
            self.responder(500, {"error": "No se pudo guardar"})
        finally:
            if parte:
                try:
                    os.unlink(parte)
                except OSError:
                    pass


def escuchar():
    """Órdenes del shell."""
    global estado, visto
    for l in sys.stdin:
        c, _, v = l.strip().partition(" ")
        if c == "estado":
            try:
                d = json.loads(v)
                estado = d if isinstance(d, dict) else {}
            except ValueError:
                pass
        elif c in ("permitir", "rechazar") and v.isdigit():
            with candado:
                p = pedidos.get(int(v))
                if not p or p["estado"] != "espera":
                    continue
                p["estado"] = "si" if c == "permitir" else "no"
                if c == "permitir":       # uno a la vez: el resto queda fuera
                    visto = time.monotonic()
                    for o in pedidos.values():
                        if o["estado"] == "espera":
                            o["estado"] = "no"
            if c == "permitir":
                di("conectado")
    limpiar()
    os._exit(0)


def vigilar():
    while True:
        time.sleep(2)
        ahora = time.monotonic()
        if subiendo:
            continue
        aprobado = any(p["estado"] == "si" for p in pedidos.values())
        if not aprobado and ahora - inicio > SIN_APROBAR:
            terminar("Se acabó el tiempo")
        if aprobado and ahora - visto > SIN_CELULAR:
            terminar("El celular se fue")
        if ahora - inicio > TOPE:
            terminar("Pasó una hora")


class Servidor(http.server.ThreadingHTTPServer):
    daemon_threads = True

    def handle_error(self, *a):
        pass


if __name__ == "__main__":
    with open(os.path.join(AQUI, "companion.html"), "rb") as h:
        PAGINA = h.read()
    _tok = os.path.join(AQUI, "..", "..", "assets", "tokens", "anura-tokens.css")
    TOKENS_CSS = open(_tok, "rb").read() if os.path.exists(_tok) else b""
    ip = ip_local()
    if not ip:
        terminar("Conéctate a una red Wi-Fi o por cable", "error")
    SITIO, CODIGO = f"{ip}:{PUERTO}", secrets.token_urlsafe(9)
    try:
        srv = Servidor((ip, PUERTO), Manejador)
    except OSError:
        terminar("Ya se está compartiendo algo con el celular: ciérralo y vuelve a intentar", "error")
    def cerrar(*_):
        limpiar()
        os._exit(0)
    signal.signal(signal.SIGTERM, cerrar)
    limpiar()
    di(f"url http://{SITIO}/{CODIGO}/")
    threading.Thread(target=vigilar, daemon=True).start()
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    escuchar()
