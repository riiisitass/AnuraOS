# AnuraOS v2 · prompt de bash: carpeta en zafiro y ❯ (rojo si la última orden falló),
# y la ficha de AnuraOS al abrir una terminal interactiva.
# Colores de la paleta de Kitty (no fijos), para que se lean también en modo claro.
# Se carga desde ~/.bashrc:  . /usr/share/anura-glass/bash/anura-prompt.sh
case $- in *i*) ;; *) return ;; esac
PS1='\[\e[1;94m\]\w \[$([ $? -eq 0 ] && printf "\e[34m" || printf "\e[31m")\]❯\[\e[0m\] '
if [ -z "$ANURA_FETCH_SHOWN" ] && command -v fastfetch >/dev/null; then
    export ANURA_FETCH_SHOWN=1
    # la ficha de fábrica se actualiza con el sistema; si el usuario puso la suya, se respeta
    _f=~/.config/fastfetch/config.jsonc
    if [ ! -f "$_f" ] || head -1 "$_f" | grep -q '^// AnuraOS'; then fastfetch -c /usr/share/anura-glass/fastfetch/config.jsonc; else fastfetch; fi
    unset _f; echo
fi
