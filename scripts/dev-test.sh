#!/usr/bin/env bash
# dev-test.sh: despliega shell/ en la VM de pruebas y reinicia qs limpio.
#
#   scripts/dev-test.sh              # copia, reinicia y muestra avisos del log
#   scripts/dev-test.sh launcher     # además abre ese overlay y guarda una captura
#
# Variables: VM_KEY (clave ssh), VM_PORT (2222), VM_USER (liveuser), SHOT (captura local)
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
VM_KEY=${VM_KEY:-$repo/../RanitaxOS/vm/ranitax-test}
VM_PORT=${VM_PORT:-2222}
VM_USER=${VM_USER:-liveuser}
SHOT=${SHOT:-$repo/.dev-test.png}
overlay=${1:-}

ssh_vm() {
    ssh -i "$VM_KEY" -p "$VM_PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -o LogLevel=ERROR "$VM_USER@127.0.0.1" "$@"
}

echo "» Copiando shell/ a la VM…"
tar -C "$repo" -cf - shell | ssh_vm 'rm -rf ~/RanitaxOS-v2/shell && mkdir -p ~/RanitaxOS-v2 && tar -C ~/RanitaxOS-v2 -xf - --warning=no-timestamp'

echo "» Reiniciando qs…"
ssh_vm OVERLAY="$overlay" bash -s <<'EOF'
export XDG_RUNTIME_DIR=/run/user/$(id -u) WAYLAND_DISPLAY=wayland-1 LIBGL_ALWAYS_SOFTWARE=1 LANG=es_ES.UTF-8
export HYPRLAND_INSTANCE_SIGNATURE=$(ls "$XDG_RUNTIME_DIR/hypr" | head -1)
pids=$(pgrep -x qs || true); [ -n "$pids" ] && kill $pids; sleep 1
setsid nohup qs -p ~/RanitaxOS-v2/shell/shell.qml >/tmp/v2.log 2>&1 </dev/null &
sleep 8
if [ -n "${OVERLAY:-}" ]; then
    qs -p ~/RanitaxOS-v2/shell/shell.qml ipc call overlay open "$OVERLAY" >/dev/null 2>&1; sleep 1.5
    grim /tmp/dev-test.png
fi
tail -1 /tmp/v2.log
# Avisos de QML (fuera los del entorno de la VM: locale, BlueZ, portal, otro daemon de
# notificaciones y la falta de GPU para dmabuf, que en la VM cae a SHM)
if grep -E "WARN|ERROR" /tmp/v2.log | grep -vE "locale|bluez|portal|dbus.integration|notifications|dmabuf|Render format"; then
    echo "✗ Hay avisos en el log" >&2; exit 1
fi
echo "✓ Log limpio"
EOF

if [ -n "$overlay" ]; then
    ssh_vm 'cat /tmp/dev-test.png' > "$SHOT"
    echo "» Captura en $SHOT"
fi
