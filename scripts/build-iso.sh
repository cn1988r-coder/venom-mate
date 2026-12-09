#!/usr/bin/env bash
# Venom OS ISO builder.
#
# The profile is this repository root (flat layout): profiledef.sh,
# packages.x86_64, pacman.conf, airootfs/, syslinux/ and efiboot/ are
# used directly by plain upstream archiso (mkarchiso from the `archiso`
# package). There is NO base profile to copy underneath, and NO
# heredoc rewrite of customize_airootfs.sh: the profile's
# airootfs/root/customize_airootfs.sh is the single source of truth.
#
# Run from the repository root, after scripts/build-aur-packages.sh has
# produced the AUR packages in /repo:
#   bash scripts/build-aur-packages.sh   # needs an Arch system (or container)
#   bash scripts/build-iso.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${SCRIPT_DIR}/out"
WORK_DIR="${SCRIPT_DIR}/work"
BUILD_DIR="${WORK_DIR}/build"
PROFILE="${WORK_DIR}/profile"
REPO_SRC="/repo"

# 1. Limpa workspaces antigos para evitar residuos de execucoes anteriores
rm -rf "$OUT_DIR" "$BUILD_DIR" "$PROFILE"
mkdir -p "$OUT_DIR" "$BUILD_DIR" "$PROFILE"

# 2. Copia o perfil (a raiz do repositorio) para o workdir, sem .git, sem
# .github, sem os scripts de build e sem os .b64 (que sao so o transporte
# dos logos; os PNGs reais vao junto). A saida de builds anteriores ja foi
# limpa no passo 1, para nao copiar uma ISO velha para dentro do perfil.
tar --exclude='./.git' --exclude='./.github' --exclude='./scripts' \
  --exclude='./branding/venom/*.b64' \
  -cf - -C "$ROOT_DIR" . | tar -xf - -C "$PROFILE"
rm -rf "$PROFILE/.git" "$PROFILE/.github" "$PROFILE/scripts"
rm -f "$PROFILE/branding/venom/"*.b64

# 3. Garante diretorios base no airootfs
mkdir -p \
  "$PROFILE/airootfs/usr/share/venom/repo" \
  "$PROFILE/airootfs/usr/share/venom-installer" \
  "$PROFILE/airootfs/etc/xdg/autostart" \
  "$PROFILE/airootfs/root"

# 4. Ícone da barra lateral do instalador Venom (venom-installer lê
# /usr/share/venom-installer/venom-icon.png; o venom-nightlight usa o
# mesmo caminho). A arte é a mesma dos ícones derivados nos passos 5/5b.
if [[ -f "${ROOT_DIR}/branding/venom/venom-icon.png" ]]; then
  install -D -m 0644 "${ROOT_DIR}/branding/venom/venom-icon.png" "$PROFILE/airootfs/usr/share/venom-installer/venom-icon.png"
else
  echo "Warning: branding/venom/venom-icon.png not found; the installer sidebar will use a fallback icon" >&2
fi

# 5. Venom snake icon, used by Venom's own launchers (Sobre o
# Venom OS, Modo Noturno) and the installer. Derived from the
# Venom branding icon: the workflows decode venom-icon.png.b64 into
# branding/venom/venom-icon.png before the build, so no new
# binary is stored in the profile — the text-only GitHub push still
# carries the icon.
if [[ -f "${ROOT_DIR}/branding/venom/venom-icon.png" ]]; then
  install -D -m 0644 "${ROOT_DIR}/branding/venom/venom-icon.png" "$PROFILE/airootfs/usr/share/icons/hicolor/256x256/apps/venom.png"
else
  echo "Warning: branding/venom/venom-icon.png not found; Venom apps will use a fallback icon" >&2
fi

# 5b. Menu (Iniciar) button icon: the round serpent-face logo
# Carlos picked (Dec 8, 2026) — the same art as the browser icon,
# shipped as its own icon name "venom-menu" so the "venom" icon
# is untouched. Same transport as the snake icon: the workflows decode
# venom-menu.png.b64 into branding/venom/venom-menu.png
# before the build. In this MATE edition the icon is meant for the
# Brisk Menu button (whether Brisk 0.6.2 honors a custom button icon
# is a VM-test item — see RELATORIO-MATE.txt); the icon ships either
# way, and venom-pacstrap copies it into the installed system.
if [[ -f "${ROOT_DIR}/branding/venom/venom-menu.png" ]]; then
  install -D -m 0644 "${ROOT_DIR}/branding/venom/venom-menu.png" "$PROFILE/airootfs/usr/share/icons/hicolor/256x256/apps/venom-menu.png"
else
  echo "Warning: branding/venom/venom-menu.png not found; the menu button will use a fallback icon" >&2
fi

# 6. Valida pacotes AUR compilados em /repo
shopt -s nullglob
aur_packages=("${REPO_SRC}"/*.pkg.tar.zst)
if (( ${#aur_packages[@]} == 0 )); then
  echo "Nenhum pacote AUR (.pkg.tar.zst) encontrado em ${REPO_SRC}." >&2
  exit 1
fi

declare -A built_packages=()
for package_file in "${aur_packages[@]}"; do
  package_name="$(pacman -Qp "$package_file" | awk '{print $1}')"
  if [[ -n "$package_name" ]]; then
    built_packages["$package_name"]=1
  fi
done

required_packages=(
  papirus-folders
  bibata-cursor-theme
  shelly
  grub-btrfs-git
  bigicons-papient
  venom-mensagens
  venom-monitor
  brisk-menu
)

for package_name in "${required_packages[@]}"; do
  if [[ -z "${built_packages[$package_name]:-}" ]]; then
    printf 'Pacote AUR obrigatorio ausente: %s\n' "$package_name" >&2
    printf 'Pacotes encontrados: %s\n' "${!built_packages[*]}" >&2
    exit 1
  fi
done

# 7. Gera banco do repositorio local e publica dentro do airootfs para o instalador
rm -f "${REPO_SRC}"/venom-aur.db* "${REPO_SRC}"/venom-aur.files*
repo-add -n "${REPO_SRC}/venom-aur.db.tar.gz" "${aur_packages[@]}"

# Copia os pacotes e o banco real (resolvendo symlinks com cp -L)
cp -f "${aur_packages[@]}" "$PROFILE/airootfs/usr/share/venom/repo/"
cp -Lf "${REPO_SRC}"/venom-aur.db* "$PROFILE/airootfs/usr/share/venom/repo/"

# 8. Adiciona repositorio local no pacman.conf do mkarchiso (evita duplicar se ja existir)
if ! grep -q '^\[venom-aur\]' "$PROFILE/pacman.conf"; then
  python3 - "$PROFILE/pacman.conf" <<'PY'
from pathlib import Path
import sys

p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")
repo_block = "[venom-aur]\nSigLevel = Optional TrustAll\nServer = file:///repo\n\n"
if "[core]" in text:
    text = text.replace("[core]", repo_block + "[core]", 1)
else:
    text = repo_block + text
p.write_text(text, encoding="utf-8")
PY
fi

# 9. Pacotes AUR na ISO live. packages.x86_64 is already the complete
# static live list (MATE, xorg utils, firmware, tools); only the AUR
# packages are appended here, from the locally built /repo.
cat >> "$PROFILE/packages.x86_64" <<'EOF'

# Pacotes AUR
papirus-folders
bibata-cursor-theme
bigicons-papient
shelly
grub-btrfs-git
brisk-menu
EOF

# Remove linhas duplicadas preservando a ordem em packages.x86_64
awk '!seen[$0]++ || $0 ~ /^[[:space:]]*(#|$)/' "$PROFILE/packages.x86_64" > "${PROFILE}/packages.x86_64.tmp"
mv "${PROFILE}/packages.x86_64.tmp" "$PROFILE/packages.x86_64"

# 10. Lista de pacotes para o sistema instalado (instalador Venom/pós-instalação)
# Shelly and Firefox are already in the source installed-packages manifest;
# only grub-btrfs-git, venom-mensagens, venom-monitor and brisk-menu
# are appended here.
# venom-mensagens is Venom's own package, staged into /repo by
# build-aur-packages.sh (decoded from its base64 transport); its
# `electron` dependency resolves from [extra] at pacstrap time and is
# not listed in the manifest. venom-monitor is Venom's own system
# monitor, staged the same way — it takes the place of the stock
# desktop monitor (mate-system-monitor is NOT in the manifest).
# brisk-menu is the MATE edition's menu
# (AUR-only, like shelly); the live session needs it too (step 9).
# Shelly, in the manifest, is the only store.
cat >> "$PROFILE/airootfs/usr/share/venom/installed-packages.x86_64" <<'EOF'
grub-btrfs-git
venom-mensagens
venom-monitor
brisk-menu
EOF
awk '!seen[$0]++ || $0 ~ /^[[:space:]]*(#|$)/' \
  "$PROFILE/airootfs/usr/share/venom/installed-packages.x86_64" \
  > "$PROFILE/airootfs/usr/share/venom/installed-packages.x86_64.tmp"
mv \
  "$PROFILE/airootfs/usr/share/venom/installed-packages.x86_64.tmp" \
  "$PROFILE/airootfs/usr/share/venom/installed-packages.x86_64"

# 11. Gera a ISO com mkarchiso (upstream archiso). customize_airootfs.sh
# is NOT rewritten here: the profile's own file runs as-is.
mkarchiso -v -w "$BUILD_DIR" -o "$OUT_DIR" "$PROFILE"
