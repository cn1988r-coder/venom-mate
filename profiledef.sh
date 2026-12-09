#!/usr/bin/env bash
# shellcheck disable=SC2034
# Venom OS ISO profile (archiso).
#
# Layout: this repository root IS the mkarchiso profile (flat layout,
# the same structure other archiso-based projects use): profiledef.sh, packages.x86_64,
# pacman.conf, airootfs/, syslinux/ and efiboot/ live here, and
# scripts/build-iso.sh assembles them into an ISO with plain upstream
# archiso (mkarchiso from the `archiso` package) — NOT a forked mkarchiso.
# The live system is MATE with LightDM; the installer is Venom's own
# graphical installer (venom-installer, in airootfs/usr/local/bin).

iso_name="venom-mate"
iso_label="VENOM_$(date +%Y%m)"
iso_publisher="Venom OS"
iso_application="Venom OS Live ISO"
iso_version="$(date +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.systemd-boot')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '19' '-b' '1M')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/usr/local/bin/venom-pacstrap"]="0:0:755"
  ["/usr/local/bin/venom-apply-desktop"]="0:0:755"
  ["/usr/local/bin/venom-update"]="0:0:755"
  ["/usr/local/bin/venom-install"]="0:0:755"
  ["/usr/local/bin/venom-check"]="0:0:755"
  ["/usr/local/bin/venom"]="0:0:755"
  ["/usr/local/bin/venom-os-release"]="0:0:755"
  ["/usr/local/bin/venom-installer"]="0:0:755"
  ["/usr/local/bin/venom-nightlight"]="0:0:755"
  ["/usr/local/bin/venom-brightness-login"]="0:0:755"
  ["/usr/local/lib/venom/venom-backlight"]="0:0:755"
)
