// AnuraOS v2 (Tonal Translúcido): pantalla "Antes de empezar" (alineada con show.qml y stylesheet.qss).
import io.calamares.ui 1.0
import QtQuick 2.7
import QtQuick.Controls 2.2

Item {
    width: 800
    height: 480

    Rectangle { anchors.fill: parent; color: "#1C1C26" }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 18
        radius: 16
        color: "#24242F"

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 20
            contentHeight: contenido.implicitHeight
            clip: true
            ScrollBar.vertical: ScrollBar { id: barra; policy: ScrollBar.AsNeeded }

            Column {
                id: contenido
                width: flick.width - barra.width - 8
                spacing: 14

                Text {
                    width: parent.width
                    color: "#3B82F6"
                    font.pixelSize: 13
                    font.bold: true
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    text: "PREPARACIÓN PREVIA"
                }
                Text {
                    width: parent.width
                    color: "#F2F2F5"
                    font.pixelSize: 26
                    font.bold: true
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    text: "Antes de empezar"
                }
                Text {
                    width: parent.width
                    color: "#A0A0AB"
                    font.pixelSize: 16
                    lineHeight: 1.3
                    wrapMode: Text.WordWrap
                    textFormat: Text.RichText
                    text: "Si este equipo tiene Windows, realiza estos pasos <b style='color:#F2F2F5'>desde Windows</b> antes de instalar. " +
                          "Si el disco está vacío (por ejemplo, una máquina virtual), puedes continuar directamente."
                }
                Text {
                    width: parent.width
                    color: "#F2F2F5"
                    font.pixelSize: 16
                    lineHeight: 1.32
                    wrapMode: Text.WordWrap
                    textFormat: Text.RichText
                    text: "<ol style='margin-left:-12px'>" +
                          "<li style='margin-bottom:10px'><b>Secure Boot:</b> el USB en vivo arranca con Secure Boot desactivado. " +
                          "Al instalar, AnuraOS firma GRUB y el kernel con <tt style='color:#93C5FD'>sbctl</tt>; después podrás " +
                          "volver a activarlo para <b>dual boot con Windows</b> desde <b>Personalizar → Salud del sistema</b> (conservando las llaves de Microsoft).</li>" +
                          "<li style='margin-bottom:10px'><b>BitLocker / Cifrado de dispositivo:</b> en una terminal de administrador ejecuta " +
                          "<tt style='color:#93C5FD'>manage-bde -status</tt>. Si está activo, guarda la <b>clave de recuperación</b> " +
                          "(cuenta Microsoft o <tt style='color:#93C5FD'>manage-bde -protectors -get C:</tt>) <b>fuera de este PC</b>.</li>" +
                          "<li style='margin-bottom:10px'><b>Desactiva Inicio rápido e hibernación:</b> <tt style='color:#93C5FD'>powercfg /h off</tt>.</li>" +
                          "<li style='margin-bottom:10px'><b>Reloj en UTC</b> (terminal de administrador, tras el paso 3):<br/>" +
                          "<tt style='color:#93C5FD'>reg add \"HKLM\\SYSTEM\\CurrentControlSet\\Control\\TimeZoneInformation\" " +
                          "/v RealTimeIsUniversal /t REG_DWORD /d 1 /f</tt></li>" +
                          "<li style='margin-bottom:10px'><b>Copia de seguridad</b> de tus datos y un <b>USB de recuperación de Windows</b>.</li>" +
                          "<li style='margin-bottom:10px'><b>Encoge C:</b> desde Administración de discos (al menos 60 GB) y deja ese espacio <b>sin asignar</b>.</li>" +
                          "<li style='margin-bottom:10px'><b>Teclado:</b> si la <b>@</b> está en la tecla <b>Q</b> elige " +
                          "<b>Español (Latinoamericano)</b>; si está en el <b>2</b>, <b>Español (España)</b>. " +
                          "Puedes cambiarlo después en <b>Personalizar → Mouse y teclado</b>.</li>" +
                          "<li>En la pantalla de particiones elige <b>Instalar junto a Windows</b> y el <b>espacio libre</b>. " +
                          "Si no necesitas Windows, elige <b>Reemplazar Windows</b>, que borra el disco completo. Esta opción requiere iniciar el instalador desde una memoria USB.</li>" +
                          "</ol>"
                }
                Rectangle {
                    width: parent.width
                    implicitHeight: aviso.implicitHeight + 28
                    radius: 10
                    color: "#2E2615"     // plano ámbar tenue: aviso sin borde
                    Text {
                        id: aviso
                        anchors.fill: parent
                        anchors.margins: 14
                        color: "#F59E0B"
                        font.pixelSize: 15
                        lineHeight: 1.28
                        wrapMode: Text.WordWrap
                        textFormat: Text.RichText
                        text: "Con <b>Instalar junto a Windows</b>, el instalador no redimensiona ni borra sus particiones: " +
                              "la EFI se comparte (solo se añade <tt>EFI/AnuraOS</tt>) y Windows, Recuperación " +
                              "y particiones de fábrica no se tocan."
                    }
                }
            }
        }
    }
}
