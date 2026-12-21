# AnuraOS v2 · prompt de bash (Figma Frame 17): [usuario@equipo ~]$ en verde,
# y la rana de fastfetch al abrir una terminal interactiva.
# Se carga desde ~/.bashrc:  . /usr/share/anura-glass/bash/anura-prompt.sh
case $- in *i*) ;; *) return ;; esac
PS1='\[\e[92m\][\u@\h \W]\[\e[97m\]\$\[\e[0m\] '
[ -z "$ANURA_FETCH_SHOWN" ] && command -v fastfetch >/dev/null && { export ANURA_FETCH_SHOWN=1; fastfetch; echo; }
