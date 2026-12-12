#!/usr/bin/env bash
# RanitaxOS: perfil de archiso (adaptado de releng). Lo construye scripts/build-iso.sh.
# shellcheck disable=SC2034

iso_name="ranitaxos-v2"
iso_label="RANITAX_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="RanitaxOS"
iso_application="RanitaxOS v2: probar o instalar"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="ranitax"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M' '-mem' '2G')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
kernel_params_aarch64="clk_ignore_unused pd_ignore_unused arm64.nopauth"
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/sudoers.d/10-liveuser"]="0:0:440"
  ["/root"]="0:0:750"
  ["/root/.gnupg"]="0:0:700"
  ["/usr/local/bin/choose-mirror"]="0:0:755"
  ["/usr/local/bin/livecd-sound"]="0:0:755"
  ["/usr/local/bin/ranitax-install"]="0:0:755"
  ["/usr/local/bin/ranitax-live-welcome"]="0:0:755"
  ["/usr/local/bin/ranitax-live-cerrar-sesion"]="0:0:755"
)
