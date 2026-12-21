// AnuraOS: LibreWolf con la barra de título del sistema (hyprbars). Hyprland 0.57 ignora el minimizar que piden las
// apps desde su propia barra; la del sistema sí minimiza. Se puede cambiar en Personalizar barra de herramientas.
pref("browser.tabs.inTitlebar", 0);
// Sin el aviso «¿Pedir las páginas en inglés?» del primer inicio (resistFingerprinting): era un diálogo modal que
// podía quedar detrás de la ventana y trabar el navegador. 1 = no pedirlas en inglés (las páginas siguen en español).
pref("privacy.spoof_english", 1);
