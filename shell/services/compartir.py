#!/usr/bin/env python3
# AnuraOS · Compartir por QR: sirve UN archivo en la red local durante unos minutos.
# Uso: compartir.py <archivo> <minutos>
# Escribe en stdout, una por línea:
#   url <dirección>        al empezar
#   bajada <ip>            cada vez que alguien lo descarga
#   error <motivo>         si no se puede compartir
# La dirección lleva un código al azar: sin él, el servidor responde 404.
import http.server
import os
import secrets
import socket
import sys
import threading
import time
import urllib.parse

PUERTO = 53319   # abierto en ufw solo para redes locales (AnuraCompartir)


def salir(motivo):
    print("error " + motivo, flush=True)
    sys.exit(1)


def ip_local():
    # la dirección con la que este equipo sale a la red (no se envía nada)
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))
        ip = s.getsockname()[0]
    except OSError:
        ip = ""
    finally:
        s.close()
    return "" if ip.startswith("127.") else ip


def main():
    if len(sys.argv) < 2 or not os.path.isfile(sys.argv[1]):
        salir("No se encontró el archivo")
    ruta = os.path.abspath(sys.argv[1])
    minutos = float(sys.argv[2]) if len(sys.argv) > 2 else 5
    ip = ip_local()
    if not ip:
        salir("Conéctate a una red Wi-Fi o por cable")
    nombre = os.path.basename(ruta)
    codigo = secrets.token_urlsafe(6)
    camino = "/" + codigo + "/" + urllib.parse.quote(nombre)

    activos = []      # descargas en marcha

    class Manejador(http.server.BaseHTTPRequestHandler):
        timeout = 60      # un celular que se fue de la red no deja la descarga colgada

        def log_message(self, *a):
            pass

        def do_GET(self):
            if self.path != camino:
                self.send_error(404)
                return
            activos.append(1)
            try:
                tam = os.path.getsize(ruta)
                with open(ruta, "rb") as f:
                    self.send_response(200)
                    self.send_header("Content-Type", "application/octet-stream")
                    self.send_header("Content-Length", str(tam))
                    self.send_header("Content-Disposition",
                                     "attachment; filename*=UTF-8''" + urllib.parse.quote(nombre))
                    self.end_headers()
                    while True:
                        b = f.read(1 << 16)
                        if not b:
                            break
                        self.wfile.write(b)
                print("bajada " + self.client_address[0], flush=True)
            except (OSError, ConnectionError):
                pass
            finally:
                activos.pop()

    try:
        srv = http.server.ThreadingHTTPServer((ip, PUERTO), Manejador)
    except OSError:
        salir("Ya se está compartiendo algo con el celular: ciérralo y vuelve a intentar")
    srv.daemon_threads = True
    print("url http://%s:%d%s" % (ip, PUERTO, camino), flush=True)
    reloj = threading.Timer(minutos * 60, srv.shutdown)
    reloj.daemon = True
    reloj.start()

    # si el escritorio se cierra o se reinicia, nadie podría dejar de compartir: se corta solo
    padre = os.getppid()

    def vigilar():
        while os.getppid() == padre:
            time.sleep(1)
        srv.shutdown()
    threading.Thread(target=vigilar, daemon=True).start()
    srv.serve_forever()
    # se acabó el tiempo: no se aceptan descargas nuevas, pero la que va por la mitad termina
    srv.socket.close()
    while activos:
        time.sleep(1)


if __name__ == "__main__":
    main()
