.pragma library
// Formato de las respuestas de Ribbit. El texto viene de un modelo o de un archivo ajeno: nada de lo que traiga
// puede dibujarse como HTML ni pedir una imagen a internet.

function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }

// Markdown apto para Text.MarkdownText: títulos discretos, saltos de línea respetados, sin HTML ni imágenes
function prose(t) {
    return t.split(/(`[^`\n]+`)/).map((s, i) => i % 2 ? s :
        s.replace(/!\[([^\]\n]*)\]\s*(\([^)]*\)|\[[^\]]*\])?/g, "$1").replace(/&/g, "&amp;").replace(/</g, "&lt;")).join("")
        .split("\n").map((l, i, all) => {
            if (/^\s*\|/.test(l) && i > 0 && !/^\s*\|/.test(all[i - 1])) return "\n" + l.trim()       // una tabla pegada a una lista se tomaba por otro punto
            const h = l.match(/^\s{0,3}#{1,6}\s+(.+?)\s*#*$/)
            if (h) return "\n**" + h[1].replace(/\*\*/g, "") + "**\n"
            if (/^\s*\[[^\]]+\]:/.test(l)) return "\\" + l.trim()                 // definición de enlace: podría colar una imagen
            return /^\s*(\||[-=]{3,}\s*$)/.test(l) || !l.trim() ? l : l.replace(/^(\s*)•\s+/, "$1- ") + "  "
        }).join("\n").replace(/\n{3,}/g, "\n\n").trim()
}
// lo mismo sin marcas, para medir el ancho de la burbuja
function bare(t) { return t.replace(/!?\[([^\]\n]*)\]\([^)]*\)/g, "$1").replace(/(\*\*|__|`)/g, "").replace(/^#{1,6}\s+/gm, "") }

const WORDS = {
    py: "and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield None True False self",
    js: "async await break case catch class const continue default delete do else export extends finally for from function if import in instanceof let new null of return static super switch this throw true false try typeof undefined var void while yield interface type enum implements public private readonly",
    sh: "if then else elif fi for while until do done case esac in function return exit export local set unset source echo sudo cd",
    c: "auto bool break case char class const constexpr continue default delete do double else enum extern false float fn for if impl include inline int let long match mod mut namespace new nullptr private protected pub public return self short signed sizeof static struct switch template this throw trait true typedef union unsigned use using virtual void while func package import defer go type var string",
    sql: "select from where and or not insert into values update set delete create table drop alter join left right inner on group by order having limit as null distinct primary key",
    lua: "and break do else elseif end false for function if in local nil not or repeat return then true until while"
}
const LANG = { python: "py", py: "py", javascript: "js", js: "js", ts: "js", typescript: "js", jsx: "js", tsx: "js", json: "js", qml: "js", bash: "sh", sh: "sh", zsh: "sh", shell: "sh", console: "sh", fish: "sh",
    c: "c", cpp: "c", "c++": "c", cs: "c", csharp: "c", java: "c", kotlin: "c", rust: "c", go: "c", swift: "c", php: "c", sql: "sql", lua: "lua" }
const NAMES = { py: "Python", python: "Python", js: "JavaScript", javascript: "JavaScript", ts: "TypeScript", typescript: "TypeScript", sh: "Terminal", bash: "Terminal", shell: "Terminal", console: "Terminal", zsh: "Terminal",
    cpp: "C++", cs: "C#", csharp: "C#", sql: "SQL", json: "JSON", html: "HTML", css: "CSS", qml: "QML", php: "PHP" }
function langName(l) { return l ? NAMES[l] || l.charAt(0).toUpperCase() + l.slice(1) : "" }
// se puede ejecutar en la terminal: un bloque de Python ahí solo daría errores
function runnable(l) { return !l || LANG[l] === "sh" }

// Código con colores: comentarios, textos, números y palabras del lenguaje. colors: { comment, string, number, word, call }
function code(t, lang, colors) {
    const k = LANG[lang] || "", words = new Set((WORDS[k] || "").split(" ").filter(x => x)), hash = k === "py" || k === "sh" || !k, sql = k === "sql"
    const re = new RegExp([hash ? "(^|\\s)#[^\\n]*" : sql || k === "lua" ? "()--[^\\n]*" : "()\\/\\/[^\\n]*|\\/\\*[\\s\\S]*?\\*\\/",
        "\"(?:\\\\.|[^\"\\\\\\n])*\"|'(?:\\\\.|[^'\\\\\\n])*'", "\\b\\d[\\w.]*\\b", "[A-Za-z_][\\w]*"].map(x => "(" + x + ")").join("|"), "g")
    const pre = s => esc(s).replace(/\t/g, "    ").replace(/ /g, "&nbsp;").replace(/\n/g, "<br>")
    const paint = (s, c) => c ? "<font color=\"" + c + "\">" + pre(s) + "</font>" : pre(s)
    let out = "", last = 0, m
    if (t.length > 12000) return pre(t)
    while ((m = re.exec(t)) !== null) {
        out += pre(t.slice(last, m.index)); last = re.lastIndex
        const s = m[0]
        if (m[1] !== undefined) out += paint(s, colors.comment)
        else if (m[3] !== undefined) out += paint(s, colors.string)
        else if (m[4] !== undefined) out += paint(s, colors.number)
        else out += paint(s, words.has(sql ? s.toLowerCase() : s) ? colors.word : t[last] === "(" ? colors.call : "")
    }
    return out + pre(t.slice(last))
}
