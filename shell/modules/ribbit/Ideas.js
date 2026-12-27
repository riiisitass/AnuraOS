.pragma library
.import "../../services/RibbitActions.js" as Actions
// Ideas para empezar. Sin el motor de IA solo se ofrecen las que Ribbit resuelve por su cuenta.
// turn: sube cada vez que se abre, para que no salgan siempre las mismas. has: { battery, dark, light }
function list(online, turn, has) {
    turn = turn || 0; has = has || {}
    const skip = ["¿Cuánta batería me queda?", "Pon el modo oscuro", "Pon el modo claro"].filter((t, i) => i === 0 ? !has.battery : i === 1 ? has.dark : !has.dark).concat(has.light ? [] : ["Sube el brillo"])
    const own = [2, 1, 0, 3].map((g, i) => { const l = Actions.groups[g].l.filter(p => !skip.includes(p[0])); return l[(turn + i) % l.length] }).map(p => ({ t: p[0], i: p[1] }))
    return (online ? [{ t: "Resume lo que hay en mi pantalla", i: "video-display-symbolic" }] : [{ t: "¿Qué puedes hacer?", i: "help-about-symbolic" }]).concat(own.slice(0, 3))
}
function hello(h) { return h < 6 ? "Buenas noches" : h < 12 ? "Buenos días" : h < 20 ? "Buenas tardes" : "Buenas noches" }
