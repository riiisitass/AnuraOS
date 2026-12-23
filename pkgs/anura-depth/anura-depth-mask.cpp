// anura-depth-mask: recorta el personaje de un fondo para el efecto profundidad del reloj.
//
//   anura-depth-mask [--modelo u2netp|isnet-anime] [--forzar] [--salida DIR] <fondo>
//
// Corre una sola vez por fondo, en el equipo y sin internet. Deja en ~/.cache/anura/depth:
//   <hash>.png   el personaje con fondo transparente, con las mismas proporciones que el fondo
//   <hash>.json  { compatible, motivo, modelo, ancho, alto, columnas, filas, grilla }
// e imprime ese mismo JSON. La grilla dice cuánto ocupa el personaje en cada celda del fondo ('0' nada,
// '9' todo): con ella el shell decide si la hora se lee en cualquier posición sin repetir el recorte.
#include <onnxruntime_cxx_api.h>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <stdexcept>
#include <sys/resource.h>
#include <thread>
#include <vector>

using Plane = std::vector<float>;

struct Model { const char* name; int side; float mean[3], std[3]; };
static const Model kModels[] = {
    { "u2netp", 320, { 0.485f, 0.456f, 0.406f }, { 0.229f, 0.224f, 0.225f } },
    { "isnet-anime", 1024, { 0.485f, 0.456f, 0.406f }, { 1.f, 1.f, 1.f } },
};
constexpr int kCols = 96, kRows = 54;

static QString userModels() { return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/anura/modelos"; }
static QString modelPath(const Model& m) {
    for (const QString& d : { userModels(), QStringLiteral("/usr/share/anura-depth") }) {
        const QString p = d + "/" + m.name + ".onnx";
        if (QFileInfo(p).isReadable()) return p;
    }
    return {};
}

// media en una ventana cuadrada de radio r, en tiempo constante por píxel
static Plane box(const Plane& s, int w, int h, int r) {
    Plane t(s.size()), o(s.size());
    for (int y = 0; y < h; y++) {
        double a = 0; int n = 0;
        for (int x = 0; x < std::min(w, r); x++) { a += s[y * w + x]; n++; }
        for (int x = 0; x < w; x++) {
            if (x + r < w) { a += s[y * w + x + r]; n++; }
            if (x - r - 1 >= 0) { a -= s[y * w + x - r - 1]; n--; }
            t[y * w + x] = float(a / n);
        }
    }
    for (int x = 0; x < w; x++) {
        double a = 0; int n = 0;
        for (int y = 0; y < std::min(h, r); y++) { a += t[y * w + x]; n++; }
        for (int y = 0; y < h; y++) {
            if (y + r < h) { a += t[(y + r) * w + x]; n++; }
            if (y - r - 1 >= 0) { a -= t[(y - r - 1) * w + x]; n--; }
            o[y * w + x] = float(a / n);
        }
    }
    return o;
}

static Plane resizePlane(const Plane& s, int sw, int sh, int w, int h) {
    Plane o(size_t(w) * h);
    for (int y = 0; y < h; y++) {
        const float fy = std::clamp((y + 0.5f) * sh / h - 0.5f, 0.f, float(sh - 1));
        const int y0 = int(fy), y1 = std::min(sh - 1, y0 + 1); const float ty = fy - y0;
        for (int x = 0; x < w; x++) {
            const float fx = std::clamp((x + 0.5f) * sw / w - 0.5f, 0.f, float(sw - 1));
            const int x0 = int(fx), x1 = std::min(sw - 1, x0 + 1); const float tx = fx - x0;
            o[size_t(y) * w + x] = (s[y0 * sw + x0] * (1 - tx) + s[y0 * sw + x1] * tx) * (1 - ty)
                                 + (s[y1 * sw + x0] * (1 - tx) + s[y1 * sw + x1] * tx) * ty;
        }
    }
    return o;
}

// filtro guiado (He et al.): pega el borde borroso de la máscara al contorno real de la foto
static Plane guided(const Plane& I, const Plane& p, int w, int h, int r, float eps) {
    Plane Ip(I.size()), II(I.size());
    for (size_t i = 0; i < I.size(); i++) { Ip[i] = I[i] * p[i]; II[i] = I[i] * I[i]; }
    const Plane mI = box(I, w, h, r), mp = box(p, w, h, r), mIp = box(Ip, w, h, r), mII = box(II, w, h, r);
    Plane a(I.size()), b(I.size());
    for (size_t i = 0; i < I.size(); i++) {
        a[i] = (mIp[i] - mI[i] * mp[i]) / (mII[i] - mI[i] * mI[i] + eps);
        b[i] = mp[i] - a[i] * mI[i];
    }
    const Plane ma = box(a, w, h, r), mb = box(b, w, h, r);
    Plane o(I.size());
    for (size_t i = 0; i < I.size(); i++) o[i] = std::clamp(ma[i] * I[i] + mb[i], 0.f, 1.f);
    return o;
}

// una pasada del modelo: probabilidad (0..1) de cada píxel de S×S. Sin estirar al máximo como hacen otros
// programas: en un paisaje el máximo es bajo, y estirarlo inventaría un personaje
static Plane infer(const Model& m, const QImage& img) {
    const int S = m.side;
    const QImage in = img.scaled(S, S, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_RGB888);
    int top = 1;
    for (int y = 0; y < S; y++) { const uchar* l = in.constScanLine(y); for (int x = 0; x < S * 3; x++) top = std::max(top, int(l[x])); }
    Plane input(size_t(3) * S * S);
    for (int y = 0; y < S; y++) {
        const uchar* l = in.constScanLine(y);
        for (int x = 0; x < S; x++)
            for (int c = 0; c < 3; c++) input[size_t(c) * S * S + size_t(y) * S + x] = (float(l[x * 3 + c]) / top - m.mean[c]) / m.std[c];
    }
    Ort::Env env(ORT_LOGGING_LEVEL_ERROR, "anura-depth");
    Ort::SessionOptions so;
    so.SetIntraOpNumThreads(std::max(1u, std::thread::hardware_concurrency() / 2));
    so.SetGraphOptimizationLevel(ORT_ENABLE_ALL);
    so.DisableCpuMemArena();   // se usa una vez: no vale la pena reservar de más
    Ort::Session session(env, modelPath(m).toLocal8Bit().constData(), so);
    Ort::AllocatorWithDefaultOptions al;
    const auto inName = session.GetInputNameAllocated(0, al), outName = session.GetOutputNameAllocated(0, al);
    const char *ins[] = { inName.get() }, *outs[] = { outName.get() };
    const int64_t dims[] = { 1, 3, S, S };
    const auto mem = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
    Ort::Value t = Ort::Value::CreateTensor<float>(mem, input.data(), input.size(), dims, 4);
    auto res = session.Run(Ort::RunOptions { nullptr }, ins, &t, 1, outs, 1);
    const auto shape = res[0].GetTensorTypeAndShapeInfo().GetShape();
    if (shape.size() != 4 || shape[2] != S || shape[3] != S) throw std::runtime_error("el modelo respondió algo inesperado");
    const float* d = res[0].GetTensorData<float>();
    return Plane(d, d + size_t(S) * S);
}

// la caché guarda los últimos 40 fondos
static void prune(const QString& dir) {
    const QFileInfoList l = QDir(dir).entryInfoList({ "*.json" }, QDir::Files, QDir::Time);
    for (int i = 40; i < l.size(); i++) {
        QFile::remove(l[i].filePath());
        QFile::remove(dir + "/" + l[i].completeBaseName() + ".png");
    }
}

static int fail(const char* m) { std::fprintf(stderr, "anura-depth-mask: %s\n", m); return 1; }

int main(int argc, char** argv) try {
    QString file, want, out = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/anura/depth";
    bool force = false;
    for (int i = 1; i < argc; i++) {
        const QString a = QString::fromLocal8Bit(argv[i]);
        if (a == "--modelo" && i + 1 < argc) want = argv[++i];
        else if (a == "--salida" && i + 1 < argc) out = QString::fromLocal8Bit(argv[++i]);
        else if (a == "--forzar") force = true;
        else file = a;
    }
    if (file.isEmpty()) return fail("uso: anura-depth-mask [--modelo u2netp|isnet-anime] [--forzar] <fondo>");

    // sin pedir uno: el mejor que haya (el grande solo está si el usuario lo descargó) y, si no ve a nadie, el
    // otro: isnet-anime conoce personajes dibujados pero se le escapan personas reales que u2netp sí recorta
    std::vector<const Model*> models;
    for (const Model& m : kModels)
        if ((want.isEmpty() || want == m.name) && !modelPath(m).isEmpty()) models.insert(models.begin(), &m);
    if (models.empty()) return fail("no se encontró el modelo");

    QFile f(file);
    if (!f.open(QIODevice::ReadOnly)) return fail("no se puede leer el fondo");
    QCryptographicHash sha(QCryptographicHash::Sha256);
    if (!sha.addData(&f)) return fail("no se puede leer el fondo");
    const QString base = out + "/" + QString::fromLatin1(sha.result().toHex().left(24));

    if (!force) {
        QFile j(base + ".json");
        if (j.open(QIODevice::ReadOnly)) {
            const QByteArray t = j.readAll();
            const QJsonObject o = QJsonDocument::fromJson(t).object();
            if (o["modelo"].toString() == models.front()->name && o["version"].toInt() == 1
                && (!o["compatible"].toBool() || QFileInfo::exists(base + ".png"))) { std::fwrite(t.data(), 1, t.size(), stdout); return 0; }
        }
    }

    setpriority(PRIO_PROCESS, 0, 15);   // nunca le quita fluidez al escritorio
    QImageReader reader(file);
    reader.setAutoTransform(true);
    QImage img = reader.read();
    if (img.isNull()) return fail("formato de imagen no reconocido");
    if (std::max(img.width(), img.height()) > 2560) img = img.scaled(2560, 2560, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    img = img.convertToFormat(QImage::Format_RGB888);
    const int W = img.width(), H = img.height();

    Plane gray(size_t(W) * H);
    for (int y = 0; y < H; y++) {
        const uchar* l = img.constScanLine(y);
        for (int x = 0; x < W; x++) gray[size_t(y) * W + x] = (0.299f * l[x * 3] + 0.587f * l[x * 3 + 1] + 0.114f * l[x * 3 + 2]) / 255.f;
    }
    Plane mask;
    QString why, used;
    double area = 0; float peak = 0;
    for (const Model* m : models) {
        mask = infer(*m, img);
        used = m->name;
        peak = *std::max_element(mask.begin(), mask.end());
        mask = resizePlane(mask, m->side, m->side, W, H);
        mask = guided(gray, mask, W, H, std::max(2, int(std::lround(std::max(W, H) / float(m->side) * 1.6f))), 1e-3f);
        // los grises tenues son dudas del modelo: fuera, y lo casi seguro queda opaco
        area = 0;
        const int band = W / 100 + 1;
        int left = 0, right = 0;
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++) {
                float& v = mask[size_t(y) * W + x];
                v = std::clamp((v - 0.12f) / 0.76f, 0.f, 1.f); v = v * v * (3 - 2 * v);
                area += v;
                if (v > 0.5f) { left += x < band; right += x >= W - band; }
            }
        area /= double(W) * H;
        const int touch = band * H / 40;   // toca el costado en más de 1/40 del alto
        if (peak < 0.6f || area < 0.015) why = "sin personaje";
        else if (area > 0.8) why = "ocupa casi todo el fondo";
        // de lado a lado es un horizonte (montañas, rocas), no alguien
        else if (left > touch && right > touch && area < 0.6) why = "paisaje";
        else why.clear();
        if (why.isEmpty()) break;
    }

    QByteArray grid(kCols * kRows, '0');
    for (int r = 0; r < kRows; r++)
        for (int c = 0; c < kCols; c++) {
            const int x0 = c * W / kCols, x1 = std::max(x0 + 1, (c + 1) * W / kCols), y0 = r * H / kRows, y1 = std::max(y0 + 1, (r + 1) * H / kRows);
            double s = 0;
            for (int y = y0; y < std::min(H, y1); y++) for (int x = x0; x < std::min(W, x1); x++) s += mask[size_t(y) * W + x];
            grid[r * kCols + c] = char('0' + std::min(9, int(s / ((x1 - x0) * (y1 - y0)) * 9 + 0.5)));
        }

    if (!QDir().mkpath(out)) return fail("no se puede crear la carpeta de caché");
    if (why.isEmpty()) {
        QImage cut(W, H, QImage::Format_ARGB32);
        for (int y = 0; y < H; y++) {
            const uchar* l = img.constScanLine(y); QRgb* o = reinterpret_cast<QRgb*>(cut.scanLine(y));
            for (int x = 0; x < W; x++) {
                const int a = int(mask[size_t(y) * W + x] * 255 + 0.5f);
                o[x] = a ? qRgba(l[x * 3], l[x * 3 + 1], l[x * 3 + 2], a) : 0;
            }
        }
        QSaveFile p(base + ".png");
        if (!p.open(QIODevice::WriteOnly) || !cut.save(&p, "PNG", 60) || !p.commit()) return fail("no se pudo guardar el recorte");
    } else QFile::remove(base + ".png");

    const QByteArray json = QJsonDocument(QJsonObject {
        { "version", 1 }, { "compatible", why.isEmpty() }, { "motivo", why }, { "modelo", models.front()->name }, { "usado", used },
        { "recorte", why.isEmpty() ? base + ".png" : QString() }, { "ancho", W }, { "alto", H }, { "area", area }, { "certeza", peak },
        { "columnas", kCols }, { "filas", kRows }, { "grilla", QString::fromLatin1(grid) } }).toJson(QJsonDocument::Compact);
    QSaveFile j(base + ".json");
    if (!j.open(QIODevice::WriteOnly) || j.write(json) != json.size() || !j.commit()) return fail("no se pudo guardar el resultado");
    prune(out);
    std::fwrite(json.constData(), 1, json.size(), stdout);
    return 0;
} catch (const std::exception& e) { return fail(e.what()); }
