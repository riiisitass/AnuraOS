"""Ratón y teclado virtuales (uinput). Hace falta root; el teclado del sistema se supone latinoamericano."""
import fcntl, os, struct, time

K = dict(supr=111, esc=1, enter=28, super=125, shift=42, ctrl=29, alt=56, tab=15, espacio=57, back=14,
         down=108, up=103, left=105, right=106, f4=62, pausa=201, ac=26)
for i, c in enumerate("1234567890"):
    K[c] = 2 + i
for fila, base in (("qwertyuiop", 16), ("asdfghjkl", 30), ("zxcvbnm", 44)):
    for i, c in enumerate(fila):
        K[c] = base + i
K["ñ"], K["."], K[","], K["-"] = 39, 52, 51, 53
TILDE = dict(zip("áéíóú", "aeiou"))


class Manos:
    def __init__(self, ancho=1920, alto=1080):
        self.fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
        io = lambda n, v: fcntl.ioctl(self.fd, 0x40045500 | n, v)
        for e in (1, 2, 3):
            io(100, e)
        for k in list(range(1, 249)) + [0x110, 0x111]:
            io(101, k)
        for r in (8, 11):
            io(102, r)
        for a in (0, 1):
            io(103, a)
        maximos = [ancho - 1, alto - 1] + [0] * 62
        os.write(self.fd, struct.pack("80sHHHHi", b"anura-prueba", 3, 1, 1, 1, 0)
                 + struct.pack("64i", *maximos) + struct.pack("192i", *[0] * 192))
        fcntl.ioctl(self.fd, 0x5501)
        time.sleep(1)
        self.x, self.y = ancho / 2, alto / 2
        self.ir(self.x + 1, self.y)

    def _ev(self, t, c, v):
        os.write(self.fd, struct.pack("llHHi", 0, 0, t, c, v))

    def _syn(self):
        self._ev(0, 0, 0)

    def ir(self, x, y, seg=0.25):
        x0, y0, n = self.x, self.y, max(2, int(seg * 60))
        for i in range(1, n + 1):
            e = i / n
            e = e * e * (3 - 2 * e)
            self._ev(3, 0, round(x0 + (x - x0) * e))
            self._ev(3, 1, round(y0 + (y - y0) * e))
            self._syn()
            time.sleep(seg / n)
        self.x, self.y = x, y
        time.sleep(0.12)

    def boton(self, abajo, b=0x110):
        self._ev(1, b, int(abajo))
        self._syn()
        time.sleep(0.07)

    def clic(self, x=None, y=None, b=0x110):
        if x is not None:
            self.ir(x, y)
        self.boton(True, b)
        self.boton(False, b)
        time.sleep(0.25)

    def doble(self, x, y):
        self.ir(x, y)
        for _ in range(2):
            self.boton(True)
            self.boton(False)
        time.sleep(0.3)

    def arrastrar(self, x0, y0, x1, y1):
        self.ir(x0, y0)
        self.boton(True)
        time.sleep(0.15)
        self.ir(x1, y1, 0.6)
        time.sleep(0.15)
        self.boton(False)
        time.sleep(0.3)

    def tecla(self, combo):
        ks = [K[n] for n in combo.split("+")]
        for k in ks:
            self._ev(1, k, 1)
            self._syn()
            time.sleep(0.03)
        for k in reversed(ks):
            self._ev(1, k, 0)
            self._syn()
            time.sleep(0.03)

    def escribir(self, texto):
        for c in texto:
            if c in TILDE:
                self.tecla("ac")
                c = TILDE[c]
            self.tecla("espacio" if c == " " else "shift+" + c.lower() if c.isupper() else c)
            time.sleep(0.04)
        time.sleep(0.3)

    def cerrar(self):
        fcntl.ioctl(self.fd, 0x5502)
