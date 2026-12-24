// AnuraOS: LibreWolf con la barra de título del sistema (hyprbars). Hyprland 0.57 ignora el minimizar que piden las
// apps desde su propia barra; la del sistema sí minimiza. Se puede cambiar en Personalizar barra de herramientas.
pref("browser.tabs.inTitlebar", 0);
// Sin el aviso «¿Pedir las páginas en inglés?» del primer inicio (resistFingerprinting): era un diálogo modal que
// podía quedar detrás de la ventana y trabar el navegador. 1 = no pedirlas en inglés (las páginas siguen en español).
pref("privacy.spoof_english", 1);
// Corrector en español e inglés a la vez (hunspell-es_any y hunspell-en_us). Si la página dice su idioma, manda ese.
pref("spellchecker.dictionary_path", "/usr/share/hunspell");
// (Firefox lee el valor de fábrica como la dirección de un archivo de textos; escrito tal cual no lo toma)
pref("spellchecker.dictionary", "data:text/plain,spellchecker.dictionary=es,en-US");
pref("layout.spellcheckDefault", 2);
