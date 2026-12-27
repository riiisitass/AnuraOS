.pragma library
// Lo que Ribbit puede ofrecer con un botón debajo de su respuesta. La lista es cerrada y la elige este archivo a partir
// de lo que se preguntó: el modelo no decide ningún botón ni se ejecuta nada de lo que escribe.
//   id · t: texto del botón · re: preguntas que lo muestran (minúsculas y sin tildes)
var table = [
    { id: "micro",      t: "Activar micrófono sin ruido", re: /\b(micro(fono)?|me escuch\w+|mi voz)\b.*\b(ruido|ventilador|eco|teclado|mal|sucio|estatica|interferencia)|(ruido|eco)\b.*\bmicro/ },
    { id: "sonido",     t: "Abrir el sonido",             re: /\b(sonido|audio|volumen|parlantes?|altavo(z|ces)|audifonos|auriculares|micro(fono)?)\b|no (se )?(escucha|oye)|sin sonido/ },
    { id: "red",        t: "Abrir las redes",             re: /\b(wi-?fi|internet|red inalambrica|ethernet|vpn)\b/ },
    { id: "bluetooth",  t: "Abrir el centro de control",  re: /\b(bluetooth|modo avion)\b/ },
    { id: "windows",    t: "Traer mis cosas de Windows",  re: /\b(archivos|fotos|documentos|carpetas|favoritos|marcadores|juegos|cosas|datos)\b.*\b(de|desde|en) (mi |el )?windows\b|\b(traer|pasar|copiar|migrar)\b.*\bwindows\b/ },
    { id: "puntos",     t: "Ver los puntos de restauración", re: /\b(restaura\w*|rollback|instantaneas?|snapshots?|punto anterior|volver atras|deshacer (la |una )?actualizacion)\b/ },
    { id: "actualizar", t: "Buscar actualizaciones",      re: /\bactualiz\w+\b/ },
    { id: "desinstalar", t: "Ver mis apps instaladas",    re: /\bdesinstal\w+|\b(quitar|borrar|eliminar|sacar) (una |la |las |mis )?(app|apps|aplicacion|aplicaciones|programas?)\b/ },
    { id: "limpiar",    t: "Liberar espacio",             re: /\b(liberar?|falta|poco|sin|queda|ganar) .{0,12}espacio|disco (esta )?lleno|\blimpi(ar|o|eza)\b.*\b(pc|equipo|sistema|disco|cache)/ },
    { id: "arranque",   t: "Ver las reparaciones",        re: /\b(grub|efi|menu de arranque|no arranca|arranca (directo |solo )?(en |con )?windows|drivers?|controladores?)\b/ },
    { id: "revisar",    t: "Revisar mi equipo",           re: /\b(lent[oa]s?|se (pega|traba|congela|cuelga|calienta|tilda)|(va|anda|funciona) mal|pantalla negra|se reinicia sol[oa]|error(es)?)\b/ },
    { id: "tareas",     t: "Abrir el administrador de tareas", re: /\b(administrador de tareas|procesos?|que (consume|gasta|usa)|cpu|ram|memoria (llena|ram|libre)|(llena|usa|consume|libera\w*) (la |mucha )?memoria)\b/ },
    { id: "juegos",     t: "Abrir los ajustes de juegos", re: /\b(fps|gamescope|mangohud|proton|modo juego|steam|anticheat|antitrampas)\b/ },
    { id: "pantalla",   t: "Abrir los ajustes de pantalla", re: /\b(resolucion|escala|hercios|hz|monitor(es)?|segunda pantalla|brillo|letra (mas )?grande|luz nocturna)\b/ },
    { id: "raton",      t: "Abrir mouse y teclado",       re: /\b(mouse|raton|touchpad|teclado|sensibilidad)\b/ },
    { id: "atajos",     t: "Ver los atajos",              re: /\batajos?\b/ },
    { id: "avisos",     t: "Abrir las notificaciones",    re: /\b(notificacion(es)?|no molestar)\b/ },
    { id: "fondo",      t: "Elegir un fondo",             re: /\b(fondo|wallpaper)\b/ }
]
var games = { re: [ /^(?:se )?(?:puedo|podre|puede|podria) jugar (?!(?:a )?(?:la|las|al|los|con) )(?:a )?(.+)$/, /^(?:funciona|corre|anda|sirve|va) (?:bien )?(?:el juego )?(.+?) (?:en|con) (?:linux|anura ?os|este (?:pc|equipo)|aqui)$/, /^(?:funciona|corre|anda|sirve) el juego (.+)$/ ],
              no: /\b(wi-?fi|internet|bluetooth|sonido|audio|micro\w*|camara|impresora|mouse|teclado|photoshop|office|word|excel|autocad|premiere|illustrator|whatsapp|itunes|drivers?|programas?|apps?|juegos)\b/ }
var setup = /\b(?:instal(?:o|ar|arme|a)|descarg(?:o|ar|a)|bajar|bajo|consigo|conseguir) (?:(?:el|la|los|las|un|una) )?(?:(?:app|programa|juego|navegador)(?: de)? )?(.+)$/
var setupNo = /\b(anura ?os|linux|windows|actualiz\w+|drivers?|impresora|archivos?|ram|ssd|volumen|brillo|fuentes?|temas?)\b/

// conversación o definiciones: ahí un botón de ajustes solo estorba
var chat = /^(?:que (?:es|son|significa)|quien|escrib\w+|cuent\w+|inventa\w*|traduc\w+|resum\w+|la historia|historia|define|poema)\b/

function tail(s) { return s.replace(/ (?:en|con|para) (?:linux|anura ?os|este (?:pc|equipo)|mi (?:pc|equipo)|aqui|el (?:pc|equipo)|la tienda)$| aqui$/, "").replace(/ (?:por favor|porfa)$/, "").trim() }
function clean(s) { return s.replace(/[|\n]/g, " ").trim().slice(0, 40) }

// ids (hasta dos) para lo que se preguntó. p: el texto en minúsculas y sin tildes
function match(p) {
    p = p.replace(/[¿?¡!.,;]/g, " ").replace(/\s+/g, " ").trim().replace(/^(?:(?:hola|oye|ey|ribbit|y|pero|una pregunta) )+/, "")
    if (p.length < 4 || p.length > 240) return []
    for (var g = 0; g < games.re.length; g++) {
        var m = p.match(games.re[g])
        if (m && !games.no.test(m[1]) && tail(m[1]).split(" ").length <= 7) return ["juego:" + clean(tail(m[1]))]
    }
    if (chat.test(p)) return []
    var out = []
    for (var i = 0; i < table.length && out.length < 2; i++) if (table[i].re.test(p)) out.push(table[i].id)
    if (out.length) return out
    m = p.match(setup)
    if (m && !setupNo.test(tail(m[1])) && tail(m[1]).split(" ").length <= 4) return ["tienda:" + clean(tail(m[1]))]
    return []
}
// Frases de un toque («di:…»): se envían como si las escribieras. También es una lista cerrada, y todas las resuelve
// Ribbit.localAction() sin el motor de IA
var groups = [
    { n: "Tu equipo", l: [["¿Cuánto espacio libre tengo?", "drive-harddisk-symbolic"], ["¿Cuánta memoria uso?", "utilities-system-monitor-symbolic"], ["¿Cuánta batería me queda?", "battery-symbolic"], ["Activa el modo juego", "input-gaming-symbolic"]] },
    { n: "Pantalla y sonido", l: [["Pon el modo oscuro", "weather-clear-night-symbolic"], ["Pon el modo claro", "weather-clear-symbolic"], ["Sube el brillo", "display-brightness-symbolic"], ["Baja el volumen", "audio-volume-low-symbolic"], ["Cambia el fondo de pantalla", "preferences-desktop-wallpaper-symbolic"], ["Enciende la luz nocturna", "night-light-symbolic"]] },
    { n: "Tu día", l: [["Recuérdame en 10 minutos estirar", "alarm-symbolic"], ["Pon un temporizador de 5 minutos", "document-open-recent-symbolic"], ["¿Va a llover mañana?", "weather-showers-symbolic"], ["No molestar por 1 hora", "notifications-disabled-symbolic"], ["¿Qué día es hoy?", "x-office-calendar-symbolic"]] },
    { n: "Archivos y capturas", l: [["Abre descargas", "folder-download-symbolic"], ["Toma una captura", "camera-photo-symbolic"], ["Graba la pantalla", "media-record-symbolic"], ["Abre el portapapeles", "edit-paste-symbolic"], ["Muéstrame los atajos", "input-keyboard-symbolic"]] }
]
var more = [["¿Qué puedes hacer?", "help-about-symbolic"], ["Más ideas", "view-refresh-symbolic"], ["Baja el brillo", "display-brightness-symbolic"], ["Sube el volumen", "audio-volume-high-symbolic"],
    ["¿Qué recordatorios tengo?", "alarm-symbolic"], ["Borra mis recordatorios", "edit-clear-all-symbolic"], ["Apaga la luz nocturna", "night-light-symbolic"], ["Desactiva el modo juego", "input-gaming-symbolic"],
    ["Desactiva no molestar", "preferences-system-notifications-symbolic"], ["Detén la grabación", "media-playback-stop-symbolic"], ["Enciende el Wi-Fi", "network-wireless-symbolic"], ["Enciende el Bluetooth", "bluetooth-active-symbolic"]]
var _icons = null
function phraseIcon(t) {
    if (!_icons) { _icons = {}; groups.map(function (g) { return g.l }).concat([more]).forEach(function (l) { l.forEach(function (p) { _icons[p[0]] = p[1] }) }) }
    return _icons[t] || ""
}
function isPhrase(id) { return id.indexOf("di:") === 0 && phraseIcon(id.slice(3)) !== "" }
function phrases(action) { return (action || "").split("|").filter(isPhrase).map(function (a) { return a.slice(3) }) }
function say(l) { return l.map(function (t) { return "di:" + t }).join("|") }
// lo que suele venir después de una orden ya cumplida: deshacerla, repetirla o seguir. q: minúsculas y sin tildes
function follow(q) {
    var off = /\b(desactiva|quita|apaga|desconecta)/.test(q)
    if (/^(anota|apunta|nota|agrega|nueva tarea|tarea|busca|googlea)/.test(q)) return ""
    if (/^(recuerdame|avisame)/.test(q)) return say(["¿Qué recordatorios tengo?"])
    if (/recordatorios/.test(q)) return /^(que|mis)/.test(q) ? say(["Borra mis recordatorios"]) : ""
    if (/brillo/.test(q)) return say(["Baja el brillo", "Sube el brillo"])
    if (/volumen/.test(q)) return say(["Baja el volumen", "Sube el volumen"])
    if (/modo (oscuro|noche)/.test(q)) return say(["Pon el modo claro"])
    if (/modo (claro|dia)/.test(q)) return say(["Pon el modo oscuro"])
    if (/luz nocturna/.test(q)) return say([off ? "Enciende la luz nocturna" : "Apaga la luz nocturna"])
    if (/modo juego/.test(q)) return off ? "" : say(["Desactiva el modo juego"])
    if (/no molestar/.test(q)) return off ? "" : say(["Desactiva no molestar"])
    if (/wi-?fi/.test(q)) return off ? say(["Enciende el Wi-Fi"]) : ""
    if (/bluetooth/.test(q)) return off ? say(["Enciende el Bluetooth"]) : ""
    if (/graba(r)? (la )?pantalla/.test(q) && !/^(deja|para|deten|termina)/.test(q)) return say(["Detén la grabación"])
    if (/espacio/.test(q)) return "limpiar"
    if (/\b(memoria|ram)\b/.test(q)) return "tareas"
    if (/clima|que tiempo/.test(q)) return say(["¿Va a llover mañana?"])
    return ""
}
function label(id) {
    if (isPhrase(id)) return id.slice(3)
    if (id.indexOf("juego:") === 0) return "Ver más sobre «" + id.slice(6) + "»"
    if (id.indexOf("tienda:") === 0) return "Buscar «" + id.slice(7) + "» en la Tienda"
    for (var i = 0; i < table.length; i++) if (table[i].id === id) return table[i].t
    return id === "salud" ? "Abrir Salud" : ""
}
// solo los botones de esta lista: lo demás («voz», «motor», algo escrito a mano en el historial) se descarta
function known(action) { return (action || "").split("|").filter(function (a) { return label(a) !== "" }) }

// Avisos de «ribbit doctor» en palabras simples: el modelo chico los inventaba. re sobre el nombre del aviso
var checks = [
    { re: /^GPU del escritorio/, n: "Gráfica del escritorio", a: "arranque", t: "La gráfica dibuja todo lo que ves. Este aviso dice que el escritorio no usa la que más conviene: puede gastar más batería o, si está dibujando el procesador, ir lento. Si está en rojo, reparar los drivers suele resolverlo; si dice que no se pudo comprobar, no es una falla." },
    { re: /^RTD3/, n: "Ahorro de la gráfica NVIDIA", s: "La gráfica NVIDIA está encendida: gasta más batería", a: "tareas", t: "Tu portátil puede apagar la gráfica NVIDIA cuando no la usas, para ahorrar batería. Ahora está encendida: normalmente es porque un juego o programa la está usando. Si pasa siempre, la batería durará menos, pero no daña nada." },
    { re: /^(Módulo NVIDIA|GPU con PRIME)/, n: "Gráfica NVIDIA en los juegos", s: "El sistema no logra usarla. Prueba «Reparar los drivers» y reinicia", a: "arranque", t: "El sistema no logra usar tu gráfica NVIDIA, así que los juegos correrían en la integrada, mucho más lentos. Suele arreglarse reparando los drivers y reiniciando." },
    { re: /^(ntsync|gamemode|Planificador)/, n: "Ayudas para juegos", s: "Una no está funcionando. Puedes jugar igual, quizá con algún tirón", a: "", t: "Es una ayuda para que los juegos vayan más parejos, y no está funcionando. Puedes jugar igual, quizá con algún tirón más. Prueba actualizar el sistema y reiniciar." },
    { re: /^zram/, n: "Memoria de reserva", s: "Falta el respaldo para cuando la memoria se llena", a: "", t: "Falta el espacio de respaldo para cuando la memoria se llena. Con muchas cosas abiertas, el equipo podría trabarse o cerrar programas. Reinicia; si el aviso sigue, usa «Copiar diagnóstico» y pide ayuda." },
    { re: /^Servicios/, a: "", t: "Algo que trabaja en segundo plano no pudo iniciar. Muchas veces no se nota. Reinicia el equipo; si el aviso sigue y además algo te falla, usa «Copiar diagnóstico» y pide ayuda." },
    { re: /^Arranque/, a: "", t: "Algún componente tarda más de lo normal al encender. No daña nada: solo demora la llegada al escritorio." },
    { re: /^Cable de red/, a: "", t: "El cable de red va más lento de lo que tu equipo permite. Casi siempre es el cable (uno viejo o dañado) o el puerto del router. Prueba con otro cable, idealmente categoría 5e o superior." },
    { re: /^IPv6/, n: "Conexión a internet", s: "Algunas páginas pueden tardar en abrir. Reiniciar el router suele bastar", a: "red", t: "Tu red ofrece dos formas de conectarse a internet y una de ellas no funciona. Por eso algunas páginas pueden tardar en abrir. Reiniciar el router suele bastar; si no, conviene avisar a tu proveedor." },
    { re: /^Resizable BAR/, n: "Memoria completa de la gráfica", s: "Está apagada en la BIOS. Encenderla puede dar algunos FPS más", a: "", t: "Es una opción de la placa que deja al procesador usar toda la memoria de la gráfica de una vez. Encendida puede dar algunos FPS más en ciertos juegos. Se activa en la BIOS, no aquí, y no pasa nada si la dejas así." },
    { re: /^Audio en tiempo real/, n: "Sonido sin cortes", s: "El sonido puede crujir cuando el equipo está exigido", a: "sonido", t: "Falta un servicio que le da prioridad al sonido. Si el audio cruje cuando el equipo está exigido, es por esto; si se oye bien, no hay apuro." },
    { re: /^Salud de/, a: "", t: "El propio disco avisa que está fallando. Copia hoy tus fotos y documentos a otro disco o a la nube y planea cambiarlo: puede dejar de funcionar sin más aviso." },
    { re: /^Mouse a/, a: "raton", t: "Tu mouse avisa su posición miles de veces por segundo y eso ocupa el procesador. Entre 1000 y 2000 Hz se siente igual de preciso y deja más potencia para el juego." },
    { re: /^Espacio libre/, a: "limpiar", t: "Queda poco espacio. Si se llena del todo, las actualizaciones pueden fallar. «Liberar espacio» borra descargas del sistema y puntos de restauración antiguos; tus archivos no se tocan." },
    { re: /^Entrada EFI/, n: "AnuraOS en el arranque del equipo", a: "arranque", t: "Es la línea que le dice a la placa que AnuraOS existe. Si se pierde, el equipo puede encender directo en Windows. «Reparar el arranque» la vuelve a crear." },
    { re: /^Firmas de arranque/, n: "Firma del arranque", a: "", t: "Son los sellos que revisa el arranque seguro. Si no lo usas, puedes ignorarlo: AnuraOS enciende igual." },
    { re: /^Secure Boot/, n: "Arranque seguro (Secure Boot)", s: "No está activo para AnuraOS. Funciona igual; solo lo exigen algunos juegos de Windows", a: "", t: "El arranque seguro solo deja encender sistemas firmados. AnuraOS funciona sin él. Solo importa si tienes juegos de Windows que lo exigen." },
    { re: /^TPM/, n: "Chip de seguridad (TPM)", s: "Este equipo no lo tiene o está apagado. AnuraOS no lo necesita", a: "", t: "Es un chip de seguridad que pide Windows 11. AnuraOS no lo necesita." },
    { re: /^Ajustes de interfaz/, a: "", t: "El archivo con tus ajustes del escritorio se dañó y se usan los de fábrica. Se guardó una copia del archivo dañado; puedes volver a personalizar con normalidad." },
    { re: /^Botones de ventana/, a: "actualizar", t: "Los botones para cerrar y minimizar se están ajustando a la versión nueva del escritorio. Si no aparecen en unos minutos, actualiza el sistema." },
    { re: /^grub-btrfsd/, n: "Puntos de restauración al encender", s: "No aparecerán en el menú de arranque; desde aquí sí puedes usarlos", a: "puntos", t: "Este servicio agrega tus puntos de restauración al menú de arranque. Sin él puedes seguir restaurando desde Salud, pero no elegir un punto al encender." },
    { re: /^Keyring/, n: "Contraseñas guardadas", s: "Alguna app puede volver a pedirte la clave. Prueba cerrar la sesión y entrar", a: "", t: "Es la caja fuerte donde las apps guardan contraseñas, como la del correo. Si no está en marcha, alguna app puede pedirte la clave otra vez. Suele arreglarse cerrando la sesión y volviendo a entrar." },
    { re: /^Portales/, n: "Abrir archivos y compartir pantalla", s: "Puede fallar en algunas apps. Prueba cerrar la sesión y entrar", a: "", t: "Es lo que usan las apps para abrir archivos o compartir la pantalla. Si no está en marcha, compartir pantalla o adjuntar archivos puede fallar. Cierra la sesión y vuelve a entrar." },
    { re: /^Steam/, a: "juegos", t: "Hay juegos que no están usando tu gráfica NVIDIA. En los ajustes de juegos puedes activarla para cada uno; cierra Steam antes." },
    { re: /^Biblioteca de Steam/, a: "windows", t: "Tus juegos están en un disco con formato de Windows, y ahí los juegos con Proton suelen fallar. «Desde Windows» puede copiarlos a este disco." }
]
// lo que está bien, sin nombres de piezas internas
var fine = [
    [/^Audio en tiempo real/, "Listo"], [/^Keyring/, "La caja fuerte de las apps funciona"], [/^Portales/, "Funciona"],
    [/^grub-btrfsd/, "Aparecen en el menú de arranque"], [/^Firmas de arranque/, "Completa"], [/^Entrada EFI/, "El equipo sabe encender con AnuraOS"],
    [/^zram/, "Activa"], [/^Suspensión/, "Lista para usarse"], [/^Servicios/, "Todo en marcha"], [/^Arranque/, "Sin demoras"], [/^IPv6/, "Funciona bien"], [/^Ajustes de interfaz/, "Guardados"], [/^(ntsync|gamemode|Planificador)/, "Funciona"], [/^Botones de ventana/, "Funcionan"]
]
// nombre y detalle para Personalizar › Salud: en palabras de todos y sin órdenes de terminal
function plain(name, detail, bad) {
    var c = check(name)
    if (!bad) for (var i = 0; i < fine.length; i++) if (fine[i][0].test(name) && !/^(no aplica|sin )/i.test(detail)) return { n: c && c.n || name, d: fine[i][1] }
    return { n: c && c.n || name, d: bad && c && c.s || detail.replace(/ GB en \/$/, " GB libres").replace(/^\S+ a (\d+ Mb\/s)$/, "Va a $1").replace(/\s*\([^)]*(sudo|systemctl|journalctl|paquete|\/etc\/|\/dev\/|ribbit )[^)]*\)/g, "") }
}
function check(name) { for (var i = 0; i < checks.length; i++) if (checks[i].re.test(name)) return checks[i]; return null }
