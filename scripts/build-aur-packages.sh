#!/usr/bin/env bash
set -euo pipefail
mkdir -p /tmp/aurbuild /repo
if ! id aurbuilder >/dev/null 2>&1; then useradd -m aurbuilder; fi
printf 'aurbuilder ALL=(ALL) NOPASSWD: ALL\n' >/etc/sudoers.d/aurbuilder
chmod 440 /etc/sudoers.d/aurbuilder
chown -R aurbuilder:aurbuilder /tmp/aurbuild

# Resilient source downloads for makepkg. Upstream source hosts have
# returned HTTP 504s and reset HTTP/2 streams
# mid-download, failing build #121 three times in a row (Dec 7, 2026) —
# the stock download agent gives up after a couple of tries. Override
# the download agents in the builder's makepkg.conf with curl in
# resume mode and many retries on all errors, so a flaky source host
# cannot kill the build; makepkg still verifies every file's sha256
# from the PKGBUILD after downloading it. The -L (follow redirects)
# is essential: several AUR sources are redirecting archive URLs
# (e.g. GitHub tag archives), and without it curl saves the empty
# redirect body and the sha256 check fails (build #122, clickgen).
cat > /home/aurbuilder/.makepkg.conf <<'MAKEPKG_EOF'
DLAGENTS=('file::/usr/bin/curl -qgC - -o %o %u'
          'ftp::/usr/bin/curl -qgfLC - --ftp-pasv --retry 20 --retry-delay 5 --retry-all-errors -o %o %u'
          'http::/usr/bin/curl -qgfLC - --retry 20 --retry-delay 5 --retry-all-errors -o %o %u'
          'https::/usr/bin/curl -qgfLC - --retry 20 --retry-delay 5 --retry-all-errors -o %o %u'
          'rsync::/usr/bin/rsync --no-motd -z %u %o'
          'scp::/usr/bin/scp -C %u %o')
MAKEPKG_EOF
chown aurbuilder:aurbuilder /home/aurbuilder/.makepkg.conf

build_aur() {
  local pkg="$1"
  su - aurbuilder -c "cd /tmp/aurbuild && git clone --depth 1 https://aur.archlinux.org/${pkg}.git ${pkg} && cd ${pkg} && makepkg --syncdeps --noconfirm"
  find "/tmp/aurbuild/${pkg}" -maxdepth 1 -name '*.pkg.tar.zst' -exec cp {} /repo/ \;
}

# The upstream Papirus release tags are signed by SmartFinn's key.
# GitHub identifies this signing key as AB6D54C1C16D2507; import it into
# the unprivileged builder keyring before makepkg verifies the signed tag.
su - aurbuilder -c 'gpg --keyserver hkps://keyserver.ubuntu.com --recv-keys AB6D54C1C16D2507'

# Required desktop assets for the live ISO.
build_aur papirus-folders

# Bibata requires clickgen >= 2.0.0 from the AUR; build and install that
# dependency before invoking makepkg for the cursor package.
build_aur python-clickgen
clickgen_packages=(/repo/python-clickgen-*.pkg.tar.zst)
if (( ${#clickgen_packages[@]} == 0 )); then
  echo "python-clickgen package artifact was not produced." >&2
  exit 1
fi
pacman -U --noconfirm "${clickgen_packages[@]}"

build_aur bibata-cursor-theme

# grub-btrfs: GRUB menu entries for Timeshift snapshots, so a broken update
# can be rolled back by booting a snapshot from GRUB. The AUR package
# `grub-btrfs` no longer exists; the current AUR package is `grub-btrfs-git`.
build_aur grub-btrfs-git

# Shelly (Shelly-ALPM) is the Venom OS store: a modern GTK4 package manager
# for Arch, talking directly to libalpm, with official repos, AUR, Flatpak
# and AppImage support. It is PINNED to version 3.2.1 (Carlos, Dec 9,
# 2026): 3.2.1 is the last release before upstream's "Pearl" redesign
# (3.3.0+) made the interface ugly in his judgement — big buttons, not
# responsive — and he approved the 3.2.1 screenshots as the Shelly he
# remembers. The AUR would build the current 3.4.x, so shelly is NOT
# built here: the exact bench-proven 3.2.1 packages travel in this
# profile as base64 — the same transport as venom-mensagens and
# venom-monitor — and are decoded into /repo with their sha256 pinned,
# so a corrupted or swapped staging file fails the build loudly. The
# installed system also carries IgnorePkg = shelly (pacman.conf), so a
# system update can never silently upgrade the store to the redesign.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
base64 -d "${SCRIPT_DIR}/shelly-3.2.1-1-x86_64.pkg.tar.zst.b64" \
  > /repo/shelly-3.2.1-1-x86_64.pkg.tar.zst
printf '%s  %s\n' "ebeb43d928e8071aff85430bee4bfa0dcc65fee9b09a99941990d9a1d01ec6ec" \
  "/repo/shelly-3.2.1-1-x86_64.pkg.tar.zst" | sha256sum -c -
base64 -d "${SCRIPT_DIR}/shelly-flatpak-backend-3.2.1-1-x86_64.pkg.tar.zst.b64" \
  > /repo/shelly-flatpak-backend-3.2.1-1-x86_64.pkg.tar.zst
printf '%s  %s\n' "58f53c3135df65318d8f185ddd97fcdfcc170dcb0965cd7189f2ec7c869e21cb" \
  "/repo/shelly-flatpak-backend-3.2.1-1-x86_64.pkg.tar.zst" | sha256sum -c -

# brisk-menu: the advanced menu for MATE (the Whisker equivalent of
# this edition). AUR-only (verified Dec 9, 2026: Arch RPC info returns
# the package, version 0.6.2-1, depends on mate-panel + libnotify), so
# it is built here from the AUR like shelly; build-iso.sh requires it
# and appends it to both the live list and the installed manifest.
build_aur brisk-menu

# bigicons-papient: BigCommunity's icon theme. The dark variant
# (bigicons-papient-dark, gray-toned monochrome Papirus-based icons) is
# what their tray/bar look comes from, and Carlos approved installing it
# (Dec 6, 2026). It is NOT in the AUR (AUR RPC type=info returns
# resultcount 0), so build_aur cannot fetch it: build it from BigLinux's
# own PKGBUILD instead (GitLab biglinux/bigicons-papient, pkgbuild/PKGBUILD
# — verified 2026-12-06; depends on papirus-icon-theme, arch any, GPL3).
# The PKGBUILD's source is the GitHub repo biglinux/bigicons-papient,
# which ships the themes under usr/share/icons/; the version is
# date-based (pkgver=$(date +%y.%m.%d), pkgrel=$(date +%H%M)), so there
# is no fixed upstream version to pin.
su - aurbuilder -c "cd /tmp/aurbuild && git clone --depth 1 https://gitlab.bigib.org/biglinux/bigicons-papient.git bigicons-papient-pkgbuild && cd bigicons-papient-pkgbuild/pkgbuild && makepkg --syncdeps --noconfirm"
find "/tmp/aurbuild/bigicons-papient-pkgbuild/pkgbuild" -maxdepth 1 -name '*.pkg.tar.zst' -exec cp {} /repo/ \;

# venom-mensagens: Venom's own WhatsApp + Telegram app (Carlos,
# Dec 8, 2026). It is NOT in the AUR and is not built here: the
# approved package is published in the Venom repo (forja-updates-)
# and travels in this profile as base64 — the same transport as the
# branding logos and the wallpaper — because the profile is pushed
# through the GitHub web UI. Decode it into /repo so build-iso.sh
# embeds it in the ISO's local repository and venom-pacstrap installs
# it into the target system: a fresh install must already come with
# Venom Mensagens (Carlos, Dec 8, 2026). The sha256 is pinned to the
# approved 1.0-2 package, so a corrupted or swapped staging file
# fails the build here, loudly, instead of shipping a broken app.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
base64 -d "${SCRIPT_DIR}/venom-mensagens-1.0-2-any.pkg.tar.zst.b64" \
  > /repo/venom-mensagens-1.0-2-any.pkg.tar.zst
printf '%s  %s\n' "682a36d2a8abe3af72affe5fb98e90b73d3d109251950f0fdfd9ae5687603b6b" \
  "/repo/venom-mensagens-1.0-2-any.pkg.tar.zst" | sha256sum -c -

# venom-monitor: Venom's own system monitor ("Monitor do Sistema",
# Carlos, Dec 9, 2026) — replaces the stock desktop system monitor
# (mate-system-monitor stays OUT of the manifests, per Carlos's
# Dec 7, 2026 rule: only Venom's own panel). It is a standalone,
# desktop-agnostic Venom app (Python + GTK4/libadwaita, no MATE/XFCE
# dependency), developed in its own workspace (~/workspace/venom-monitor)
# so the XFCE edition can ship it too. Same staging as venom-mensagens:
# NOT in the AUR, travels as base64 in scripts/, decoded into /repo
# here, sha256 pinned to the approved 1.0-1 package.
base64 -d "${SCRIPT_DIR}/venom-monitor-1.0-1-any.pkg.tar.zst.b64" \
  > /repo/venom-monitor-1.0-1-any.pkg.tar.zst
printf '%s  %s\n' "3c22af8335b904875596c989125f0ae6b6536e7f238f8fc84a94198c527c88ea" \
  "/repo/venom-monitor-1.0-1-any.pkg.tar.zst" | sha256sum -c -
