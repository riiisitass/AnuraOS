.pragma library
// Conversión de unidades del menú Inicio y de Ribbit: «10 km a millas», «cuántos cm son 5 pulgadas»
var UNITS = (function () {
    var u = {}, add = function (kind, f, names) { names.split(" ").forEach(function (n) { u[n] = [kind, f] }) }
    add("L", 0.001, "mm milimetro milimetros"); add("L", 0.01, "cm centimetro centimetros"); add("L", 1, "m metro metros"); add("L", 1000, "km kilometro kilometros")
    add("L", 0.0254, "in pulgada pulgadas"); add("L", 0.3048, "ft pie pies"); add("L", 0.9144, "yd yarda yardas"); add("L", 1609.344, "mi milla millas")
    add("M", 0.001, "mg miligramo miligramos"); add("M", 1, "g gramo gramos"); add("M", 1000, "kg kilo kilos kilogramo kilogramos"); add("M", 1e6, "t tonelada toneladas")
    add("M", 453.59237, "lb lbs libra libras"); add("M", 28.349523, "oz onza onzas")
    add("V", 0.001, "ml mililitro mililitros"); add("V", 1, "l litro litros"); add("V", 3.785411784, "gal galon galones")
    add("D", 1, "b byte bytes"); add("D", 1024, "kb kilobyte kilobytes"); add("D", 1048576, "mb mega megas megabyte megabytes"); add("D", 1073741824, "gb giga gigas gigabyte gigabytes"); add("D", 1099511627776, "tb tera teras terabyte terabytes")
    add("T", 1, "s seg segundo segundos"); add("T", 60, "min minuto minutos"); add("T", 3600, "h hora horas"); add("T", 86400, "dia dias"); add("T", 604800, "semana semanas")
    add("S", 1 / 3.6, "kmh km/h"); add("S", 0.44704, "mph"); add("S", 1, "m/s")
    add("C", 0, "c °c celsius centigrados"); add("C", 1, "f °f fahrenheit"); add("C", 2, "k kelvin")
    return u
})()
var PRETTY = { c: "°C", celsius: "°C", "°c": "°C", centigrados: "°C", f: "°F", fahrenheit: "°F", "°f": "°F", k: "K", kelvin: "K", kmh: "km/h", kb: "KB", mb: "MB", gb: "GB", tb: "TB", centimetros: "centímetros", milimetros: "milímetros", kilometros: "kilómetros", dias: "días", l: "L" }
// «1.500» son mil quinientos y «1,5» uno y medio, igual que en las cuentas
function num(t) { return parseFloat(t.replace(/^(-?[1-9]\d{0,2})((?:\.\d{3})+)(?=,|$)/, function (m, a, b) { return a + b.replace(/\./g, "") }).replace(",", ".")) }
// q en minúsculas y sin tildes; null si no es una conversión
function convert(q) {
    q = q.replace(/\bgrados? (?=celsius|centigrados|fahrenheit|kelvin)/g, "").replace(/(\d)\s*(?:°|grados?) (?=[cfk]\b)/g, "$1 ")
    var n, from, to, m = q.match(/^(?:(?:convierte|convertir|convierteme|pasa|pasar|pasame|cuanto (?:es|son))\s+)?(-?[\d.,]+)\s*([a-z°\/]+)\s+(?:a|en|to|->)\s+([a-z°\/]+)$/)
    if (m) { n = m[1]; from = m[2]; to = m[3] }
    else if ((m = q.match(/^cuant[oa]s\s+([a-z°\/]+)\s+(?:son|hay en|tienen?|equivalen a)\s+(-?[\d.,]+|una?)\s*([a-z°\/]+)$/))) { n = /^un/.test(m[2]) ? "1" : m[2]; from = m[3]; to = m[1] }
    else if ((m = q.match(/^cuant[oa]s\s+([a-z°\/]+)\s+tiene\s+una?\s+([a-z°\/]+)$/))) { n = "1"; from = m[2]; to = m[1] }
    else return null
    var a = UNITS[from], b = UNITS[to], x = num(n), v
    if (!a || !b || a[0] !== b[0] || isNaN(x)) return null
    if (a[0] === "C") {
        var c = a[1] === 0 ? x : a[1] === 1 ? (x - 32) * 5 / 9 : x - 273.15
        v = b[1] === 0 ? c : b[1] === 1 ? c * 9 / 5 + 32 : c + 273.15
    } else v = x * a[1] / b[1]
    return { v: v, unit: PRETTY[to] || to }
}
