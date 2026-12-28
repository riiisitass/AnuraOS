.pragma library
// Tiempos dichos por una persona: «en una hora y media», «el lunes a las 9 de la noche», «dentro de dos días».
// Lo usan los recordatorios de Ribbit y los temporizadores. Sin QML dentro: se prueba suelto con node.

var NUM = { cero: 0, un: 1, una: 1, uno: 1, dos: 2, tres: 3, cuatro: 4, cinco: 5, seis: 6, siete: 7, ocho: 8, nueve: 9, diez: 10, once: 11, doce: 12, quince: 15,
            veinte: 20, veinticinco: 25, treinta: 30, cuarenta: 40, "cuarenta y cinco": 45, cincuenta: 50, sesenta: 60, setenta: 70, ochenta: 80, noventa: 90, cien: 100 }
// los que faltaban, de 13 a 99, con y sin tilde: «en dieciocho minutos», «treinta y cinco»
;(function () {
    var u = ["", "uno", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve"], extra = { trece: 13, catorce: 14, veintiun: 21, "veintiún": 21, veintiuna: 21, "dieciséis": 16, "veintidós": 22, "veintitrés": 23, "veintiséis": 26 }
    var tens = { treinta: 30, cuarenta: 40, cincuenta: 50, sesenta: 60, setenta: 70, ochenta: 80, noventa: 90 }, k, i
    for (i = 6; i < 10; i++) NUM["dieci" + u[i]] = 10 + i
    for (i = 1; i < 10; i++) NUM["veinti" + u[i]] = 20 + i
    for (k in tens) { NUM[k + " y un"] = NUM[k + " y una"] = tens[k] + 1; for (i = 1; i < 10; i++) NUM[k + " y " + u[i]] = tens[k] + i }
    for (k in extra) NUM[k] = extra[k]
})()
var W = Object.keys(NUM).sort(function (a, b) { return b.length - a.length }).join("|")
var DAYS = ["domingo", "lunes", "martes", "miercoles", "jueves", "viernes", "sabado"]
var MONTHS = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]

// minúsculas y sin tildes, letra por letra: conserva el largo, y así se corta el mismo trozo del texto original
function plain(s) { return Array.from(s).map(function (c) { var p = c.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, ""); return p.length === c.length ? p : c }).join("") }
function num(w) { return /^\d/.test(w) ? parseInt(w, 10) : NUM[w] }

// «dos horas y media», «un cuarto de hora», «5» a secas → con cifras, para Timers.parse()
function digits(q) {
    q = q.normalize("NFC").replace(/[!?.\s]+$/, "").replace(/,?\s*(por favor|porfa|gracias)$/i, "")
    return q.replace(new RegExp("^(" + W + ")(?=\\s+(?:horas?|minutos?|min|segundos?|seg)(?![a-z]))", "i"), function (w) { return NUM[w.toLowerCase()] })
            .replace(/^(?:una?\s+)?hora y media(?![a-z])/i, "1 h 30 min").replace(/^media hora(?![a-z])/i, "30 min")
            .replace(/^(?:un\s+)?cuarto de hora(?![a-z])/i, "15 min").replace(/^tres cuartos de hora(?![a-z])/i, "45 min")
            .replace(/^(\d+)\s*h(?:oras?)? y media(?![a-z])/i, "$1 h 30 min").replace(/^(\d+)\s*h(?:oras?)? y cuarto(?![a-z])/i, "$1 h 15 min")
            .replace(/^(\d+)\s*min(?:utos?)? y medio(?![a-z])/i, function (_, n) { return n * 60 + 30 + " s" })
            .replace(/^(\d+)(?=$|\s+(?:de|para)\s)/i, "$1 min")
}

// → { at, text } o { ask: "hora" } si no dice cuándo. «text» queda sin la parte del tiempo.
// De 1 a 5 sin más es de la tarde («a la una almorzar»), salvo con wake: «despiértame a las 5» es de madrugada
function when(t, now, wake) {
    var src = t.normalize("NFC"), p = plain(src), m
    function take(re, mark) {
        var r = p.match(re)
        if (!r) return null
        var a = r.index, b = a + r[0].length
        src = src.slice(0, a) + " " + (mark || "") + " " + src.slice(b); p = p.slice(0, a) + " " + (mark || "") + " " + p.slice(b)
        return r
    }
    function done(at) {
        var s = src.replace(/\u0001/g, " ").replace(/\s+/g, " ").trim().replace(/^(?:[\s,.:;]+|y\s+)+/i, "").replace(/^(de que|que|de|a|para|del)(\s+|(?=[:,]))/i, "").replace(/^[\s,.:;]+/, "").replace(/[\s,.:;]+$/, "")
        return { at: at, text: s }
    }
    // «en 2 horas y media», «dentro de tres días»
    var AMOUNT = "(\\d{1,4}|media|(?:un\\s+)?cuarto\\s+de|tres\\s+cuartos\\s+de|" + W + ")"
    m = take(new RegExp("\\b(?:en|dentro\\s+de)\\s+" + AMOUNT + "\\s*(minutos?|min|m|horas?|hrs?|h|segundos?|seg|s|dias?|semanas?)\\b(?:\\s+(?:y|con)\\s+(media|medio|cuarto|(?:\\d{1,2}|" + W + ")(?=\\s*min|\\s*$|\\s*,))(?:\\s*min(?:utos?)?)?\\b)?"))
    if (m) {
        var unit = { h: 3600000, s: 1000, d: 86400000 }[m[2][0]] || 60000
        if (/^sem/.test(m[2])) unit = 7 * 86400000
        var n = m[1] === "media" ? 0.5 : /^tres\s+cuartos/.test(m[1]) ? 0.75 : /cuarto/.test(m[1]) ? 0.25 : num(m[1]), x = m[3]
        var extra = !x ? 0 : /^medi/.test(x) ? unit / 2 : x === "cuarto" ? unit / 4 : num(x) * 60000
        return done(now + n * unit + extra)
    }
    // la hora: «a las 9», «a las nueve y media de la noche», «a la 1:30», «a las 6 menos cuarto», «al mediodía»
    var h = -1, min = 0, part = ""
    var PART = "(?:\\s*(am|pm|a\\.\\s?m\\.?|p\\.\\s?m\\.?)(?![a-z])|\\s+(?:de|por|en)\\s+la\\s+(manana|tarde|noche|madrugada)\\b)?"
    m = take(new RegExp("\\b(?:a|para)\\s+las?\\s+(\\d{1,2}|" + W + ")(?![\\w])(?:[:.](\\d{2})(?!\\d))?(?:\\s+(y|menos)\\s+(media|cuarto|(?:\\d{1,2}|" + W + ")(?=\\s*$|\\s+(?:de|por|en)\\s+la\\b|\\s*,)))?" + PART), "\u0001")
        || take(new RegExp("\\b(?:(?:a|para)\\s+las?\\s+)?(\\d{1,2})(?:[:.](\\d{2}))?()()" + PART.replace(/\?$/, "")), "\u0001")
    if (m) {
        h = num(m[1]); min = m[2] ? +m[2] : 0
        if (m[3]) { var k = m[4] === "media" ? 30 : m[4] === "cuarto" ? 15 : num(m[4]); min += m[3] === "menos" ? -k : k }
        part = (m[5] || "").replace(/[.\s]/g, "") || m[6] || ""
        if (h > 23 || min > 59) return { ask: "hora" }
    } else if (take(/\bal?\s+medio\s?dia\b/, "\u0001")) { h = 12; part = "mediodia" }
    else if (take(/\ba\s+(la\s+)?media\s?noche\b/, "\u0001")) { h = 0; part = "medianoche" }
    // el día
    var today = new Date(now), Y = today.getFullYear(), M = today.getMonth(), D = today.getDate(), day = null
    if (take(/\bpasado\s+manana\b/)) day = 2
    else {
        // «mañana por la mañana»: la segunda es la parte del día
        m = take(/\b(?:por|en)\s+la\s+(manana|tarde|noche|madrugada)\b/) || take(/\besta\s+(manana|tarde|noche)\b/)
        if (m && !part) { part = m[1]; if (/esta/.test(m[0])) day = 0 }
        if (take(/\bmanana\b/)) day = 1
        else if (take(/\bhoy\b/)) day = 0
        else {
            // «el lunes» cuenta como día pegado a la hora, al principio o al final; en «comprar pan para el lunes» es parte del texto
            var WD = "(?:(?:el|del|este|para\\s+el)\\s+)?(?:proximo\\s+)?(domingo|lunes|martes|miercoles|jueves|viernes|sabado)\\b(?:\\s+(?:que\\s+viene|proximo))?"
            var DT = "(?:para\\s+)?el\\s+(?:dia\\s+)?(\\d{1,2})\\s+de\\s+(" + MONTHS.join("|") + ")\\b(?:\\s+(?:de|del)\\s+(\\d{4}))?"
            var near = function (x) { return take(new RegExp("^\\s*[,:]?\\s*" + x)) || take(new RegExp(x + "(?=\\s*,?\\s*\\u0001)")) || take(new RegExp("\\u0001\\s*,?\\s*" + x), "\u0001") }
            // al final vale «llamar a Ana el martes», pero no «comprar pan para el martes»
            var last = function () { var e = p.match(/(\S+)\s+el\s+(?:proximo\s+)?[a-z]+\s*$/); return e && !/^(para|hasta|desde|de)$/.test(e[1]) ? take(new RegExp("\\bel\\s+(?:proximo\\s+)?(" + DAYS.join("|") + ")\\s*$")) : null }
            if ((m = near(DT))) {
                var y = m[3] ? +m[3] : Y, mo = MONTHS.indexOf(m[2])
                if (!m[3] && new Date(y, mo, +m[1], 23, 59) < today) y++
                day = Math.round((Date.UTC(y, mo, +m[1]) - Date.UTC(Y, M, D)) / 86400000)
            } else if ((m = near(WD) || last())) {
                day = (DAYS.indexOf(m[1]) - today.getDay() + 7) % 7
                if (day === 0 && h >= 0 && new Date(Y, M, D, /pm|tarde|noche/.test(part) && h < 12 ? h + 12 : h, min) <= today) day = 7
            }
        }
    }
    if (h < 0) return { ask: "hora" }
    if (/pm|tarde|noche/.test(part) && part !== "medianoche" && h < 12) h += 12
    else if (/am|manana|madrugada/.test(part) && h === 12) h = 0
    else if (part === "noche" && h === 12) h = 24           // «las 12 de la noche» es al terminar el día
    else if (!part && !wake && h >= 1 && h <= 5) h += 12
    var at = new Date(Y, M, D + (day || 0), h, min)
    if (at <= today && !(day > 0)) {     // «a las 6» dicho a las 3 de la tarde es a las 18; si ya pasó también, mañana
        // despertar (wake 2) «a las 6 y media», dicho en la mañana, es mañana temprano y no esta tarde; una siesta de hasta 4 horas sí
        if (wake === 2 && !part && at.getTime() + 43200000 - now > 4 * 3600000) at.setDate(at.getDate() + 1)
        else if (!part && h < 12 && at.getTime() + 43200000 > now) at.setHours(at.getHours() + 12)
        else at.setDate(at.getDate() + 1)
    }
    return done(at.getTime())
}

// volumen o brillo que pide la frase, de 0 a 1 (-1 si no pide nada). «q» en minúsculas y sin tildes; «now», el de ahora
function level(q, now) {
    var up = /\b(sub\w*|aument\w*|mas|increment\w*)\b/.test(q), down = /\b(baj\w*|reduc\w*|disminu\w*|menos)\b/.test(q)
    if (!up && !down && !/^(pon\w*|deja\w*|cambia\w*|ajusta\w*|quiero|el |volumen|brillo)/.test(q)) return -1
    var to = -1, m
    if (/\b(maximo|al tope|a tope|todo el|a todo)\b/.test(q)) to = 1
    else if (/\bminimo\b/.test(q)) to = 0
    else if (/\b(mitad|al medio)\b/.test(q)) to = 0.5
    else if ((m = q.match(new RegExp("(?:\\b(al?|hasta|hasta el|en|un)\\s+|\\b(?:volumen|brillo)\\s+)(\\d{1,3}|" + W + ")\\s*(?:%|por ?ciento)?(?:\\s+(?:el |de |del )?(?:volumen|brillo))?$"))) && !/^una?$/.test(m[2])) {
        var n = num(m[2]) / 100
        // «sube el volumen a 30» es hasta 30; «súbelo en 20» o «un 20» son 20 más
        to = (up || down) && !/^(a|al|hasta|hasta el)$/.test(m[1] || "") ? now + (up ? n : -n) : n
    } else if (up || down) {
        var step = /\b(poco|poquito|pelin)\b/.test(q) ? 0.05 : /\b(mucho|bastante|harto)\b/.test(q) ? 0.25 : 0.1
        to = now + (up ? step : -step)
    }
    return to === -1 ? -1 : Math.max(0, Math.min(1, to))
}
