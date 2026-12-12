# RanitaxOS v2 · prompt de bash (Figma Frame 17): [usuario@equipo ~]$ en verde,
# y la rana de fastfetch al abrir una terminal interactiva.
# Se carga desde ~/.bashrc:  . /usr/share/ranitax/bash/ranitax-prompt.sh
case $- in *i*) ;; *) return ;; esac
PS1='\[\e[92m\][\u@\h \W]\[\e[97m\]\$\[\e[0m\] '
[ -z "$RANITAX_FETCH_SHOWN" ] && command -v fastfetch >/dev/null && { export RANITAX_FETCH_SHOWN=1; fastfetch; echo; }
