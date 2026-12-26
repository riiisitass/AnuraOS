.pragma library
// Vocabulario de Windows → apps de aquí. Lo usan el lanzador y Anura Store: quien llega de Windows busca «paint» o
// «word», no el nombre de la app que hace lo mismo.
//   w: lo que se escribe (sin tildes) · ids: apps instaladas (parte del id) · store: nombre en la Tienda
var table = [
    { w: ["paint", "mspaint"],                               ids: ["kolourpaint", "pinta"],                     store: ["KolourPaint", "Pinta"] },
    { w: ["word", "microsoft word"],                         ids: ["libreoffice-writer", "libreoffice.writer", "onlyoffice"],         store: ["LibreOffice", "ONLYOFFICE"] },
    { w: ["excel", "microsoft excel"],                       ids: ["libreoffice-calc", "libreoffice.calc", "onlyoffice"],           store: ["LibreOffice", "ONLYOFFICE"] },
    { w: ["powerpoint", "power point"],                      ids: ["libreoffice-impress", "libreoffice.impress", "onlyoffice"],        store: ["LibreOffice", "ONLYOFFICE"] },
    { w: ["office", "microsoft office"],                     ids: ["libreoffice-startcenter", "org.libreoffice.libreoffice", "onlyoffice"],    store: ["LibreOffice", "ONLYOFFICE"] },
    { w: ["photoshop"],                                      ids: ["gimp", "krita"],                            store: ["GIMP", "Krita"] },
    { w: ["bloc de notas", "notepad"],                       ids: ["org.gnome.texteditor"],                     store: [] },
    { w: ["explorador de archivos", "explorador", "explorer", "mi pc", "este equipo", "mis documentos"], ids: ["thunar"], store: [] },
    { w: ["cmd", "powershell", "simbolo del sistema", "consola"], ids: ["kitty"],                               store: [] },
    { w: ["edge", "microsoft edge", "internet explorer"],    ids: ["librewolf"],                                store: [] },
    { w: ["winrar", "winzip", "7zip", "7-zip"],              ids: ["file-roller", "fileroller"],                store: [] }
]
// entradas que coinciden con lo escrito, con o sin tildes; con menos de 3 letras, ninguna
function find(q) {
    q = (q || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim()
    if (q.length < 3) return []
    return table.filter(function (e) { return e.w.some(function (x) { return x.indexOf(q) === 0 || q.indexOf(x + " ") === 0 }) })
}
function ids(q) { return find(q).reduce(function (l, e) { return l.concat(e.ids) }, []) }
function store(q) { return find(q).reduce(function (l, e) { return l.concat(e.store) }, []) }
