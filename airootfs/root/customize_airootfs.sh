#!/usr/bin/env bash
# Venom OS live-system setup. Runs once inside the live ISO at build time
# (archiso runs airootfs/root/customize_airootfs.sh after pacstrapping the
# live system). This file is the ONLY copy: unlike the old Arch profile,
# scripts/build-iso.sh does NOT rewrite it from a heredoc at build time,
# so what is here is what runs — no drift between two copies.
set -euo pipefail

systemctl enable NetworkManager.service
systemctl enable bluetooth.service
systemctl enable lightdm.service
systemctl enable pacman-init.service
systemctl set-default graphical.target

# systemd-backlight@.service is MASKED here, at build time: the mask is
# a symlink to /dev/null, and the GitHub web UI upload cannot deliver a
# symlink (the same limitation as the executable bit, below), so the
# profile cannot ship it as a static airootfs file — the repo copy has
# none, and check-venom.sh failed the first MATE build (run #1,
# 2026-12-09) for exactly that. Creating it here puts the mask in the
# live root, where venom-apply-desktop finds it (-L test) and copies it
# with cp -a into the installed system. venom-brightness-restore is the
# single owner of the backlight state; systemd-backlight must stay out.
ln -sf /dev/null /etc/systemd/system/systemd-backlight@.service

# Garante usuario live sem senha para rodar o instalador
if ! id -u liveuser >/dev/null 2>&1; then
  useradd -m -G wheel,network,audio,video,storage -s /bin/bash liveuser
  passwd -d liveuser
fi
# LightDM autologin (live only): /etc/pam.d/lightdm-autologin requires the
# user to be in the `autologin` group, and the group does not exist by
# default — without it autologin fails with "Authentication token
# manipulation error" and the live system stops at the greeter instead of
# reaching the desktop (proven in the QEMU test of build #116).
getent group autologin >/dev/null || groupadd -r autologin
usermod -aG autologin liveuser

# Venom scripts must be executable in the live ISO. Git stores every file
# as 0644 (the web UI cannot set the executable bit), and mkarchiso copies
# airootfs with those modes — so without this, the installer cannot run
# venom-pacstrap / venom-apply-desktop (it execs them directly,
# no shell), venom-os-release is skipped by its [[ -x ]] guard, and the
# Sobre app cannot launch from its icon. Fix it at build time, here:
# chmod the Venom commands in the live system. The installed system is
# safe either way — venom-pacstrap copies them with install -m 0755.
chmod 0755 /usr/local/bin/venom /usr/local/bin/venom-* || true

# The installer launcher must be executable in the live system: Caja shows
# the "untrusted application launcher" dialog for a non-executable .desktop
# file on the Desktop, so a double-click never opens the installer (the
# XFCE edition hit the same dialog in the QEMU retest of build #119,
# Dec 6, 2026). Git
# stores every file as 0644 (the web UI cannot set the executable bit),
# so set it here at build time: the skel file and the live user's copy
# (useradd -m copied skel when the live user was created above, before
# this chmod runs, so the live copy needs its own chmod). The installed
# system needs none of this: venom-pacstrap/venom-apply-desktop never
# copy Desktop/, so an installed desktop has no installer icon at all.
if [[ -f /etc/skel/Desktop/install-venom.desktop ]]; then
  chmod 0755 /etc/skel/Desktop/install-venom.desktop
fi
if [[ -f /home/liveuser/Desktop/install-venom.desktop ]]; then
  chmod 0755 /home/liveuser/Desktop/install-venom.desktop
fi

# The executable bit alone does NOT make Caja trust the launcher: like
# Nautilus (Caja is the MATE fork of the same file manager), it also
# requires the GVFS metadata attribute metadata::trusted set to "true",
# and shows the "untrusted application launcher" dialog without it
# (the XFCE edition needed the sibling mechanism, xfdesktop's
# xfce-exe-checksum, for the same dialog — build #120). This is the
# recipe Ubuntu's casper uses for the GNOME installer icon: set ONLY
# the trusted flag, as the live user, on a private session bus, before
# any user session exists. It must run AFTER the
# chmod block above because the flag is seeded on the final file
# (Exec=pkexec /usr/local/bin/venom-installer), and the value is read back and verified —
# a mismatch fails the build loudly instead of shipping an installer
# icon that opens a warning dialog. runuser keeps root's environment,
# so HOME is set explicitly: gio writes the metadata database under
# $HOME/.local/share/gvfs-metadata.
# Dec 7, 2026: builds #123 and #124 HUNG forever in this block — the
# session-bus / GVfs daemons spawned for the seeding can outlive their
# bus and hold the build's output pipes open, and a wedged metadata
# daemon can block gio indefinitely; the original block had no timeout
# anywhere, so the build sat silent for hours. Every external command
# below is therefore time-boxed (timeout --signal=KILL around both
# runuser and gio), fed /dev/null on stdin, and kept off the script's
# pipes (output discarded, or written to a regular file for the
# read-back — a daemon inheriting a file cannot block a reader, a
# daemon inheriting a pipe can), and any dbus/gvfs processes left
# behind for liveuser are killed after each step. The worst case is
# now a fast, loud build failure — never a hang. (Fix developed and
# verified in the local Arch chroot: happy path ~0.5s; a gio that
# sleeps forever is killed at 20s; a session bus that never answers
# is killed at 30s; a wrong read-back still fails the build.)
if [[ -f /home/liveuser/Desktop/install-venom.desktop ]]; then
  _venom_launcher_trust=true
  _venom_kill_leftovers() {
    pkill -KILL -u liveuser -f 'gvfsd|dbus-daemon|dbus-run-session' >/dev/null 2>&1 || true
  }
  if ! timeout --signal=KILL 30 runuser -u liveuser -- env HOME=/home/liveuser \
      dbus-run-session -- timeout --signal=KILL 20 gio set \
      /home/liveuser/Desktop/install-venom.desktop \
      metadata::trusted "$_venom_launcher_trust" </dev/null >/dev/null 2>&1; then
    _venom_kill_leftovers
    echo "ERROR: could not seed metadata::trusted for the installer launcher" >&2
    exit 1
  fi
  _venom_kill_leftovers
  _venom_launcher_info=$(mktemp)
  if ! timeout --signal=KILL 30 runuser -u liveuser -- env HOME=/home/liveuser \
      dbus-run-session -- timeout --signal=KILL 20 gio info \
      /home/liveuser/Desktop/install-venom.desktop </dev/null >"$_venom_launcher_info" 2>/dev/null; then
    _venom_kill_leftovers
    rm -f "$_venom_launcher_info"
    echo "ERROR: could not read back metadata::trusted for the installer launcher" >&2
    exit 1
  fi
  _venom_kill_leftovers
  _venom_launcher_readback=$(sed -n 's/.*metadata::trusted: //p' "$_venom_launcher_info")
  rm -f "$_venom_launcher_info"
  if [[ $_venom_launcher_readback != "$_venom_launcher_trust" ]]; then
    echo "ERROR: metadata::trusted read-back mismatch (got '${_venom_launcher_readback}', want '${_venom_launcher_trust}')" >&2
    exit 1
  fi
  # gvfsd-fuse mounts /home/liveuser/.gvfs while the gio calls above run;
  # with the daemon killed that mount is stale, and the chown -R of the
  # live user's home later in this script dies on it (build #125 failed
  # exactly there). Unmount it and drop the mountpoint; the live session
  # recreates it on demand.
  umount /home/liveuser/.gvfs >/dev/null 2>&1 || umount -l /home/liveuser/.gvfs >/dev/null 2>&1 || true
  rm -rf /home/liveuser/.gvfs >/dev/null 2>&1 || true
  unset _venom_launcher_trust _venom_launcher_readback _venom_launcher_info
  unset -f _venom_kill_leftovers
fi

echo "%wheel ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/99-wheel-nopasswd
chmod 0440 /etc/sudoers.d/99-wheel-nopasswd

# Live session ONLY in Portuguese (Brazil): Venom OS is Brazilian-only, so
# no other language is installed. Every other UTF-8 locale line in
# locale.gen is commented out first, then only pt_BR.UTF-8 is enabled.
# Verified on real Arch: after this, `locale -a` shows only C/POSIX plus
# pt_BR.utf8, so the live system offers only Português (Brasil).
# The installer UI opens in pt-BR, and the installer's default keyboard
# is the Brazilian layout (br, ABNT2). Console keymap is
# Brazilian ABNT2 (br-abnt2.map.gz ships in the kbd package).
sed -i -e 's/^[^#].*UTF-8/#&/' -e 's/^#pt_BR.UTF-8 UTF-8/pt_BR.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
echo 'LANG=pt_BR.UTF-8' > /etc/locale.conf
echo 'KEYMAP=br-abnt2' > /etc/vconsole.conf
# Live clock in São Paulo time (UTC would be 3h off).
ln -sf /usr/share/zoneinfo/America/Sao_Paulo /etc/localtime

# Papirus folders in blue, as in the Venom stable profile
# (venom-live-setup: papirus-folders -C blue --theme Papirus-Dark).
if command -v papirus-folders >/dev/null 2>&1; then
  papirus-folders -C blue --theme Papirus-Dark || true
fi

# Venom icon-theme overlay (blue tray icons): generate it at build time
# from the installed theme files instead of shipping 281 static SVGs
# (282 files through the GitHub web UI is not viable, and the overlay is
# DERIVED anyway). The tray icons are the BigCommunity theme's icons
# (Papirus-Dark's 22x22 symbolic sets, copied verbatim into
# bigicons-papient-dark at package build time) recolored to Venom blue
# #2588ff, so the bar is Venom's own look, not a copy of Big Linux
# (Carlos chose the BLUE version, Dec 6, 2026). Everything else falls
# through to bigicons-papient-dark (then Papirus-Dark).
# Sources are present here because customize runs after pacstrap installs
# the live packages (papirus-icon-theme, bigicons-papient).
# Idempotent: re-running copies the originals
# again and recolors them, so the result is the same every time.
# A single missing source file only warns; a missing source dir fails
# the build loudly (the theme would be silently broken otherwise).
_venom_status_src=/usr/share/icons/Papirus-Dark/22x22/symbolic/status
_venom_apps_src=/usr/share/icons/hicolor/16x16/apps
_venom_devices_src=/usr/share/icons/Papirus-Dark/16x16/devices
_venom_devsym_src=/usr/share/icons/Papirus-Dark/22x22/symbolic/devices
for _venom_dir in "$_venom_status_src" "$_venom_apps_src" "$_venom_devices_src" "$_venom_devsym_src"; do
  if [[ ! -d $_venom_dir ]]; then
    echo "ERROR: Venom overlay source dir is missing: $_venom_dir" >&2
    exit 1
  fi
done
install -d /usr/share/icons/venom/22x22/symbolic/status /usr/share/icons/venom/22x22/symbolic/devices /usr/share/icons/venom/16x16/apps /usr/share/icons/venom/16x16/devices
shopt -s nullglob
_venom_copied=0
# Papirus symbolic files use a 5-color stylesheet (#dfdfdf light gray,
# #4285f4 blue, #ff9800 orange, #4caf50 green, #f44336 red); replace all
# five with Venom blue — plus #444444, which is the ColorScheme-Text
# (main) color in 6 of the notification/volume/battery icons
# (notification-disabled-new, audio-volume-headphones/muted-headphones/
# muted-blocking-headphones/overamplified, battery-ac-adapter) and in 12
# network/bluetooth icons: without it those render gray while the rest
# render blue. The only dark details left alone are #000000 (and the
# dark grays #3a3b39/#666666 in a few icons).
# The network* and bluetooth* families are the systray icons: nm-applet
# (network-wired-activated, network-wireless-signal-*, network-vpn-*, ...)
# and blueman (bluetooth-active/disabled, ...). They were missing from
# the overlay in build #119, so the systray fell through to the gray
# parent theme — the wired icon in the #119 tray is
# network-wired-activated-symbolic (no network-wired-symbolic.svg exists
# in Papirus-Dark). The whole families are copied, like battery* (61
# files), so every state the applets can request is covered.
for _venom_src in "$_venom_status_src"/notification*.svg \
                 "$_venom_status_src"/audio-volume*.svg \
                 "$_venom_status_src"/battery*.svg \
                 "$_venom_status_src"/network*.svg \
                 "$_venom_status_src"/bluetooth*.svg; do
  sed -e 's/#dfdfdf/#2588ff/g' -e 's/#4285f4/#2588ff/g' \
      -e 's/#ff9800/#2588ff/g' -e 's/#4caf50/#2588ff/g' \
      -e 's/#f44336/#2588ff/g' -e 's/#444444/#2588ff/g' "$_venom_src" \
    > "/usr/share/icons/venom/22x22/symbolic/status/$(basename "$_venom_src")"
  _venom_copied=$((_venom_copied + 1))
done
# The tray's wired-network icon is requested as network-wired-symbolic
# in the DEVICES context, not Status (proven by Gtk.IconTheme lookups in
# the #120 live session, Dec 7, 2026: it resolved to the parent theme
# because the overlay had no 22x22/symbolic/devices dir at all). Copy
# the devices-context network*/bluetooth* families the same way, so the
# venom theme is the source of every tray glyph name the applets use.
for _venom_src in "$_venom_devsym_src"/network*.svg \
                 "$_venom_devsym_src"/bluetooth*.svg; do
  sed -e 's/#dfdfdf/#2588ff/g' -e 's/#4285f4/#2588ff/g' \
      -e 's/#ff9800/#2588ff/g' -e 's/#4caf50/#2588ff/g' \
      -e 's/#f44336/#2588ff/g' -e 's/#444444/#2588ff/g' "$_venom_src" \
    > "/usr/share/icons/venom/22x22/symbolic/devices/$(basename "$_venom_src")"
  _venom_copied=$((_venom_copied + 1))
done
if [[ -f $_venom_devices_src/input-keyboard.svg ]]; then
  sed -e 's/#dfdfdf/#2588ff/g' -e 's/#4285f4/#2588ff/g' \
      -e 's/#ff9800/#2588ff/g' -e 's/#4caf50/#2588ff/g' \
      -e 's/#f44336/#2588ff/g' -e 's/#444444/#2588ff/g' "$_venom_devices_src/input-keyboard.svg" \
    > /usr/share/icons/venom/16x16/devices/input-keyboard.svg
  _venom_copied=$((_venom_copied + 1))
else
  echo "Warning: Venom overlay is missing tray icon: 16x16/devices/input-keyboard.svg" >&2
fi
shopt -u nullglob
if [[ $_venom_copied -eq 0 ]]; then
  echo "ERROR: Venom overlay generated 0 tray icons, aborting" >&2
  exit 1
elif [[ $_venom_copied -ne 286 ]]; then
  echo "Warning: Venom overlay generated $_venom_copied of 286 tray icons (expected 286)" >&2
fi
cat > /usr/share/icons/venom/index.theme <<'VENOM_THEME'
[Icon Theme]
Name=Venom
Comment=Venom OS icon theme
Inherits=bigicons-papient-dark
Directories=22x22/symbolic/status,22x22/symbolic/devices,16x16/apps,16x16/devices

# Venom differentiation (Carlos, Dec 6, 2026): the tray icons are the
# BigCommunity theme's icons recolored to Venom blue #2588ff, so the
# bar is Venom's own look, not a copy of Big Linux. Everything else
# falls through to bigicons-papient-dark (then Papirus-Dark).

[22x22/symbolic/status]
Context=Status
Size=22
Type=Fixed

[22x22/symbolic/devices]
Context=Devices
Size=22
Type=Fixed

[16x16/apps]
Context=Applications
Size=16
Type=Fixed

[16x16/devices]
Context=Devices
Size=16
Type=Fixed
VENOM_THEME
unset _venom_status_src _venom_apps_src _venom_devices_src _venom_devsym_src _venom_dir _venom_src _venom_copied

# Icon caches for the themes this script modifies AFTER pacstrap: the
# pacman hook generates icon-theme.cache during pacstrap, but the venom
# overlay is created above (no cache at all without this) and
# papirus-folders recolors Papirus-Dark earlier in this script (which
# makes its pacstrap-time cache stale). Without a valid cache, GTK
# re-scans the theme directories on icon lookups — the tray/menu icons
# at every login. Regenerate both caches, plus hicolor's (build-iso.sh
# writes the venom.png / venom-menu.png app icons into it before
# mkarchiso, also after any hook ran). Warn-only: a missing cache is a
# slowdown, never a failure — GTK falls back to scanning.
# Verified in the Arch bench (Dec 8, 2026): a replica of the overlay
# (286 SVGs in this MATE edition — the XFCE edition's 287 minus the
# clipman icon, which has no MATE counterpart — same index.theme) gets a valid cache and Gtk resolves the
# tray icon names from it; on Papirus-Dark, 100 cold lookups took
# 338 ms with the cache vs 393 ms without (warm page cache — the gap
# is larger on a cold boot).
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  for _venom_theme in venom Papirus-Dark hicolor; do
    gtk-update-icon-cache -f "/usr/share/icons/$_venom_theme" >/dev/null 2>&1 \
      || echo "Warning: could not refresh icon cache for $_venom_theme" >&2
  done
  unset _venom_theme
fi

# Bibata cursor trim (Dec 9, 2026 — the MATE ISO came out at 2.01 GiB,
# over GitHub's 2 GiB per-file Release limit, so the Release publish
# failed). The AUR bibata-cursor-theme package ships TWELVE variants
# (~28 MB each, ~337 MB installed) but Venom only ever uses
# Bibata-Modern-Classic — it is the cursor in the GTK settings.ini
# below and in the dconf defaults. The other eleven variants are dead
# weight in the live image, so they are removed HERE, in the live root
# only: the installed system still gets the full package from the repo
# via pacstrap (venom-pacstrap never copies /usr/share/icons/Bibata*),
# so every variant stays available after install. Keeps the ISO ~280 MB
# lighter with zero visible change.
for _venom_cursor in /usr/share/icons/Bibata-*; do
  case "$_venom_cursor" in
    */Bibata-Modern-Classic) ;;
    *) rm -rf "$_venom_cursor" ;;
  esac
done
unset _venom_cursor

# MATE / GTK defaults for the live user (Materia-dark, venom, Noto Sans).
# The panel layout ships as a static mate-panel layout file
# (/usr/share/mate-panel/layouts/venom.layout in the profile) and the
# desktop settings (layout choice, themes, wallpaper, Marco, Caja) as
# a dconf system database: the keyfile sources ship under
# /etc/dconf/db/local.d in the profile and are compiled HERE, at build
# time, because the compiled database is a binary that must match the
# live root (the same reason the icon caches above are regenerated
# here). /etc/dconf/profile/user (also a static profile file) makes
# every session read that database. venom-pacstrap copies the whole
# /etc/dconf tree into the installed system.
if command -v dconf >/dev/null 2>&1; then
  dconf update || echo "Warning: dconf update failed; MATE defaults may not apply" >&2
else
  echo "Warning: dconf is not installed; MATE defaults may not apply" >&2
fi

# GTK settings.ini for the live user and the skel (Materia-dark,
# venom icons, Bibata cursor, Noto Sans). MATE's settings daemon
# applies the same values from the dconf defaults above; settings.ini
# covers the GTK apps that read the file directly — the same pair of
# files the XFCE edition ships.
install -d /home/liveuser/.config/gtk-3.0 /home/liveuser/.config/gtk-4.0 /home/liveuser/.config/shelly
install -d /etc/skel/.config/gtk-3.0 /etc/skel/.config/gtk-4.0 /etc/skel/.config/shelly

cat > /etc/skel/.config/gtk-3.0/settings.ini <<'GTKINI'
[Settings]
gtk-theme-name=Materia-dark
gtk-icon-theme-name=venom
gtk-cursor-theme-name=Bibata-Modern-Classic
gtk-cursor-theme-size=24
gtk-font-name=Noto Sans 10
gtk-application-prefer-dark-theme=1
gtk-enable-animations=false
GTKINI
cp /etc/skel/.config/gtk-3.0/settings.ini /home/liveuser/.config/gtk-3.0/settings.ini
# NO GTK3 user CSS ships in Venom (Carlos, Dec 8, 2026): in the XFCE
# edition a panel border-radius rule here painted dark disks behind
# the bar's icons, and the CSS-override black theme ("barra pretona" /
# venom-tema) was likewise rejected and removed. The rule carries
# over to this edition unchanged: no gtk-3.0/gtk.css in skel, icons
# perfectly straight. The check script asserts it.

# Same dark theme for modern GTK4 apps (e.g. Shelly, the Venom store), so
# they do not fall back to the stock light GTK4 look.
cat > /etc/skel/.config/gtk-4.0/settings.ini <<'GTKINI'
[Settings]
gtk-theme-name=Materia-dark
gtk-icon-theme-name=venom
gtk-cursor-theme-name=Bibata-Modern-Classic
gtk-cursor-theme-size=24
gtk-font-name=Noto Sans 10
gtk-application-prefer-dark-theme=1
gtk-enable-animations=false
GTKINI
cp /etc/skel/.config/gtk-4.0/settings.ini /home/liveuser/.config/gtk-4.0/settings.ini
# Venom blue accent for GTK4 apps (Shelly in "system" theme mode
# reads accent_bg_color from here), and the Shelly settings that
# select that mode. This is the exact v1 accent file — accent only,
# no surface palette (the venom-tema black palette was rejected and
# removed, Dec 8, 2026). Both files ship as static files under
# /etc/skel/.config in the profile, so they are already in the live
# /etc/skel; copy them to the live user too.
cp /etc/skel/.config/gtk-4.0/gtk.css /home/liveuser/.config/gtk-4.0/gtk.css
cp -a /etc/skel/.config/shelly /home/liveuser/.config/shelly

chown -R liveuser:liveuser /home/liveuser

# Venom OS identity: the live system must identify as Venom OS, not Arch
# Linux (os-release comes from the Arch `filesystem` package).
if [[ -x /usr/local/bin/venom-os-release ]]; then
  /usr/local/bin/venom-os-release
fi

# Shelly ships 100% ORIGINAL in this edition (Carlos, Dec 9, 2026:
# every app keeps its original name and icon — a Venom-branded
# shortcut over someone else's app is gambiarra). So this script
# must NOT touch the shelly package's own menu entry in any way: no
# hiding, no renaming. And no override of that entry may ship as a
# static file in airootfs/usr/share/applications either: mkarchiso
# copies airootfs into the live root BEFORE pacstrap installs
# packages, so pacman would refuse to install shelly (the package's
# desktop file "exists in filesystem" — build run #107 failed on
# exactly this). venom-pacstrap copies the package's pristine entry
# from the live root into the installed system, exactly as shipped.

# Hide the generic MATE "About" menu entry: the system monitor/information
# is "Sobre o Venom OS", not "About MATE" (Carlos, Dec 6, 2026: the
# Venom monitor goes in place of the desktop's own one). Set
# NoDisplay=true on the package file at build time — never a static
# file in airootfs (that broke the build in run #107).
# venom-pacstrap does the same for the installed system.
about_desktop=/usr/share/applications/mate-about.desktop
if [[ -f $about_desktop ]]; then
  if grep -q '^NoDisplay=' "$about_desktop"; then
    sed -i 's/^NoDisplay=.*/NoDisplay=true/' "$about_desktop"
  else
    printf '%s\n' 'NoDisplay=true' >> "$about_desktop"
  fi
fi
