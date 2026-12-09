#!/usr/bin/env bash
# Static checks for the Venom OS ISO profile (flat archiso layout).
# Run from the repository root: bash scripts/check-venom.sh
# The profile root IS the repo root (flat layout): profiledef.sh,
# packages.x86_64, pacman.conf, airootfs/, syslinux/, efiboot/,
# branding/, scripts/, .github/.
set -Eeuo pipefail
python3 - <<'PY'
from pathlib import Path
import re
import xml.etree.ElementTree as ET
import yaml

root = Path(".")

# --- NO ENDEAVOUR: nothing from EndeavourOS may appear anywhere ---
# Carlos, Dec 5, 2026: no welcome/start screen, no logos, no names, no
# GRUB theme — only Venom OS identity. This scan covers every text file
# in the profile (layout, manifests, installer files, boot config,
# scripts, workflows). Excluded, with reason:
#   * README.md — documentation, not the profile (its layout paragraph
#     no longer credits the base distribution).
#   * scripts/check-venom.sh — this file itself (its grep patterns
#     name the forbidden strings).
#   * *.b64 / *.png — base64-encoded / binary images, not text; the
#     forbidden substring could appear in encoded data by chance.
#   * .git, scripts/work, scripts/out — version control / build output,
#     not the profile.
_forbidden = re.compile(r"endeavour|eos[-_]", re.IGNORECASE)
_excluded = {"README.md", "scripts/check-venom.sh"}
for _path in sorted(root.rglob("*")):
    if not _path.is_file():
        continue
    if ".git" in _path.parts or "work" in _path.parts or "out" in _path.parts:
        continue
    _rel = _path.relative_to(root).as_posix()
    if _rel in _excluded or _path.suffix in {".b64", ".png"}:
        continue
    _text = _path.read_text(encoding="utf-8", errors="ignore")
    assert not _forbidden.search(_text), f"Endeavour reference found in {_rel}"
    assert "dracut" not in _text.lower(), f"dracut reference found in {_rel} (Venom uses mkinitcpio, not dracut)"
    assert "endeavour" not in _rel.lower() and "eos-" not in _rel.lower(), f"Endeavour filename in the profile: {_rel}"
    assert "dracut" not in _rel.lower(), f"dracut filename in the profile: {_rel}"
    assert "splash.png" not in _rel.lower(), f"Boot splash image in the profile: {_rel} (Venom has no branded boot image yet)"

# --- NO FERDIUM: Venom Mensagens replaces it, no duplicated apps ---
# Carlos, Dec 8, 2026: "tira o Ferdium, fica só o Venom Mensagens" —
# the old messaging app must not be built, staged, installed, pinned
# or referenced anywhere in the profile. Same scan shape as the
# Endeavour scan above, but README.md is NOT excluded here (it no
# longer mentions the app either). Excluded, with reason:
#   * scripts/check-venom.sh — this file itself (its grep
#     patterns name the forbidden string).
#   * *.b64 / *.png — base64-encoded / binary images, not text; the
#     forbidden substring could appear in encoded data by chance.
#   * .git, scripts/work, scripts/out — version control / build
#     output, not the profile.
_no_ferdium = re.compile(r"ferdium", re.IGNORECASE)
for _path in sorted(root.rglob("*")):
    if not _path.is_file():
        continue
    if ".git" in _path.parts or "work" in _path.parts or "out" in _path.parts:
        continue
    _rel = _path.relative_to(root).as_posix()
    if _rel == "scripts/check-venom.sh" or _path.suffix in {".b64", ".png"}:
        continue
    _text = _path.read_text(encoding="utf-8", errors="ignore")
    assert not _no_ferdium.search(_text), f"Ferdium reference found in {_rel} (Venom Mensagens replaced it)"
    assert "ferdium" not in _rel.lower(), f"Ferdium filename in the profile: {_rel}"

# --- NO venom-mensagens 1.0-1: the rejected skinned build stays out ---
# Carlos rejected 1.0-1 (it forced a Venom skin over the stock
# WhatsApp/Telegram pages) and removed it himself; 1.0-2 (stock
# services, no skin, links open inside the app) replaced it. The old
# version's filename and sha256 must not be referenced anywhere in
# the profile. The needles are assembled in pieces so this check does
# not itself contain them. Same scan shape as the Ferdium scan above.
# Excluded from the content scan, with reason:
#   * scripts/check-venom.sh — this file itself.
#   * *.b64 / *.png contents — base64-encoded / binary data, not
#     text (filenames are still checked for every file).
#   * .git, scripts/work, scripts/out — version control / build
#     output, not the profile.
_old_mensagens_name = "venom-mensagens-" + "1.0" + "-1"
_old_mensagens_sha = "11fa5338a5d9b498ccb9fbe2bf992ccc10e7a1e6" + "d97c5bb290302893e1215b3f"
assert not (root / "scripts" / (_old_mensagens_name + "-any.pkg.tar.zst.b64")).exists(), "The rejected venom-mensagens 1.0-1 package transport must not be staged in the profile"
for _path in sorted(root.rglob("*")):
    if not _path.is_file():
        continue
    if ".git" in _path.parts or "work" in _path.parts or "out" in _path.parts:
        continue
    _rel = _path.relative_to(root).as_posix()
    assert _old_mensagens_name not in _rel, f"Rejected venom-mensagens 1.0-1 filename in the profile: {_rel}"
    if _rel == "scripts/check-venom.sh" or _path.suffix in {".b64", ".png"}:
        continue
    _text = _path.read_text(encoding="utf-8", errors="ignore")
    assert _old_mensagens_name not in _text, f"Rejected venom-mensagens 1.0-1 reference found in {_rel} (1.0-2 replaced it)"
    assert _old_mensagens_sha not in _text, f"Rejected venom-mensagens 1.0-1 sha256 found in {_rel} (1.0-2 replaced it)"

# --- NO OLD INSTALLER: the third-party installer is gone entirely ---
# Carlos, Dec 8, 2026: remove every trace of the old installer —
# "não existe isso mais; acaba confundindo". The installer is Venom's
# own venom-installer (Python/GTK4) driving venom-pacstrap and
# venom-apply-desktop; the old installer's package, config tree,
# branding component and polkit rule were all removed. Its name must
# not survive anywhere in the profile — not in a package list, a
# config, a comment or a filename. The needle is assembled in pieces
# so this check does not itself contain it. Same scan shape as the
# Ferdium scan above. Excluded from the content scan, with reason:
#   * scripts/check-venom.sh — this file itself.
#   * *.b64 / *.png contents — base64-encoded / binary data, not
#     text (filenames are still checked for every file).
#   * .git, scripts/work, scripts/out — version control / build
#     output, not the profile.
_old_installer = "cala" + "mares"
_old_installer_re = re.compile(_old_installer, re.IGNORECASE)
assert not (root / _old_installer).exists(), "The old installer config tree must stay removed"
for _path in sorted(root.rglob("*")):
    if ".git" in _path.parts or "work" in _path.parts or "out" in _path.parts:
        continue
    _rel = _path.relative_to(root).as_posix()
    assert not _old_installer_re.search(_rel), f"Old installer name in a profile path: {_rel}"
    if not _path.is_file():
        continue
    if _rel == "scripts/check-venom.sh" or _path.suffix in {".b64", ".png"}:
        continue
    _text = _path.read_text(encoding="utf-8", errors="ignore")
    assert not _old_installer_re.search(_text), f"Old installer reference found in {_rel} (the installer is venom-installer)"

# The EOS repo and keyring must not be configured anywhere.
for _conf in ("pacman.conf", "airootfs/etc/pacman.conf", "airootfs/etc/pacman-venom.conf", "airootfs/usr/share/venom/pacman.conf"):
    _text = (root / _conf).read_text()
    assert "[endeavouros]" not in _text, f"[endeavouros] repo must not be in {_conf}"
    assert "endeavouros-mirrorlist" not in _text, f"EOS mirrorlist must not be in {_conf}"
    assert "endeavouros-keyring" not in _text, f"EOS keyring must not be in {_conf}"

# --- Venom installer: venom-installer + venom-pacstrap + venom-apply-desktop ---
# The installer is Venom's own graphical installer (Python/GTK4,
# Carlos, Dec 7, 2026): a single file in the live airootfs that runs
# the whole install itself — partitioning, mounting, users, services,
# bootloader — and delegates only the package installation to
# venom-pacstrap (the anti-pure-Arch lock) and the desktop seeding to
# venom-apply-desktop. There is no third-party installer framework:
# no installer package, config tree or module configs exist anymore
# (the profile-wide scan above locks the old name out).
installer_path = root / "airootfs/usr/local/bin/venom-installer"
assert installer_path.exists(), "venom-installer is missing from the live airootfs"
installer_text = installer_path.read_text(encoding="utf-8")
assert 'PACSTRAP = "/usr/local/bin/venom-pacstrap"' in installer_text, "venom-installer must delegate package installation to venom-pacstrap"
assert 'APPLY_DESKTOP = "/usr/local/bin/venom-apply-desktop"' in installer_text, "venom-installer must delegate the desktop seeding to venom-apply-desktop"
assert "[PACSTRAP, TARGET]" in installer_text, "venom-installer must run venom-pacstrap with the target root"
assert "[APPLY_DESKTOP, TARGET]" in installer_text, "venom-installer must run venom-apply-desktop with the target root"
assert '["/usr/local/bin/venom-installer"]="0:0:755"' in (root / "profiledef.sh").read_text(), "profiledef must mark venom-installer executable"
# Step order matters for the Venom desktop: pacstrap seeds the
# target's /etc/skel BEFORE the user step creates the user (useradd -m
# copies /etc/skel into the new home), and venom-apply-desktop applies
# the config to the user's home AFTER the user exists.
_steps_block = installer_text[installer_text.index("STEPS = ("):]
assert _steps_block.index('"step_pacstrap"') < _steps_block.index('"step_users"') < _steps_block.index('"step_apply_desktop"'), "Install order must be pacstrap, then users, then venom-apply-desktop"
# Btrfs only, with the Venom subvolume layout (the installed system's
# GRUB cmdline boots rootflags=subvol=@).
for _sub in ('("@", "/")', '("@home", "/home")', '("@cache", "/var/cache")', '("@log", "/var/log")'):
    assert _sub in installer_text, f"venom-installer must create the Btrfs subvolume {_sub}"
assert 'SWAP_SUBVOLUME = "@swap"' in installer_text, "venom-installer must create the @swap subvolume"
assert '"mkfs.btrfs"' in installer_text, "venom-installer must format the root partition as Btrfs"
# Defaults: São Paulo timezone, Brazilian ABNT2 keyboard, and the
# services the installed system enables (NetworkManager, bluetooth,
# LightDM, snapshot scheduling, weekly TRIM).
assert 'DEFAULT_TIMEZONE = "America/Sao_Paulo"' in installer_text, "venom-installer default timezone must be America/Sao_Paulo"
assert '("Português (Brasil) — ABNT2", "br", "abnt2", "abnt2", "br-abnt2")' in installer_text, "venom-installer keyboard page must default to Brazilian ABNT2"
for _unit in ("NetworkManager.service", "bluetooth.service", "lightdm.service", "cronie.service", "grub-btrfsd.service", "venom-recovery-setup.service", "venom-brightness-restore.service", "fstrim.timer"):
    assert f'"{_unit}"' in installer_text, f"venom-installer must enable {_unit} on the installed system"
# Bootloader: GRUB, branded Venom OS, with the removable fallback path.
assert '"--bootloader-id=Venom OS"' in installer_text, "venom-installer must install GRUB as 'Venom OS'"
assert '"--removable"' in installer_text, "venom-installer must also install the EFI fallback bootloader"
assert '"grub-mkconfig"' in installer_text, "venom-installer must generate the GRUB config"
# Login screen: LightDM pinned to the MATE session.
assert "user-session=mate" in installer_text, "venom-installer must pin the installed LightDM session to mate"

# --- Profile identity (profiledef.sh) ---
profiledef_text = (root / "profiledef.sh").read_text()
assert 'iso_name="venom-mate"' in profiledef_text, "profiledef iso_name must be venom-mate"
assert 'iso_label="VENOM_' in profiledef_text, "profiledef iso_label must be VENOM_..."
assert 'iso_publisher="Venom OS"' in profiledef_text, "profiledef iso_publisher must be Venom OS"
assert 'iso_application="Venom OS Live ISO"' in profiledef_text, "profiledef iso_application must be Venom OS Live ISO"
assert "bootmodes=('bios.syslinux' 'uefi.systemd-boot')" in profiledef_text, "profiledef must boot BIOS (syslinux) and UEFI (systemd-boot)"
assert "'-comp' 'zstd'" in profiledef_text, "profiledef must compress the live image with zstd"
for _perm in ('["/etc/shadow"]="0:0:400"', '["/root"]="0:0:750"', '["/root/customize_airootfs.sh"]="0:0:755"'):
    assert _perm in profiledef_text, f"profiledef is missing file permission {_perm}"
assert '["/etc/gshadow"]' not in profiledef_text, "profiledef must not list /etc/gshadow (no such file in airootfs)"
assert '["/etc/sudoers.d"]' not in profiledef_text, "profiledef must not list /etc/sudoers.d (no such dir in airootfs)"

# --- Live boot: the initramfs must carry the archiso hooks, or the ISO drops to
# emergency mode ("You are in emergency mode") because nothing can mount the live
# system. mkarchiso copies airootfs BEFORE pacstrap installs the kernel, so this
# drop-in is what makes the kernel's mkinitcpio include the archiso hooks.
# (Run #110 booted into emergency mode exactly because this file was missing.)
_archiso_conf = root / "airootfs/etc/mkinitcpio.conf.d/archiso.conf"
assert _archiso_conf.exists(), "Live airootfs is missing etc/mkinitcpio.conf.d/archiso.conf (initramfs would have no archiso hook)"
_archiso_conf_text = _archiso_conf.read_text()
assert "archiso" in _archiso_conf_text and "archiso_loop_mnt" in _archiso_conf_text, "archiso.conf HOOKS must include archiso and archiso_loop_mnt"
# The live root account must be unlocked (stock archiso behaviour), otherwise the
# emergency shell cannot open a console ("Cannot open access to console, the root
# account is locked"). The installed system's shadow is written by the
# installer's user step, so
# this only affects the live session.
_shadow = root / "airootfs/etc/shadow"
assert _shadow.exists(), "Live airootfs is missing etc/shadow (live root would be locked)"
assert _shadow.read_text().splitlines()[0].startswith("root::"), "Live etc/shadow must have root unlocked (empty password field)"

# --- Boot: syslinux + systemd-boot entries must boot the LTS kernel ---
syslinux_dir = root / "syslinux"
for _cfg in ("syslinux.cfg", "archiso_head.cfg", "archiso_sys.cfg", "archiso_sys-linux.cfg", "archiso_tail.cfg", "archiso_pxe.cfg", "archiso_pxe-linux.cfg"):
    assert (syslinux_dir / _cfg).exists(), f"syslinux boot config {_cfg} is missing"
head = (syslinux_dir / "archiso_head.cfg").read_text()
assert "MENU TITLE Venom OS" in head, "Boot menu title must be Venom OS"
assert "MENU BACKGROUND" not in head, "Boot menu must not reference a background image (no branded boot image yet)"
sys_linux = (syslinux_dir / "archiso_sys-linux.cfg").read_text()
assert "vmlinuz-linux-lts" in sys_linux and "initramfs-linux-lts.img" in sys_linux, "syslinux entries must boot the LTS kernel"
assert not re.search(r"vmlinuz-linux(?!-lts)", sys_linux), "syslinux entries must never reference the regular linux kernel"
assert "initramfs-linux.img" not in sys_linux, "syslinux entries must never reference the regular initramfs"
assert "Venom OS" in sys_linux, "syslinux menu labels must say Venom OS"
pxe_linux = (syslinux_dir / "archiso_pxe-linux.cfg").read_text()
assert "vmlinuz-linux-lts" in pxe_linux and "initramfs-linux-lts.img" in pxe_linux, "PXE entries must boot the LTS kernel too"
assert not re.search(r"vmlinuz-linux(?!-lts)", pxe_linux), "PXE entries must never reference the regular linux kernel"
efiboot_entries = root / "efiboot/loader/entries"
assert (root / "efiboot/loader/loader.conf").read_text().splitlines()[0] == "default venom-x86_64-linux.conf", "systemd-boot must default to the Venom LTS entry"
for _entry in ("venom-x86_64-linux.conf", "venom-x86_64-linux-fallback.conf"):
    _entry_text = (efiboot_entries / _entry).read_text()
    assert "vmlinuz-linux-lts" in _entry_text and "initramfs-linux-lts.img" in _entry_text, f"UEFI entry {_entry} must boot the LTS kernel"
    assert not re.search(r"vmlinuz-linux(?!-lts)", _entry_text), f"UEFI entry {_entry} must never reference the regular linux kernel"
    assert "Venom OS" in _entry_text, f"UEFI entry {_entry} must be titled Venom OS"
assert "memtest86x64.efi" in (efiboot_entries / "venom-x86_64-memtest86+.conf").read_text(), "UEFI memtest entry is missing"

manifest = root / "airootfs/usr/share/venom/installed-packages.x86_64"
packages = [line.strip() for line in manifest.read_text().splitlines() if line.strip() and not line.lstrip().startswith("#")]
assert {"base", "linux-lts", "linux-firmware", "intel-ucode", "amd-ucode", "mkinitcpio", "btrfs-progs", "grub", "efibootmgr", "xorg-server", "mesa", "mate-panel", "marco", "caja", "mate-session-manager", "mate-settings-daemon", "mate-control-center", "mate-terminal", "dconf"} <= set(packages), "Installed manifest is missing base system or MATE packages"
# VA-API video acceleration (Carlos, Dec 9, 2026 — videos must play
# smooth on the weak i3, no stutter): BOTH Intel libva drivers so
# libva auto-selects per iGPU generation (intel-media-driver = iHD,
# Gen8+; libva-intel-driver = i965, older), plus libva-utils (vainfo).
assert {"intel-media-driver", "libva-intel-driver", "libva-utils"} <= set(packages), "Installed manifest is missing the VA-API stack (Intel hardware video decoding)"
assert not any("plank" in p or "brave" in p or "ashyterm" in p for p in packages), "Installed manifest must not contain Plank, Brave or ashyterm"
assert {"firefox", "shelly"} <= set(packages), "Installed manifest must include Firefox (browser) and Shelly (store)"
assert {"venom-mensagens"}.isdisjoint(packages), "Venom Mensagens must be appended from the generated ISO repository"
assert not any("pamac" in pkg for pkg in packages), "Pamac was removed: Shelly is the only store"
assert "snapd" not in packages, "Snap was removed: the store uses Flatpak and Arch Linux only, no Snap"
assert {"papirus-folders", "bibata-cursor-theme"} <= set(packages), "Installed system is missing Papirus folders or Bibata cursor"
# BigCommunity icon theme (Carlos approved, Dec 6, 2026): bigicons-papient
# (dark variant bigicons-papient-dark) is the icon theme, built on top of
# papirus-icon-theme, which must stay installed as its base.
assert {"bigicons-papient", "papirus-icon-theme"} <= set(packages), "Installed system is missing the BigCommunity icon theme (bigicons-papient) or its Papirus base"
assert "xfce4" not in packages and "xfce4-goodies" not in packages, "Installed manifest must use explicit packages, not interactive groups"
# This is the MATE edition: no XFCE package may be installed (Caja
# replaces Thunar; there is no xfdesktop/xfconf under MATE).
assert not any(p.startswith("xfce4-") or p.startswith("thunar") or p in {"xfwm4", "xfdesktop", "tumbler"} for p in packages), "Installed manifest must not contain XFCE packages (this is the MATE edition)"
assert "mate" not in packages and "mate-extra" not in packages, "Installed manifest must use explicit MATE packages, not the interactive mate/mate-extra groups"
assert "dconf" in packages, "dconf must be installed (it carries the Venom MATE defaults)"
assert len(packages) == len(set(packages)), "Installed package manifest contains duplicates"

# pacman configs: live (airootfs), profile (mkarchiso), clean installed.
live_pacman = (root / "airootfs/etc/pacman.conf").read_text()
assert "[venom-aur]" in live_pacman, "Live pacman config is missing the AUR repository section"
assert "Server = file:///usr/share/venom/repo" in live_pacman, "Live AUR repository path is incorrect"
assert "[customrepo]" not in live_pacman, "Stale/mismatched AUR repository name remains"
assert "[central-arch-aur]" not in live_pacman, "Stale Central Arch repository name remains"
profile_pacman = (root / "pacman.conf").read_text()
assert "[venom-aur]" not in profile_pacman, "Profile pacman.conf must not hardcode the local AUR repo (build-iso.sh appends it at build time)"
assert "IgnorePkg = linux" in profile_pacman, "Profile pacman.conf must ignore the regular linux package (LTS only)"
assert "[core]" in profile_pacman and "[extra]" in profile_pacman, "Profile pacman.conf must use the official Arch repos"
assert "[venom]" not in profile_pacman, "Profile pacman.conf must stay Arch-only"
clean_pacman = (root / "airootfs/usr/share/venom/pacman.conf").read_text()
assert "[venom-aur]" not in clean_pacman, "Clean target pacman.conf must not keep the live local AUR repo"
assert "[core]" in clean_pacman and "[extra]" in clean_pacman, "Clean target pacman.conf must use the official Arch repos"

build_script = (root / "scripts/build-iso.sh").read_text()
assert 'SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"' in build_script and 'ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"' in build_script, "ISO builder must load the repository-root profile"
assert 'SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"' in build_script, "ISO outputs and work directory must remain under scripts/"
assert "central-arch" not in build_script and "Central Arch" not in build_script, "Stale Central Arch name remains in the build script"
assert "releng" not in build_script, "The old Arch profile's releng base is gone: the profile is the repo root, no base is copied underneath"
assert "brisk-menu" in build_script, "MATE menu (brisk-menu) is missing from the build script"
assert "xfce" not in build_script.lower(), "XFCE code remains in the build script (this is the MATE edition)"
# The profile's customize_airootfs.sh is the single source of truth: the
# builder must NOT rewrite it from a heredoc (the old Arch profile did,
# and the two copies drifted).
assert 'cat > "$PROFILE/airootfs/root/customize_airootfs.sh" <<' not in build_script, "build-iso.sh must not rewrite customize_airootfs.sh from a heredoc"
assert "customize_airootfs.sh\" <<'EOF'" not in build_script, "build-iso.sh must not rewrite customize_airootfs.sh from a heredoc"
generated_packages = re.search(r'cat >> "\$PROFILE/packages\.x86_64" <<\'EOF\'\n(.*?)\nEOF', build_script, re.S)
assert generated_packages is not None, "ISO builder must declare its additional live packages"
generated_package_names = {line.strip() for line in generated_packages.group(1).splitlines() if line.strip() and not line.lstrip().startswith("#")}
# packages.x86_64 is already the complete static live list, so the
# builder appends ONLY the AUR packages (built locally in /repo).
assert generated_package_names == {"papirus-folders", "bibata-cursor-theme", "bigicons-papient", "shelly", "grub-btrfs-git", "brisk-menu"}, f"Generated live packages must be exactly the AUR set, found: {sorted(generated_package_names)}"
assert not any(p.startswith("xfce4-") or p.startswith("thunar") for p in generated_package_names), "Generated live packages must not contain XFCE packages"
assert not any("plank" in p or "brave" in p or "ashyterm" in p for p in generated_package_names), "Generated live packages must not contain Plank, Brave or ashyterm"
assert 'repo-add -n "${REPO_SRC}/venom-aur.db.tar.gz" "${aur_packages[@]}"' in build_script, "Build must generate a database matching the live repository name"
assert "file:///repo" in build_script and "[venom-aur]" in build_script, "mkarchiso repository name/path mismatch"
assert "/usr/share/venom/repo" in build_script, "AUR packages must be embedded for the live installer"
assert "installed-packages.x86_64" in build_script and "venom-mensagens" in build_script, "AUR applications must be installed into the target system"
installed_append = re.search(r'cat >> "\$PROFILE/airootfs/usr/share/venom/installed-packages\.x86_64" <<\'EOF\'\n(.*?)\nEOF', build_script, re.S)
assert installed_append is not None, "ISO builder must declare its additional installed-system packages"
installed_append_names = {line.strip() for line in installed_append.group(1).splitlines() if line.strip() and not line.lstrip().startswith("#")}
# The builder appends ONLY the repository packages the source manifest
# deliberately leaves out: grub-btrfs-git, Venom's own
# venom-mensagens (a fresh install must already come with it — Carlos,
# Dec 8, 2026), venom-monitor (Venom's own system monitor, Dec 9, 2026)
# and brisk-menu (the MATE edition's menu, AUR-only).
# venom-mensagens' repo-only dependency (electron) resolves from
# [extra] at pacstrap time and is NOT a manifest entry.
assert installed_append_names == {"grub-btrfs-git", "venom-mensagens", "venom-monitor", "brisk-menu"}, f"Generated installed packages must be exactly grub-btrfs-git, venom-mensagens, venom-monitor and brisk-menu, found: {sorted(installed_append_names)}"
assert "pamac" not in build_script.lower(), "Pamac must not be built or installed (Shelly is the only store)"
assert "branding/venom" in build_script, "build-iso.sh must derive the Venom icons from the branding art"
assert "/usr/share/venom-installer/venom-icon.png" in build_script, "build-iso.sh must install the installer sidebar icon into the live ISO"
assert "mkarchiso -v" in build_script, "build-iso.sh must build the ISO with mkarchiso"

pacstrap_script = (root / "airootfs/usr/local/bin/venom-pacstrap").read_text()
assert 'pacstrap -K -C /etc/pacman.conf "$target_root"' in pacstrap_script, "pacstrap must use the live ISO repository configuration"
assert 'install -D -m 0644 "$clean_pacman_conf" "$target_root/etc/pacman.conf"' in pacstrap_script, "Installed system must receive the clean official-repository configuration"
assert "central-arch" not in pacstrap_script, "Stale Central Arch name remains in venom-pacstrap"
# Full-distro install, not a bare Arch install: pacstrap installs the whole
# 89-package manifest (base + MATE + Caja + Firefox + Shelly + Flatpak +
# LightDM + GRUB + Btrfs + Timeshift + cronie + WiFi + drivers + python/python-gobject for the Sobre Venom OS panel + xorg-xrandr for the Modo Noturno tool + bigicons-papient for the BigCommunity icon theme), and the target is branded Venom OS in GRUB.
# mate-system-monitor is deliberately NOT in the set: Carlos (Dec 7, 2026)
# ordered the stock desktop system monitor removed — only Venom's own panel stays (the same rule that kept xfce4-taskmanager out of the XFCE edition).
assert 'GRUB_DISTRIBUTOR="Venom OS"' in pacstrap_script, "Installed GRUB must be branded Venom OS"
assert "GRUB_BACKGROUND" not in pacstrap_script, "Installed GRUB must not reference a background image (no branded boot image yet)"
# Boot menu shows Venom OS only (Carlos, Dec 8, 2026: a fresh install's
# GRUB menu listed Manjaro and other Arch-based systems he does not
# have). os-prober must be disabled in the grub defaults the installer
# writes, and pacstrap must strip foreign vendor bootloaders from a
# reused target ESP (keeping EFI/BOOT and Venom's own entry — the
# removal list below is exact, so neither can ever match it).
assert "GRUB_DISABLE_OS_PROBER=true" in pacstrap_script, "Installed GRUB must disable os-prober so the boot menu lists Venom OS only"
assert 'esp_efi_dir="$target_root/boot/efi/EFI"' in pacstrap_script, "pacstrap must clean foreign EFI bootloaders from the target ESP during install"
assert "manjaro|ubuntu|debian|fedora|opensuse|endeavou?os|garuda|arch" in pacstrap_script, "ESP cleanup must remove only the known foreign vendor dirs (never EFI/BOOT or Venom OS)"
assert 'packages_file="/usr/share/venom/installed-packages.x86_64"' in pacstrap_script, "pacstrap must install from the Venom OS manifest, not just base"
assert len(packages) == 89, "Installed-packages manifest must contain the full 89-package distro set"
assert "mate-system-monitor" not in packages, "mate-system-monitor must stay out (Carlos: only the Venom system panel, no stock desktop monitor)"
assert {"timeshift", "cronie"} <= set(packages), "Installed system is missing Timeshift or cronie (snapshot scheduling)"
assert "fastfetch" in packages, "Installed system is missing fastfetch"
assert "flatpak" in packages, "Installed system is missing flatpak (the Shelly store needs it for the Flatpak source)"
# Always LTS kernel: the installed system and the live ISO run linux-lts
# (with headers); the regular linux package must never be installed, and
# pacman.conf must ignore it so it can never slip in on an update.
# LTS-to-LTS migration is automatic: pacman -Syu moves the linux-lts
# package itself to the new LTS branch.
assert "linux-lts" in packages and "linux-lts-headers" in packages, "Installed system must run the LTS kernel (linux-lts)"
assert "linux" not in set(packages), "Regular linux kernel must never be in the installed manifest (LTS only)"
assert "IgnorePkg = linux" in clean_pacman, "pacman.conf must ignore the regular linux package so the system always stays on LTS"
assert "IgnorePkg = linux" in live_pacman, "Live pacman.conf must ignore the regular linux package too (LTS only)"
# Shelly pin (Carlos, Dec 9, 2026): the store stays on the approved
# 3.2.1 forever — every pacman.conf must ignore shelly upgrades, the
# same way the regular kernel is ignored. Explicit installs still
# work (IgnorePkg only blocks upgrades; proven on the bench).
assert "IgnorePkg = linux shelly" in profile_pacman, "Profile pacman.conf must pin shelly (IgnorePkg) so the store stays on 3.2.1"
assert "IgnorePkg = linux shelly" in clean_pacman, "Installed pacman.conf must pin shelly (IgnorePkg) so the store stays on 3.2.1"
assert "IgnorePkg = linux shelly" in live_pacman, "Live pacman.conf must pin shelly (IgnorePkg) so the store stays on 3.2.1"

# --- Venom app repository: separate terminal commands, not pacman -Syu ---
# System updates are Arch-only: the main pacman.conf must NOT include
# [venom]. The Venom repo lives in its own config, used only by the
# venom-update / venom-install terminal commands. The live ISO must NOT
# point at it either (it uses the local [venom-aur] repo).
assert "[venom]" not in clean_pacman, "Main pacman.conf must stay Arch-only: the Venom repo is a separate command, not part of pacman -Syu"
assert "[venom]" not in live_pacman, "Live pacman.conf must not point at the remote Venom repo (it uses the local [venom-aur] repo)"
venom_conf = (root / "airootfs/etc/pacman-venom.conf").read_text()
assert "[venom]" in venom_conf, "Separate Venom pacman config is missing the [venom] section"
assert "Server = https://raw.githubusercontent.com/cn1988r-coder/forja-updates-/main/x86_64" in venom_conf, "Venom repo must point at forja-updates-"
assert "SigLevel = Optional TrustAll" in venom_conf, "Venom repo packages are unsigned (Optional TrustAll)"
assert venom_conf.index("[core]") < venom_conf.index("[extra]") < venom_conf.index("[venom]"), "Official Arch repos must come before [venom] in the Venom config too, so Arch wins ties"
for cmd in ("venom-update", "venom-install", "venom-check", "venom"):
    cmd_path = root / f"airootfs/usr/local/bin/{cmd}"
    assert cmd_path.exists(), f"Venom repo command {cmd} is missing"
    cmd_text = cmd_path.read_text()
    assert 'CONFIG="/etc/pacman-venom.conf"' in cmd_text, f"{cmd} must use the separate Venom pacman config"
    assert '"$CONFIG"' in cmd_text, f"{cmd} must pass its own config to pacman"
    assert f'["/usr/local/bin/{cmd}"]="0:0:755"' in profiledef_text, f"profiledef must mark {cmd} executable"
    cmd_calls = [line for line in cmd_text.splitlines() if "pacman " in line and not line.strip().startswith("#")]
    assert not any("-Syu" in line for line in cmd_calls), f"{cmd} must never run a full system upgrade"
venom_text = (root / "airootfs/usr/local/bin/venom").read_text()
assert "Quer instalar? [s/n]" in venom_text, "The easy `venom` command must ask before installing"
check_text = (root / "airootfs/usr/local/bin/venom-check").read_text()
assert "--noconfirm" not in check_text, "venom-check must never install anything"
assert "venom-update" in check_text, "venom-check must point to venom-update for installing"
update_text = (root / "airootfs/usr/local/bin/venom-update").read_text()
# Regression guard (Dec 7, 2026 bug): the update commands must filter to
# the venom repo with `pacman -Sl venom` (positional output, the same in
# every language) and must NEVER parse `pacman -Si` labels — "Repository"/
# "Version" are translated (pt-BR: "Repositório"/"Versão"), so the old
# label parsing matched nothing and venom-update/venom-check/venom always
# reported "Nenhuma atualização do Venom." even when updates existed.
for _fixed_cmd in ("venom-update", "venom-check", "venom"):
    _fixed_text = (root / f"airootfs/usr/local/bin/{_fixed_cmd}").read_text()
    _fixed_calls = [line for line in _fixed_text.splitlines() if "pacman " in line and not line.strip().startswith("#")]
    assert any("-Sl venom" in line for line in _fixed_calls), f"{_fixed_cmd} must list the venom repo packages with -Sl venom (positional, locale-safe)"
    assert not any("-Si" in line for line in _fixed_calls), f"{_fixed_cmd} must not parse pacman -Si labels (Repository/Version are translated)"
pacman_calls = [line for line in update_text.splitlines() if "pacman " in line and not line.strip().startswith("#")]
assert not any("-Syu" in line for line in pacman_calls), "venom-update must never run a full system upgrade"
install_text = (root / "airootfs/usr/local/bin/venom-install").read_text()
assert "não está no repositório Venom" in install_text, "venom-install must refuse packages that are not in the Venom repo"
assert "pacman-venom.conf" in pacstrap_script, "venom-pacstrap must copy the Venom repo config into the installed system"
assert 'cp -a /usr/share/icons/venom "$target_root/usr/share/icons/venom"' in pacstrap_script, "venom-pacstrap must copy the Venom icon-theme overlay into the installed system"
assert "venom-update" in pacstrap_script and "venom-install" in pacstrap_script and "venom-check" in pacstrap_script and "venom" in pacstrap_script, "venom-pacstrap must copy the Venom repo commands into the installed system"

# --- Venom OS identity (os-release) ---
# The installed system must identify as Venom OS, not Arch Linux:
# os-release comes from the Arch `filesystem` package. venom-pacstrap
# writes it into the target, and a pacman hook keeps it after
# `filesystem` updates. The live ISO identifies as Venom too.
os_release_script = root / "airootfs/usr/local/bin/venom-os-release"
assert os_release_script.exists(), "venom-os-release script is missing"
os_release_text = os_release_script.read_text()
assert 'NAME="Venom OS"' in os_release_text, "os-release must name Venom OS"
assert 'PRETTY_NAME="Venom OS"' in os_release_text, "os-release PRETTY_NAME must be Venom OS"
assert "ID=venom" in os_release_text, "os-release ID must be venom"
assert "ID_LIKE=arch" in os_release_text, "os-release must declare ID_LIKE=arch (Arch-based)"
assert '/usr/local/bin/venom-os-release "$target_root"' in pacstrap_script, "venom-pacstrap must write the Venom os-release into the installed system"
assert "venom-os-release.hook" in pacstrap_script, "venom-pacstrap must copy the os-release hook into the installed system"
hook_path = root / "airootfs/usr/share/libalpm/hooks/venom-os-release.hook"
assert hook_path.exists(), "os-release pacman hook is missing"
hook_text = hook_path.read_text()
assert "Target = filesystem" in hook_text, "os-release hook must trigger on the filesystem package"
assert "When = PostTransaction" in hook_text, "os-release hook must run after the transaction"
assert "Exec = /usr/local/bin/venom-os-release" in hook_text, "os-release hook must run venom-os-release"
assert '["/usr/local/bin/venom-os-release"]="0:0:755"' in profiledef_text, "profiledef must mark venom-os-release executable"
customize_text = (root / "airootfs/root/customize_airootfs.sh").read_text()
assert "/usr/local/bin/venom-os-release" in customize_text, "Live system must identify as Venom OS in customize_airootfs.sh"

# --- Performance tuning (Carlos: super fast, max optimization, Dec 7) ---
# Marco compositing is ON for the modern look (shadows), set in the
# dconf defaults (asserted in the MATE desktop section below); the
# weak-laptop savings come from animations off + the kernel/IO tuning.
# GTK animations off in both settings.ini heredocs (instant menus/windows).
assert customize_text.count("gtk-enable-animations=false") == 2, "gtk-enable-animations=false must be in both gtk-3.0 and gtk-4.0 settings.ini"
# Kernel/IO/journal tuning files ship in the live airootfs...
_sysctl = root / "airootfs/etc/sysctl.d/99-venom-tuning.conf"
assert _sysctl.exists(), "Missing sysctl performance tuning file"
_sysctl_text = _sysctl.read_text()
for _kv in ("vm.swappiness=10", "vm.dirty_background_ratio=5", "vm.dirty_ratio=10", "vm.vfs_cache_pressure=50", "vm.page-cluster=0", "kernel.nmi_watchdog=0"):
    assert _kv in _sysctl_text, f"sysctl tuning missing {_kv}"
_udev = root / "airootfs/etc/udev/rules.d/60-venom-ioscheduler.rules"
assert _udev.exists() and 'ATTR{queue/scheduler}="none"' in _udev.read_text(), "Missing SSD I/O scheduler udev rule"
_journal = root / "airootfs/etc/systemd/journald.conf.d/99-venom-limits.conf"
assert _journal.exists() and "SystemMaxUse=100M" in _journal.read_text(), "Missing journald size caps"
# Shutdown must not stall on the stock 90s stop timeout (weak hardware).
_mgr = root / "airootfs/etc/systemd/system.conf.d/10-venom-timeouts.conf"
assert _mgr.exists() and "DefaultTimeoutStopSec=15s" in _mgr.read_text(), "Missing systemd manager stop-timeout tuning"
# ...and venom-pacstrap copies them into the installed system (the
# live-only volatile-storage.conf must never be installed).
for _f in ("99-venom-tuning.conf", "60-venom-ioscheduler.rules", "99-venom-limits.conf", "10-venom-timeouts.conf"):
    assert _f in pacstrap_script, f"venom-pacstrap must copy {_f} into the installed system"
assert "journald.conf.d/volatile-storage.conf" not in pacstrap_script, "venom-pacstrap must NOT install the live-only volatile journal config"
# Icon caches must be regenerated at build time for the themes that
# customize_airootfs.sh creates/modifies AFTER pacstrap (the venom
# overlay is generated there and would ship with no cache at all,
# Papirus-Dark is recolored by papirus-folders, hicolor receives the
# build-iso.sh app icons) — without a valid icon-theme.cache, GTK
# re-scans the theme directories on icon lookups at every login.
assert "gtk-update-icon-cache -f" in customize_text, "customize_airootfs.sh must regenerate icon caches at build time"
assert "for _venom_theme in venom Papirus-Dark hicolor" in customize_text, "icon cache refresh must cover the venom, Papirus-Dark and hicolor themes"

# --- Live mirrors, keyring, WiFi, hostname, clock (full audit, Dec 6, 2026) ---
# Without uncommented mirrors the live pacman cannot sync and venom-pacstrap
# cannot download anything — the installer would fail after a good boot.
_mirror_hook = root / "airootfs/etc/pacman.d/hooks/uncomment-mirrors.hook"
assert _mirror_hook.exists(), "Live airootfs is missing the uncomment-mirrors pacman hook"
assert "Server = https:" in _mirror_hook.read_text(), "uncomment-mirrors hook must uncomment HTTPS mirrors"
assert (root / "airootfs/etc/pacman.d/hooks/zzzz99-remove-custom-hooks-from-airootfs.hook").exists(), "Live airootfs is missing the remove-custom-hooks pacman hook"
# The live keyring must be initialized at boot or live pacman/Shelly fail
# signature checks.
assert (root / "airootfs/etc/systemd/system/pacman-init.service").exists(), "Live airootfs is missing pacman-init.service"
assert (root / "airootfs/etc/systemd/system/etc-pacman.d-gnupg.mount").exists(), "Live airootfs is missing the gnupg tmpfs mount"
assert "systemctl enable pacman-init.service" in customize_text, "customize_airootfs.sh must enable pacman-init.service"
# The installer must populate the target keyring instead of depending on a
# keyserver at install time (pacstrap -K alone leaves it empty).
assert "--populate archlinux" in pacstrap_script, "venom-pacstrap must populate the target keyring (pacstrap -K alone leaves it empty)"
# WiFi: NetworkManager has no WiFi backend without wpa_supplicant.
for _lst in ("packages.x86_64", "airootfs/usr/share/venom/installed-packages.x86_64"):
    _pkgs = (root / _lst).read_text().splitlines()
    assert "wpa_supplicant" in _pkgs, f"{_lst} must include wpa_supplicant (WiFi backend)"
    assert "wireless-regdb" in _pkgs, f"{_lst} must include wireless-regdb"
    # Without xdg-user-dirs in the INSTALLED system, nothing creates the
    # user's XDG folders (Imagens, Musica, Videos...) after install --
    # they only exist in the live session. Carlos hit this Dec 9, 2026.
    assert "xdg-user-dirs" in _pkgs, f"{_lst} must include xdg-user-dirs (creates the user folders)"
# UEFI memtest entry must name the file mkarchiso actually installs.
assert "memtest86x64.efi" in (root / "efiboot/loader/entries/venom-x86_64-memtest86+.conf").read_text(), "UEFI memtest entry must reference memtest86x64.efi"
# Hostname and clock.
assert (root / "airootfs/etc/hostname").read_text().strip() == "venom", "Live hostname must be venom"
assert "ln -sf /usr/share/zoneinfo/America/Sao_Paulo /etc/localtime" in customize_text, "customize_airootfs.sh must set the live clock to America/Sao_Paulo"
assert "INCLUDE archiso_tail.cfg" in (root / "syslinux/archiso_pxe.cfg").read_text(), "PXE menu must include archiso_tail.cfg"

# --- Live session + desktop fixes (QEMU test of build #116, Dec 6, 2026) ---
# Autologin needs the `autologin` group (LightDM PAM requires it) and the
# session pinned to `mate`: without the group the live system stops at
# the greeter, and without the pin LightDM could pick another installed
# session instead of MATE.
_autologin = root / "airootfs/etc/lightdm/lightdm.conf.d/10-autologin.conf"
assert _autologin.exists(), "Live LightDM autologin drop-in is missing"
_autologin_text = _autologin.read_text()
assert "autologin-user=liveuser" in _autologin_text, "Live autologin must target liveuser"
assert "autologin-session=mate" in _autologin_text, "Live autologin must use the mate session"
assert "user-session=mate" in _autologin_text, "Live greeter must default to the mate session"
assert "groupadd -r autologin" in customize_text and "usermod -aG autologin liveuser" in customize_text, "customize_airootfs.sh must create the autologin group and add liveuser to it"
# The installed system gets the same session pin (no autologin: liveuser
# does not exist there).
assert "20-venom-session.conf" in pacstrap_script, "venom-pacstrap must write the LightDM session drop-in into the installed target"
assert "printf '[Seat:*]\\nuser-session=mate\\n'" in pacstrap_script, "Installed session drop-in must pin user-session=mate"

# --- Lock: the installer can only install Venom, never bare Arch ---
# The only package-installing step of venom-installer is step_pacstrap,
# which runs venom-pacstrap; the installer has no other path that
# installs packages (no generic package-installer step, no squashfs
# unpack of a prebuilt system).
assert _steps_block.count('"step_pacstrap"') == 1, "venom-installer must have exactly one package-installing step (step_pacstrap)"
# venom-pacstrap refuses to run if the manifest is not the full Venom set.
assert "Refusing to install: manifest is missing" in pacstrap_script, "venom-pacstrap must refuse a manifest that is not the full Venom set"
for required in ("base", "linux-lts", "mate-panel", "firefox", "shelly", "lightdm", "grub", "timeshift"):
    assert required in pacstrap_script, f"venom-pacstrap lock must require {required} in the manifest"
# venom-pacstrap refuses to run if the Venom desktop config is missing from
# the live ISO, so the installed system can never come out stock-looking.
assert "Refusing to install: live /etc/skel/" in pacstrap_script, "venom-pacstrap must refuse to install without the Venom desktop config"
# venom-apply-desktop refuses to continue if the target skel is incomplete.
apply_text = (root / "airootfs/usr/local/bin/venom-apply-desktop").read_text()
assert "Refusing to continue: target /etc/skel/" in apply_text, "venom-apply-desktop must refuse an incomplete target skel"

aur_builder = (root / "scripts/build-aur-packages.sh").read_text()
for package in ("papirus-folders", "python-clickgen", "bibata-cursor-theme", "grub-btrfs-git", "brisk-menu"):
    assert f"build_aur {package}" in aur_builder, f"AUR build is missing {package}"
# bigicons-papient is NOT in the AUR (AUR RPC returns resultcount 0), so
# it is NOT built via build_aur: it is built from BigLinux's own PKGBUILD
# (GitLab biglinux/bigicons-papient, pkgbuild/PKGBUILD).
assert "bigicons-papient" in aur_builder, "AUR build is missing bigicons-papient (BigCommunity icon theme)"
assert "gitlab.bigib.org/biglinux/bigicons-papient.git" in aur_builder, "bigicons-papient must be built from BigLinux's GitLab PKGBUILD (it is not in the AUR)"
# venom-mensagens is NOT in the AUR either: it is Venom's own package
# (published in the Venom repo, forja-updates-), staged into /repo by
# decoding its base64 transport in scripts/ — the same transport as
# the branding logos and the wallpaper — and the decode step must
# verify the pinned sha256 of the approved 1.0-2 package.
assert "venom-mensagens" in aur_builder, "Package staging is missing venom-mensagens (Venom's own WhatsApp+Telegram app)"
assert "venom-mensagens-1.0-2-any.pkg.tar.zst.b64" in aur_builder, "build-aur-packages.sh must decode the staged venom-mensagens package into /repo"
assert "682a36d2a8abe3af72affe5fb98e90b73d3d109251950f0fdfd9ae5687603b6b" in aur_builder, "build-aur-packages.sh must verify the staged venom-mensagens package against its pinned sha256"
import base64 as _b64_pkg
import hashlib as _hashlib_pkg
_mensagens_b64 = root / "scripts/venom-mensagens-1.0-2-any.pkg.tar.zst.b64"
assert _mensagens_b64.exists(), "Staged venom-mensagens package transport (scripts/venom-mensagens-1.0-2-any.pkg.tar.zst.b64) is missing"
_mensagens_pkg = _b64_pkg.b64decode(_mensagens_b64.read_text())
assert len(_mensagens_pkg) == 85804 and _hashlib_pkg.sha256(_mensagens_pkg).hexdigest() == "682a36d2a8abe3af72affe5fb98e90b73d3d109251950f0fdfd9ae5687603b6b", "Staged venom-mensagens package does not match the approved 1.0-2 package (size/sha256)"

# venom-monitor is staged exactly like venom-mensagens (Venom's own
# package, base64 transport in scripts/, sha256 pinned in
# build-aur-packages.sh): it is the system monitor of BOTH editions
# (desktop-agnostic), and it is why mate-system-monitor stays out of
# the manifests (asserted in the manifest block above).
assert "venom-monitor" in aur_builder, "Package staging is missing venom-monitor (Venom's own system monitor)"
assert "venom-monitor-1.0-2-any.pkg.tar.zst.b64" in aur_builder, "build-aur-packages.sh must decode the staged venom-monitor package into /repo"
assert "446679b2ecdc05edce66549b4ca0200df3b20e8eae4cb69b3a70709a7a337b72" in aur_builder, "build-aur-packages.sh must verify the staged venom-monitor package against its pinned sha256"
_monitor_b64 = root / "scripts/venom-monitor-1.0-2-any.pkg.tar.zst.b64"
assert _monitor_b64.exists(), "Staged venom-monitor package transport (scripts/venom-monitor-1.0-2-any.pkg.tar.zst.b64) is missing"
_monitor_pkg = _b64_pkg.b64decode(_monitor_b64.read_text())
assert len(_monitor_pkg) == 42372 and _hashlib_pkg.sha256(_monitor_pkg).hexdigest() == "446679b2ecdc05edce66549b4ca0200df3b20e8eae4cb69b3a70709a7a337b72", "Staged venom-monitor package does not match the approved 1.0-1 package (size/sha256)"

# Shelly is PINNED to 3.2.1 (Carlos, Dec 9, 2026): the last release
# before upstream's "Pearl" redesign (3.3.0+), which he rejected as
# ugly. It must NOT be built from the AUR (that would produce the
# current 3.4.x): the bench-proven 3.2.1 packages are staged exactly
# like venom-mensagens/venom-monitor (base64 transport in scripts/,
# sha256 pinned in build-aur-packages.sh), and pacman.conf carries
# IgnorePkg = shelly so no update can replace it with the redesign.
assert "build_aur shelly" not in aur_builder, "Shelly must NOT be built from the AUR (it is pinned to the staged 3.2.1 packages)"
assert "shelly-3.2.1-1-x86_64.pkg.tar.zst.b64" in aur_builder, "build-aur-packages.sh must decode the staged shelly 3.2.1 package into /repo"
assert "ebeb43d928e8071aff85430bee4bfa0dcc65fee9b09a99941990d9a1d01ec6ec" in aur_builder, "build-aur-packages.sh must verify the staged shelly package against its pinned sha256"
assert "shelly-flatpak-backend-3.2.1-1-x86_64.pkg.tar.zst.b64" in aur_builder, "build-aur-packages.sh must decode the staged shelly-flatpak-backend 3.2.1 package into /repo"
assert "58f53c3135df65318d8f185ddd97fcdfcc170dcb0965cd7189f2ec7c869e21cb" in aur_builder, "build-aur-packages.sh must verify the staged shelly-flatpak-backend package against its pinned sha256"
_shelly_b64 = root / "scripts/shelly-3.2.1-1-x86_64.pkg.tar.zst.b64"
assert _shelly_b64.exists(), "Staged shelly 3.2.1 package transport (scripts/shelly-3.2.1-1-x86_64.pkg.tar.zst.b64) is missing"
_shelly_pkg = _b64_pkg.b64decode(_shelly_b64.read_text())
assert len(_shelly_pkg) == 3577233 and _hashlib_pkg.sha256(_shelly_pkg).hexdigest() == "ebeb43d928e8071aff85430bee4bfa0dcc65fee9b09a99941990d9a1d01ec6ec", "Staged shelly package does not match the approved 3.2.1 package (size/sha256)"
_shelly_fb_b64 = root / "scripts/shelly-flatpak-backend-3.2.1-1-x86_64.pkg.tar.zst.b64"
assert _shelly_fb_b64.exists(), "Staged shelly-flatpak-backend 3.2.1 package transport (scripts/shelly-flatpak-backend-3.2.1-1-x86_64.pkg.tar.zst.b64) is missing"
_shelly_fb_pkg = _b64_pkg.b64decode(_shelly_fb_b64.read_text())
assert len(_shelly_fb_pkg) == 421068 and _hashlib_pkg.sha256(_shelly_fb_pkg).hexdigest() == "58f53c3135df65318d8f185ddd97fcdfcc170dcb0965cd7189f2ec7c869e21cb", "Staged shelly-flatpak-backend package does not match the approved 3.2.1 package (size/sha256)"

iso_packages = [line.strip() for line in (root / "packages.x86_64").read_text().splitlines() if line.strip() and not line.lstrip().startswith("#")]
assert not ({"papirus-folders", "bibata-cursor-theme", "bigicons-papient", "shelly", "grub-btrfs-git", "brisk-menu"} & set(iso_packages)), "AUR packages are appended dynamically by build-iso.sh; do not duplicate them in packages.x86_64"
assert "xfce4" not in iso_packages and "xfce4-goodies" not in iso_packages, "Package groups cause interactive selection in CI"
assert "mate" not in iso_packages and "mate-extra" not in iso_packages, "MATE groups cause interactive selection in CI; list explicit packages"
assert not any(p.startswith("xfce4-") or p.startswith("thunar") or p in {"xfwm4", "xfdesktop", "tumbler"} for p in iso_packages), "Live ISO package list must not contain XFCE packages (this is the MATE edition)"
assert {"mate-desktop", "mate-panel", "mate-applet-dock", "mate-session-manager", "mate-settings-daemon", "mate-control-center", "mate-menus", "marco", "caja", "mate-terminal", "dconf"} <= set(iso_packages), "Live ISO is missing MATE core packages"
assert {"linux-firmware", "xorg-server", "mesa", "firefox", "arch-install-scripts", "lightdm", "lightdm-gtk-greeter"} <= set(iso_packages), "Live ISO is missing firmware, the graphical stack, LightDM or Firefox"
# VA-API stack in the live ISO too (same anti-stutter rule as the
# installed manifest above: both Intel drivers + vainfo).
assert {"intel-media-driver", "libva-intel-driver", "libva-utils"} <= set(iso_packages), "Live ISO is missing the VA-API stack (Intel hardware video decoding)"
assert "linux-lts" in iso_packages and "linux-lts-headers" in iso_packages, "Live ISO must run the LTS kernel (linux-lts)"
assert "linux" not in set(iso_packages), "Regular linux kernel must never be in the live ISO package list (LTS only)"
assert "linux" not in generated_package_names, "Regular linux kernel must never be appended to the live ISO packages (LTS only)"
assert not any("plank" in p or "brave" in p or "ashyterm" in p for p in iso_packages), "Live ISO package list must not contain Plank, Brave or ashyterm"
assert "snapd" not in iso_packages, "Live ISO package list must not contain Snap (Flatpak and Arch Linux only)"
assert {"mkinitcpio-nfs-utils", "nbd", "curl", "gnupg", "openssl", "pv"} <= set(iso_packages), "Archiso PXE hooks are missing their official runtime dependencies"
assert len(iso_packages) == len(set(iso_packages)), "ISO package list contains duplicates"
assert len(iso_packages) == 141, "ISO package list must contain the full 141-package live set (update this count when the live list changes)"
# Live list additions vs the old Arch profile (the flat profile has no
# releng base underneath, so filesystem tools, firmware and the boot
# entries' packages must be listed explicitly here).
assert {"dosfstools", "e2fsprogs", "exfatprogs", "ntfs-3g", "cryptsetup", "device-mapper", "linux-firmware-marvell", "sof-firmware", "alsa-firmware", "usbutils", "smartmontools", "nano", "less", "wget", "rsync", "unzip", "inxi", "memtest86+", "memtest86+-efi", "efitools", "xorg-xinit", "btop", "xdg-user-dirs", "pipewire-alsa", "gvfs-afc", "gvfs-gphoto2"} <= set(iso_packages), "Live ISO is missing filesystem tools, firmware, diagnostics or boot packages"
# No Endeavour / KDE / dracut packages on the live ISO (exact names).
_eos_packages = {"endeavouros-keyring", "endeavouros-mirrorlist", "endeavouros-branding", "eos-hooks", "eos-quickstart", "eos-log-tool", "eos-packagelist", "eos-rankmirrors", "eos-apps-info", "reflector-simple", "rate-mirrors", "yay", "welcome", "dracut", "eos-dracut", "kernel-install-for-dracut"}
assert _eos_packages.isdisjoint(set(iso_packages)), f"Live ISO must not contain Endeavour packages: {sorted(_eos_packages & set(iso_packages))}"
_kde_packages = {"plasma-desktop", "plasma-workspace", "plasma-nm", "plasma-pa", "plasma-disks", "plasma-systemmonitor", "plasma-login-manager", "plasma-browser-integration", "dolphin", "dolphin-plugins", "konsole", "kate", "kcalc", "okular", "gwenview", "spectacle", "sddm", "kdeconnect", "kio-extras", "kio-admin", "kio-fuse", "breeze-gtk", "kde-gtk-config", "kwallet-pam", "powerdevil", "xdg-desktop-portal-kde", "ark", "bluedevil", "kinfocenter", "kscreen", "kdeplasma-addons", "kde-cli-tools", "kdenetwork-filesharing", "print-manager", "haruna", "ffmpegthumbs", "fwupd", "endeavouros-konsole-colors", "tesseract-data-eng", "kdegraphics-thumbnailers", "kimageformats", "kwayland-integration"}
assert _kde_packages.isdisjoint(set(iso_packages)), f"Live ISO must not contain KDE/Plasma (Venom MATE edition is MATE only): {sorted(_kde_packages & set(iso_packages))}"
assert "dracut" not in set(iso_packages), "Live ISO must not contain dracut (Venom uses mkinitcpio)"
assert not (root / "airootfs/etc/dracut.conf.d").exists(), "dracut config must not be in the live system"
assert not (root / "airootfs/usr/lib/endeavouros-release").exists(), "EOS release file must not be in the live system"

# The MATE panel layout is Venom's own (airootfs/usr/share/mate-panel/
# layouts/venom.layout, asserted in the MATE desktop section below);
# the old experimental layout name must stay out, and no second panel
# may be started through autostart.
assert not (root / "airootfs/usr/share/mate-panel/layouts/central-modern.layout").exists(), "The old experimental MATE panel layout must stay removed"
assert (root / "airootfs/usr/share/mate-panel/layouts/venom.layout").exists(), "Venom MATE panel layout is missing"
assert not (root / "airootfs/etc/xdg/autostart/mate-panel-central.desktop").exists(), "Do not start a second panel through autostart"

# customize_airootfs.sh is the single source of truth for the live
# session (no heredoc rewrite in build-iso.sh anymore): theme, locale,
# keyboard, compositing and the live-user copies must all be here, and
# NOT in build-iso.sh.
assert "Materia-dark" in customize_text and "gtk-icon-theme-name=venom" in customize_text and "Noto Sans" in customize_text, "MATE/GTK defaults are missing from customize_airootfs.sh"
# The active icon theme is the Venom overlay (Carlos chose the BLUE
# version, Dec 6, 2026): GTK 3.0 + GTK 4.0 settings.ini and the dconf
# defaults (org.mate.interface icon-theme, asserted in the MATE
# desktop section below) must name it — bigicons-papient-dark
# survives only as the theme the overlay inherits from, and Papirus-Dark
# only as the base theme whose folders papirus-folders recolors blue,
# never as the active icon theme.
assert customize_text.count("gtk-icon-theme-name=venom") == 2, "GTK 3.0 and GTK 4.0 settings.ini must both set the Venom icon theme"
assert "gtk-icon-theme-name=Papirus-Dark" not in customize_text, "Papirus-Dark must no longer be the active icon theme"
assert "gtk-icon-theme-name=bigicons-papient-dark" not in customize_text, "bigicons-papient-dark must no longer be the active icon theme (it is only the overlay's parent)"
# Venom icon-theme overlay (Carlos chose the BLUE version, Dec 6, 2026):
# the tray icons are the BigCommunity theme's icons recolored to Venom
# blue #2588ff, so the bar is Venom's own look, not a copy of Big Linux.
# The overlay is GENERATED at build time by customize_airootfs.sh from
# the installed theme files — it must NOT ship as 83 static files in
# airootfs (not viable through the GitHub web UI). The generation block
# must contain the source paths, the recolor to 2588ff and the
# index.theme heredoc inheriting bigicons-papient-dark.
assert not (root / "airootfs/usr/share/icons/venom").exists(), "Venom icon-theme overlay must be generated at build time, not shipped as static airootfs files"
assert "/usr/share/icons/venom/22x22/symbolic/status" in customize_text, "customize_airootfs.sh must generate the Venom overlay status dir"
assert "notification*.svg" in customize_text and "audio-volume*.svg" in customize_text and "battery*.svg" in customize_text, "customize_airootfs.sh must copy the notification/volume/battery icons into the Venom overlay"
assert "input-keyboard.svg" in customize_text, "customize_airootfs.sh must copy the keyboard icon into the Venom overlay"
assert "clipman-symbolic" not in customize_text, "customize_airootfs.sh must not copy a clipman icon (there is no clipman in the MATE edition)"
assert "s/#dfdfdf/#2588ff/g" in customize_text, "customize_airootfs.sh must recolor the overlay icons to Venom blue"
assert "Inherits=bigicons-papient-dark" in customize_text, "customize_airootfs.sh must write the overlay index.theme inheriting bigicons-papient-dark"
assert "Name=Venom" in customize_text, "customize_airootfs.sh must write the overlay index.theme naming the theme Venom"
assert "Venom overlay source dir is missing" in customize_text, "customize_airootfs.sh must fail loudly if an overlay source dir is absent"
assert "dconf update" in customize_text, "customize_airootfs.sh must compile the MATE dconf defaults (dconf update) at build time"
assert ".config/gtk-4.0/settings.ini" in customize_text, "GTK4 settings are missing from customize_airootfs.sh (Shelly would render light and the install lock would refuse)"
assert "gtk-application-prefer-dark-theme=1" in customize_text, "GTK4 dark preference is missing from customize_airootfs.sh"
assert "papirus-folders -C blue" in customize_text, "Blue Papirus folders step is missing from customize_airootfs.sh"
assert "pt_BR.UTF-8" in customize_text and "LANG=pt_BR.UTF-8" in customize_text, "Live pt-BR locale is missing from customize_airootfs.sh"
assert "KEYMAP=br-abnt2" in customize_text, "Live console keymap br-abnt2 is missing from customize_airootfs.sh"
# Brazilian-only: every other UTF-8 locale line is commented out before
# pt_BR is enabled, so no other language is installed on the live ISO.
assert "s/^[^#].*UTF-8/#&/" in customize_text, "Live ISO must disable all non-Brazilian locales in customize_airootfs.sh"
assert "en_US" not in customize_text, "No other locale (en_US) may be enabled in customize_airootfs.sh"
assert "gtk-4.0/gtk.css" in customize_text, "customize_airootfs.sh must copy the Venom GTK4 accent to the live user"
assert "cp /etc/skel/.config/gtk-3.0/gtk.css" not in customize_text, "customize_airootfs.sh must NOT copy any gtk-3.0/gtk.css to the live user (no GTK3 user CSS ships — see the guard below)"
assert ".config/shelly" in customize_text, "customize_airootfs.sh must copy the Shelly settings to the live user"
assert "xfce4-panel.xml" not in customize_text and "docklike" not in customize_text.lower() and "xfwm4" not in customize_text and "xsettings.xml" not in customize_text and "uca.xml" not in customize_text and "tumbler" not in customize_text.lower(), "customize_airootfs.sh must not generate or copy XFCE config (this is the MATE edition)"
assert ".config/gtk-4.0/settings.ini" not in build_script, "build-iso.sh must not contain the GTK4 settings (customize_airootfs.sh is the single source of truth)"
assert "papirus-folders -C blue" not in build_script, "build-iso.sh must not contain the Papirus folders step (customize_airootfs.sh is the single source of truth)"
assert "LANG=pt_BR.UTF-8" not in build_script, "build-iso.sh must not contain the locale setup (customize_airootfs.sh is the single source of truth)"

# --- Brazilian keyboard (instalador Venom) ---
# Live X keyboard is Brazilian ABNT2 (layout br, variant abnt2, model abnt2),
# copied from Venom's own stable branch; venom-installer's keyboard page
# defaults to the same ABNT2 entry (asserted in the installer block
# above) and writes the standard X11 keyboard file into the target.
xkb_conf = (root / "airootfs/etc/X11/xorg.conf.d/00-keyboard.conf").read_text()
assert '"XkbLayout" "br"' in xkb_conf and '"XkbVariant" "abnt2"' in xkb_conf and '"XkbModel" "abnt2"' in xkb_conf, "Live X keyboard must be Brazilian ABNT2 (br/abnt2/abnt2)"
assert "dconf update" in customize_text and "/etc/dconf/db/local.d" in customize_text, "customize_airootfs.sh must compile the Venom MATE dconf defaults at build time"

assert 'aur_packages=("${REPO_SRC}"/*.pkg.tar.zst)' in build_script, "Repository assembly must include split/debug package artifacts"
assert 'pacman -Qp "$package_file" | awk \'{print $1}\'' in build_script, "AUR artifacts must be validated by package metadata"
required_block = re.search(r"required_packages=\(\s*(.*?)\s*\)", build_script, re.S)
assert required_block is not None, "Build script must declare the required AUR package list"
required_names = set(re.findall(r"[A-Za-z0-9@._+-]+", required_block.group(1)))
assert required_names == {"papirus-folders", "bibata-cursor-theme", "bigicons-papient", "shelly", "grub-btrfs-git", "venom-mensagens", "venom-monitor", "brisk-menu"}, "Build script required package list is incomplete or unexpected"
assert "!= 6" not in build_script, "Do not assume every AUR build emits exactly one package"

# --- Weak-laptop tuning (Dell, 12 GB RAM, 128 GB SSD) ---
# CPU microcode for Intel (his Dell) and AMD (other machines), so GRUB loads
# it at boot via grub-mkconfig; weekly TRIM for the small SSD; a swap file
# preselected in the installer as an out-of-memory safety net.
assert {"intel-ucode", "amd-ucode"} <= set(iso_packages), "Live ISO is missing CPU microcode (intel/amd-ucode)"
assert 'self.swap_choice = "file"' in installer_text, "Installer must preselect a swap file for the weak laptop"
assert '"fstrim.timer"' in installer_text, "Weekly SSD TRIM (fstrim.timer) must be enabled by the installer"

# --- Timeshift snapshots (Btrfs) + grub-btrfs rollback ---
# The installed system must be able to snapshot itself and boot into a
# snapshot from GRUB if an update breaks it. Recovery files live in the
# live ISO and are copied into the target by venom-apply-desktop; the
# services are enabled by venom-installer's services step, which runs
# after venom-apply-desktop in its step sequence.
recovery_script = root / "airootfs/usr/local/lib/venom/configure-recovery"
assert recovery_script.exists(), "Timeshift first-boot setup script is missing"
recovery_text = recovery_script.read_text()
assert '"schedule_weekly": "true"' in recovery_text, "Timeshift weekly snapshots are not enabled"
assert '"schedule_daily": "true"' in recovery_text, "Timeshift daily snapshots are not enabled"
assert '"count_weekly": "2"' in recovery_text, "Timeshift weekly rotation (keep 2, small SSD) is not configured"
assert '"count_daily": "3"' in recovery_text, "Timeshift daily rotation (keep 3, small SSD) is not configured"
assert '"count_boot": "3"' in recovery_text, "Timeshift boot rotation (keep 3, small SSD) is not configured"
assert "timeshift --create" in recovery_text, "First snapshot is not created at first boot"
assert (root / "airootfs/etc/systemd/system/venom-recovery-setup.service").exists(), "First-boot recovery service is missing"
assert (root / "airootfs/etc/systemd/system/grub-btrfsd.service.d/override.conf").exists(), "grub-btrfsd override is missing"
for service in ("cronie.service", "grub-btrfsd.service", "venom-recovery-setup.service"):
    assert f'"{service}"' in installer_text, f"venom-installer does not enable {service} on the installed system"
apply_desktop = (root / "airootfs/usr/local/bin/venom-apply-desktop").read_text()
assert "configure-recovery" in apply_desktop and "venom-recovery-setup.service" in apply_desktop, "venom-apply-desktop does not copy the recovery files into the installed system"
assert {"timeshift", "cronie"} <= set(iso_packages), "Live ISO is missing Timeshift or cronie"
assert "fastfetch" in iso_packages, "Live ISO is missing fastfetch"
assert "grub-btrfs-git" in build_script, "grub-btrfs-git must be installed into the target system"

# --- Screen brightness persistence (MATE bug, Carlos Dec 9, 2026) ---
# Carlos: he lowers the brightness, shuts down, and the next boot the
# panel is at MAXIMUM again — MATE does not keep the level he set.
# Root cause, proven in mate-power-manager 1.28.1's source
# (src/gpm-backlight.c): at startup GPM loads org.mate.power-manager
# brightness-ac (factory default 100.0) as its master percentage and
# gpm_backlight_brightness_evaluate_and_set() writes it to the panel
# at login and on every AC/battery switch; the key is only written by
# GPM's Fn-key handler (and only on AC), so a level set with the
# brightness applet slider is never persisted and the next login
# forces 100% again. The fix has two halves and ONE owner of the
# hardware state:
#   * root: venom-brightness-restore.service (oneshot,
#     RemainAfterExit) restores the level saved in
#     /var/lib/venom/backlight before the display manager and saves
#     the current level on clean shutdown, via the
#     /usr/local/lib/venom/venom-backlight helper. Restores are
#     clamped to >= 10% of the device maximum (never a black panel).
#   * session: venom-brightness-login (XDG autostart) writes the saved
#     level into the user's own brightness-ac key, so GPM itself
#     applies and keeps it — no root, no polkit, Fn keys untouched.
# systemd-backlight@.service is deliberately MASKED (symlink to
# /dev/null): it restores every backlight device (including the
# non-panel acpi_video0) from its own state file, and two mechanisms
# saving/restoring the same panel would fight; Venom's service
# supersedes it and is the single owner.
backlight_helper = root / "airootfs/usr/local/lib/venom/venom-backlight"
assert backlight_helper.exists(), "Brightness save/restore helper is missing"
backlight_text = backlight_helper.read_text()
assert "/var/lib/venom/backlight" in backlight_text, "venom-backlight must store its state in /var/lib/venom/backlight"
assert "actual_brightness" in backlight_text, "venom-backlight must save the real hardware level (actual_brightness)"
assert "max_brightness" in backlight_text, "venom-backlight must choose the device by max_brightness"
assert "MIN_PERCENT=10" in backlight_text, "venom-backlight must clamp restores to at least 10% of max (never a black panel)"
assert "VENOM_BACKLIGHT_SYSFS_ROOT" in backlight_text, "venom-backlight must keep the bench sysfs override"
brightness_unit = root / "airootfs/etc/systemd/system/venom-brightness-restore.service"
assert brightness_unit.exists(), "Brightness persistence service is missing"
brightness_unit_text = brightness_unit.read_text()
assert "Type=oneshot" in brightness_unit_text and "RemainAfterExit=yes" in brightness_unit_text, "Brightness service must be a RemainAfterExit oneshot (restore at boot, save at stop)"
assert "ExecStart=/usr/local/lib/venom/venom-backlight restore" in brightness_unit_text, "Brightness service must restore on start"
assert "ExecStop=/usr/local/lib/venom/venom-backlight save" in brightness_unit_text, "Brightness service must save on stop (clean shutdown)"
assert "Before=display-manager.service" in brightness_unit_text, "Brightness restore must land before LightDM"
assert "WantedBy=multi-user.target" in brightness_unit_text, "Brightness service must be wanted by multi-user.target"
_backlight_mask = root / "airootfs/etc/systemd/system/systemd-backlight@.service"
# The mask may arrive two ways: as the static symlink in a local profile
# copy, OR created at build time by customize_airootfs.sh. The second
# way is the one that survives the GitHub web UI upload (it cannot
# deliver a symlink — run #1, 2026-12-09, failed here because the repo
# had no static mask file at all). Either source satisfies the mask;
# neither present is a failure.
_mask_in_profile = _backlight_mask.is_symlink() and str(_backlight_mask.readlink()) == "/dev/null"
_mask_at_build = "ln -sf /dev/null /etc/systemd/system/systemd-backlight@.service" in customize_text
assert _mask_in_profile or _mask_at_build, "systemd-backlight@.service must be masked (symlink to /dev/null): venom-brightness-restore is the single owner of the backlight state"
assert '"venom-brightness-restore.service"' in installer_text, "venom-installer must enable venom-brightness-restore.service on the installed system"
assert "venom-backlight" in apply_desktop and "venom-brightness-restore.service" in apply_desktop, "venom-apply-desktop must copy the brightness helper and service into the installed system"
assert "systemd-backlight@.service" in apply_desktop, "venom-apply-desktop must copy the systemd-backlight mask into the installed system"
brightness_login = root / "airootfs/usr/local/bin/venom-brightness-login"
assert brightness_login.exists(), "Brightness login hook is missing"
brightness_login_text = brightness_login.read_text()
assert "gsettings set org.mate.power-manager brightness-ac" in brightness_login_text, "venom-brightness-login must feed the saved level into GPM's brightness-ac key"
assert "brightness-synced" in brightness_login_text, "venom-brightness-login must keep its per-user sync marker (no stomping mid-session changes on re-login)"
assert "/var/lib/venom/backlight" in brightness_login_text, "venom-brightness-login must read the level the root service saved"
brightness_autostart = root / "airootfs/etc/xdg/autostart/venom-brightness.desktop"
assert brightness_autostart.exists(), "Brightness autostart entry is missing"
_brightness_autostart_text = brightness_autostart.read_text(encoding="utf-8")
assert "Exec=/usr/local/bin/venom-brightness-login" in _brightness_autostart_text, "Brightness autostart entry must run venom-brightness-login"
assert 'install -D -m 0755 /usr/local/bin/venom-brightness-login "$target_root/usr/local/bin/venom-brightness-login"' in pacstrap_script, "venom-pacstrap must copy the brightness login hook into the installed system"
assert 'install -D -m 0644 /etc/xdg/autostart/venom-brightness.desktop "$target_root/etc/xdg/autostart/venom-brightness.desktop"' in pacstrap_script, "venom-pacstrap must copy the brightness autostart entry into the installed system"
assert '["/usr/local/bin/venom-brightness-login"]="0:0:755"' in profiledef_text, "profiledef must mark venom-brightness-login executable"
assert '["/usr/local/lib/venom/venom-backlight"]="0:0:755"' in profiledef_text, "profiledef must mark venom-backlight executable"

# --- Fastfetch (Venom system info) ---
# Config + V logo copied from the Venom stable branch; fastfetch is an
# official Arch package. The config must reach the installed user's home,
# so venom-pacstrap and venom-apply-desktop copy .config/fastfetch too.
ff_config = root / "airootfs/etc/skel/.config/fastfetch/config.jsonc"
ff_logo = root / "airootfs/etc/skel/.config/fastfetch/logo.txt"
assert ff_config.exists() and ff_logo.exists(), "Fastfetch config or logo is missing from /etc/skel"
assert "#2588ff" in ff_config.read_text(), "Fastfetch theme colour (Venom blue #2588ff) is missing"
assert "fastfetch" in apply_desktop, "venom-apply-desktop does not copy .config/fastfetch into the installed system"
assert ".config/fastfetch" in pacstrap_script, "venom-pacstrap does not seed .config/fastfetch into the target /etc/skel"

# --- Venom store (Shelly): dark with Venom blue accents ---
# Shelly 3.4.2 ships its own "Pearl" theme: by default it renders its
# own purple-accented dark palette and ignores the desktop GTK theme.
# The Venom look comes from its "system" theme mode (settings.json),
# which reads the desktop palette — including the Venom blue accent
# from the user's gtk-4.0/gtk.css. The settings file is tolerant JSON:
# a partial file loads fine and everything else keeps Shelly's
# defaults, so a two-field file is enough.
shelly_settings = root / "airootfs/etc/skel/.config/shelly/settings.json"
assert shelly_settings.exists(), "Shelly settings are missing from /etc/skel"
import json as _json
shelly_cfg = _json.loads(shelly_settings.read_text(encoding="utf-8"))
assert shelly_cfg.get("ThemeMode") == "system", "Shelly must run in system theme mode for the Venom look"
gtk_css = root / "airootfs/etc/skel/.config/gtk-4.0/gtk.css"
assert gtk_css.exists(), "Venom GTK4 accent override is missing from /etc/skel"
assert "accent_bg_color #2588ff" in gtk_css.read_text(encoding="utf-8"), "GTK4 accent must be Venom blue #2588ff"

# --- Rejected black theme REMOVED (Carlos, Dec 8, 2026) + NO GTK3
# user CSS at all (panel-rounding exception TRIED and REMOVED) ---
# The CSS-override theme ("barra pretona" / venom-tema 1.0-1.1) was
# rejected by Carlos on his installed v1 and ordered removed, back to
# the stock v1 look: no user gtk.css paints the windows or menus, the
# bar is stock Materia-dark, and the GTK4 file in skel is ONLY the Shelly
# accent above (the exact v1 file). This MATE edition has no Docklike
# at all (mate-panel launchers + window list instead), so there is no
# docklike config to guard — instead, no XFCE panel config of any kind
# may exist in the skel.
# A later exception — a shape-only gtk-3.0/gtk.css carrying one
# panel border-radius rule to round the floating bar's END
# corners — was tried in the XFCE edition, bench-proven for the corners, and then REMOVED
# the same day: the bench A/B showed the radius ALSO wraps every
# external-plugin icon in a dark disk that does not exist in v1's bar.
# Carlos's standing rule is
# icons perfectly straight, exactly as v1 — so NO gtk-3.0/gtk.css
# may exist in skel at all. The blanket ban below locks both the
# rejected theme AND the rounding rule out.
gtk3_css_path = root / "airootfs/etc/skel/.config/gtk-3.0/gtk.css"
assert not gtk3_css_path.exists(), "No gtk-3.0/gtk.css may ship in /etc/skel — no user GTK3 CSS at all (the rejected black theme AND the icon-wrapping panel border-radius both stay out; icons render exactly as v1)"
assert "window_bg_color" not in gtk_css.read_text(encoding="utf-8"), "The rejected black-theme palette must not ship in the GTK4 accent file"
assert not (root / "airootfs/etc/skel/.config/xfce4").exists(), "No XFCE config may ship in the skel (this is the MATE edition)"
assert not (root / "airootfs/etc/skel/.config/Thunar").exists(), "No Thunar config may ship in the skel (Caja is the file manager)"
assert not (root / "airootfs/etc/xdg/xfce4").exists(), "No XFCE system config may ship in /etc/xdg (this is the MATE edition)"
assert ".config/shelly" in pacstrap_script, "venom-pacstrap must seed .config/shelly into the target /etc/skel"
assert ".config/shelly" in apply_desktop, "venom-apply-desktop must copy .config/shelly into the installed system"

# --- The store is Shelly, 100% ORIGINAL (Carlos, Dec 9, 2026) ---
# Standing rule: every app keeps its ORIGINAL name and icon — a
# Venom-branded shortcut over someone else's app is gambiarra. So
# this edition has NO "Loja Venom" launcher: the store the user sees
# is Shelly itself, through the shelly package's own desktop entry
# (its own name and icon), never hidden and never renamed.
loja_desktop = root / "airootfs/usr/share/applications/loja-venom.desktop"
assert not loja_desktop.exists(), "No Loja Venom shortcut may ship in this edition (Carlos, Dec 9, 2026: Shelly stays 100% original)"
assert "loja-venom" not in pacstrap_script, "venom-pacstrap must not reference the removed Loja Venom shortcut"
assert "loja-venom" not in customize_text, "customize_airootfs.sh must not reference the removed Loja Venom shortcut"
assert "loja-venom" not in build_script, "build-iso.sh must not reference the removed Loja Venom shortcut"
# Shelly's own menu entry must stay EXACTLY as the shelly package
# ships it: nothing in the build may hide it (NoDisplay) or otherwise
# rewrite it, so customize_airootfs.sh must not touch the file at
# all. And it must NOT ship as a static file in
# airootfs/usr/share/applications either: mkarchiso copies airootfs
# into the live root before pacstrap, so the shelly package then
# refuses to install ("com.shellyorg.shelly.desktop exists in
# filesystem", run #107). venom-pacstrap copies the pristine file
# from the live root into the installed system instead.
shelly_override = root / "airootfs/usr/share/applications/com.shellyorg.shelly.desktop"
assert not shelly_override.exists(), "Shelly's desktop file must NOT ship as a static airootfs file (it breaks pacstrap; the package's own file is used as-is)"
assert "com.shellyorg.shelly.desktop" not in customize_text, "customize_airootfs.sh must not touch Shelly's own menu entry at all (no NoDisplay hiding — Shelly ships 100% original)"
assert "usr/share/applications/com.shellyorg.shelly.desktop" in pacstrap_script, "venom-pacstrap must copy Shelly's own menu entry (as-is, 100% original) into the installed system"

# --- "Sobre o Venom OS": Venom's own system panel (Carlos, Dec 6, 2026) ---
# Replaces the generic desktop system info: install date, days-using counter,
# live memory + processor bars, system info rows. python/python-gobject
# are in the installed manifest for it (the live session cannot run it).
# The app is pure GTK4 (no desktop-environment dependency), so it runs
# unchanged under MATE; only its info rows name the desktop.
sobre_app = root / "airootfs/usr/local/bin/venom-sobre"
assert sobre_app.exists(), "Sobre o Venom OS app is missing"
_sobre_text = sobre_app.read_text(encoding="utf-8")
assert "venom-install-date" in _sobre_text, "Sobre app must read the install date"
assert "Você usa o Venom OS há" in _sobre_text, "Sobre app must show the days-using counter"
assert '("Área de trabalho", "MATE")' in _sobre_text, "Sobre app must name MATE as the desktop in this edition"
sobre_launcher = root / "airootfs/usr/share/applications/sobre-venom.desktop"
assert sobre_launcher.exists(), "Sobre o Venom OS launcher is missing"
_sobre_launcher_text = sobre_launcher.read_text(encoding="utf-8")
assert "Name=Sobre o Venom OS" in _sobre_launcher_text, "Sobre launcher must be named Sobre o Venom OS"
assert "Exec=/usr/local/bin/venom-sobre" in _sobre_launcher_text, "Sobre launcher must run venom-sobre"
assert "venom-install-date" in pacstrap_script, "venom-pacstrap must record the install date in the target"
assert "/usr/local/bin/venom-sobre" in pacstrap_script, "venom-pacstrap must copy the Sobre app into the installed system"
assert "usr/share/applications/sobre-venom.desktop" in pacstrap_script, "venom-pacstrap must copy the Sobre launcher into the installed system"
assert "python" in packages and "python-gobject" in packages, "Installed manifest must include python + python-gobject for the Sobre app"
assert "usr/share/icons/hicolor/256x256/apps/venom.png" in pacstrap_script, "venom-pacstrap must copy the Venom icon into the installed system"
assert "venom-icon.png" in build_script and "hicolor/256x256/apps/venom.png" in build_script, "build-iso.sh must generate the Venom icon from the branding PNG (no binary in the profile)"
assert not (root / "airootfs/usr/share/icons/hicolor/256x256/apps/venom.png").exists(), "Venom icon must be generated at build time, not stored as a binary (the GitHub push cannot carry binaries)"

# --- Menu (Iniciar) button icon: round serpent-face logo (Carlos, Dec 8, 2026) ---
# The menu button icon keeps its own icon name "venom-menu" (the round
# serpent-face logo, same art as the browser icon), generated by
# build-iso.sh from the Venom branding PNG exactly like the
# "venom" icon above, and copied into the installed system by
# venom-pacstrap. In this MATE edition the icon is meant for the Brisk
# Menu button; whether Brisk 0.6.2 honors a custom button icon could
# not be verified statically (it is a VM-test item — see
# RELATORIO-MATE.txt), so the check asserts the icon pipeline only,
# not its consumption.
assert "usr/share/icons/hicolor/256x256/apps/venom-menu.png" in pacstrap_script, "venom-pacstrap must copy the menu icon into the installed system"
assert "venom-menu.png" in build_script and "hicolor/256x256/apps/venom-menu.png" in build_script, "build-iso.sh must generate the menu icon from the branding PNG (no binary in the profile)"
assert not (root / "airootfs/usr/share/icons/hicolor/256x256/apps/venom-menu.png").exists(), "Menu icon must be generated at build time, not stored as a binary (the GitHub push cannot carry binaries)"
assert (root / "branding/venom/venom-menu.png.b64").exists(), "Menu logo transport (venom-menu.png.b64) is missing from the Venom branding"

# --- "Modo Noturno": Venom's own night light (Carlos, Dec 7, 2026) ---
# GNOME's night light is the gsd-color plugin driving the compositor's
# gamma; MATE has no such service either, so the Venom tool applies the color
# temperature through XRandR gamma (the Redshift technique). The GUI is
# a GTK 4 window in the Venom look; the schedule is followed by the
# --watch loop started from the session autostart entry (this profile
# wires no systemd user units anywhere — system services only — so the
# autostart pattern of venom-wallpaper is the house pattern).
nightlight_app = root / "airootfs/usr/local/bin/venom-nightlight"
assert nightlight_app.exists(), "Modo Noturno tool is missing"
_nightlight_text = nightlight_app.read_text(encoding="utf-8")
assert "Modo Noturno" in _nightlight_text, "Night light tool must be titled Modo Noturno"
assert "kelvin_to_rgb" in _nightlight_text, "Night light tool must convert Kelvin to RGB gamma"
assert "sun_times" in _nightlight_text, "Night light tool must compute sunrise/sunset offline (GNOME parity: sunset-to-sunrise schedule)"
assert '"temperature": 4000' in _nightlight_text, "Night light default temperature must be 4000 K (GNOME's default)"
assert "xrandr" in _nightlight_text, "Night light tool must apply gamma through xrandr"
assert '"--apply" in argv' in _nightlight_text and '"--watch" in argv' in _nightlight_text, "Night light tool must support the --apply and --watch modes"
assert "nightlight.conf" in _nightlight_text, "Night light tool must persist settings in ~/.config/venom/nightlight.conf"
assert '["/usr/local/bin/venom-nightlight"]="0:0:755"' in profiledef_text, "profiledef must mark venom-nightlight executable"
nightlight_launcher = root / "airootfs/usr/share/applications/venom-nightlight.desktop"
assert nightlight_launcher.exists(), "Modo Noturno launcher is missing"
_nightlight_launcher_text = nightlight_launcher.read_text(encoding="utf-8")
assert "Name=Modo Noturno" in _nightlight_launcher_text, "Night light launcher must be named Modo Noturno"
assert "Exec=/usr/local/bin/venom-nightlight" in _nightlight_launcher_text, "Night light launcher must run venom-nightlight"
nightlight_autostart = root / "airootfs/etc/xdg/autostart/venom-nightlight-apply.desktop"
assert nightlight_autostart.exists(), "Modo Noturno autostart entry is missing"
_nightlight_autostart_text = nightlight_autostart.read_text(encoding="utf-8")
assert "Exec=/usr/local/bin/venom-nightlight --watch" in _nightlight_autostart_text, "Night light autostart entry must run venom-nightlight --watch"
assert "/usr/local/bin/venom-nightlight" in pacstrap_script, "venom-pacstrap must copy the Modo Noturno tool into the installed system"
assert "usr/share/applications/venom-nightlight.desktop" in pacstrap_script, "venom-pacstrap must copy the Modo Noturno launcher into the installed system"
assert "etc/xdg/autostart/venom-nightlight-apply.desktop" in pacstrap_script, "venom-pacstrap must copy the Modo Noturno autostart entry into the installed system"
assert "xorg-xrandr" in packages, "Installed manifest must include xorg-xrandr (the Modo Noturno tool drives xrandr)"

# --- Venom installer: visible on the live desktop + its scripts executable ---
# (Carlos, Dec 6, 2026: the installer must be seen and must install Venom.)
# The live desktop shows an "Instalar o Venom OS" icon (skel/Desktop is
# copied into the live user's home; venom-pacstrap does not copy Desktop/,
# so the icon is live-only). The icon launches Venom's OWN graphical
# installer (venom-installer) elevated via pkexec; the polkit action is
# Venom's own (os.venom.Installer) and the live rules file answers YES
# for liveuser only, so a double-click opens the installer with no
# password prompt and no terminal.
installer_icon = root / "airootfs/etc/skel/Desktop/install-venom.desktop"
assert installer_icon.exists(), "Live desktop installer icon is missing"
_installer_text = installer_icon.read_text(encoding="utf-8")
assert "Name=Instalar o Venom OS" in _installer_text, "Installer icon must be named Instalar o Venom OS"
assert "Exec=pkexec /usr/local/bin/venom-installer" in _installer_text, "Installer icon must launch venom-installer elevated via pkexec"
assert "Icon=venom" in _installer_text, "Installer icon must use the Venom snake icon"
# Git stores every file as 0644 and mkarchiso copies airootfs with those
# modes — but venom-installer execs venom-pacstrap and
# venom-apply-desktop directly (no shell), and venom-os-release is guarded
# by [[ -x ]]. Without a build-time chmod the install itself would fail
# with Permission denied (found in the pre-build verification of Dec 6).
assert "chmod 0755 /usr/local/bin/venom" in customize_text, "customize_airootfs.sh must chmod the Venom scripts executable in the live ISO"
# The installer launcher must be executable in the live system: a
# non-executable .desktop file on the Desktop makes XFCE show the
# "untrusted application launcher" dialog and the installer never opens
# (QEMU retest of build #119, Dec 6, 2026). Git stores every file as
# 0644, so customize_airootfs.sh sets +x on the skel copy and on the
# live user's copy at build time.
assert "chmod 0755 /etc/skel/Desktop/install-venom.desktop" in customize_text, "customize_airootfs.sh must make the installer launcher executable in the live system (skel copy)"
assert "chmod 0755 /home/liveuser/Desktop/install-venom.desktop" in customize_text, "customize_airootfs.sh must make the installer launcher executable in the live system (live-user copy)"
assert "s/#444444/#2588ff/g" in customize_text, "Venom overlay generation must recolor the ColorScheme-Text #444444 (6 icons use it as the main color, the rest use #dfdfdf)"
# The click path: launcher -> pkexec -> Venom's own polkit action ->
# venom-installer as root. The rules file must answer YES for liveuser
# only, and the policy must pin the exec path to venom-installer.
installer_rules = (root / "airootfs/etc/polkit-1/rules.d/49-venom-installer.rules").read_text(encoding="utf-8")
assert "os.venom.Installer.pkexec.run" in installer_rules, "Live polkit rules must cover the Venom installer action"
assert 'subject.user == "liveuser"' in installer_rules, "Live polkit rules must answer YES for liveuser only"
installer_policy = (root / "airootfs/usr/share/polkit-1/actions/os.venom.Installer.policy").read_text(encoding="utf-8")
assert 'org.freedesktop.policykit.exec.path">/usr/local/bin/venom-installer' in installer_policy, "Installer polkit action must pin the exec path to venom-installer"
# The Venom monitor replaces the desktop's own one: the generic "About MATE"
# entry (mate-about.desktop) is hidden with NoDisplay
# in the live system (customize) and in the installed system (pacstrap),
# so the menu shows only "Sobre o Venom OS" as the system information.
assert "about_desktop=/usr/share/applications/mate-about.desktop" in customize_text, "customize_airootfs.sh must hide the generic MATE About entry in the live system"
assert "$target_root/usr/share/applications/mate-about.desktop" in pacstrap_script, "venom-pacstrap must hide the generic MATE About entry in the installed system too"

# --- Venom MATE panels (top + bottom) + desktop defaults (layout + dconf) ---
# The MATE counterpart of the XFCE edition's xfconf XML files. Two
# static profile files carry the whole desktop:
#   * airootfs/usr/share/mate-panel/layouts/venom.layout — the panel
#     layout mate-panel materializes into the user's dconf panel
#     config on first login (same keyfile format as the stock
#     default/fedora/linuxmint layouts shipped in the mate-panel
#     package, verified against mate-panel 1.28.1);
#   * airootfs/etc/dconf/db/local.d/00-venom-mate + etc/dconf/profile/
#     user — the dconf system defaults (layout choice, themes,
#     wallpaper, Marco, Caja desktop icons), compiled at build time
#     by customize_airootfs.sh (`dconf update`).
# There is NO per-user panel file in the skel in this edition.
_layout_path = root / "airootfs/usr/share/mate-panel/layouts/venom.layout"
assert _layout_path.exists(), "Venom MATE panel layout is missing"
_layout_text = _layout_path.read_text(encoding="utf-8")
assert "[Toplevel bottom]" in _layout_text, "MATE layout must define the bottom panel"
assert "[Toplevel top]" in _layout_text, "MATE layout must define the top panel (Carlos, Dec 9, 2026: TWO panels)"
assert "orientation=bottom" in _layout_text, "MATE layout must have a bottom panel"
assert "orientation=top" in _layout_text, "MATE layout must have a top panel"
assert "size=40" in _layout_text, "MATE bottom panel must be 40px"
assert "expand=true" in _layout_text, "MATE panels must expand full width (mate-panel has no floating/length-97 mode)"
# TWO panels (Carlos, Dec 9, 2026; final arrangement): TOP =
# Brisk Menu at the left, five plain LAUNCHER objects
# (object-type=launcher — atalhos puros, sem estado de janela)
# beside it, notification area + clock (time + dd/mm/yyyy date)
# at the right; BOTTOM = the STOCK MATE window list (the
# "barra padrão", factory defaults + group-windows='always')
# + show-desktop at the right. The bottom panel first carried the mate-applet-dock
# extension; Carlos removed it on Dec 9, 2026 ~18:27 after the
# multi-dot indicator complaint: "Deixa a barra padrão. É o
# que vai funcionar" — the Dock object must NOT come back, and
# the Dock on the top panel was also rejected; launchers on
# top + the stock window list at the bottom is the final
# arrangement.
assert "applet-iid=BriskMenuFactory::BriskMenu" in _layout_text, "MATE layout must include the Brisk Menu (the Whisker equivalent)"
assert "applet-iid=DockAppletFactory::DockApplet" not in _layout_text, "MATE layout must NOT use the Dock applet (Carlos removed the dock extension, Dec 9, 2026: 'Deixa a barra padrão')"
assert "applet-iid=WnckletFactory::WindowListApplet" in _layout_text, "MATE layout must use the stock window list (barra padrão) on the bottom panel"
assert _layout_text.count("\nobject-type=launcher") == 5, f"MATE layout must define exactly 5 launcher objects (got {_layout_text.count(chr(10) + 'object-type=launcher')})"
for _launcher_desktop in ("caja-browser.desktop", "firefox.desktop", "mate-terminal.desktop", "venom-mensagens.desktop", "matecc.desktop"):
    assert f"launcher-location=/usr/share/applications/{_launcher_desktop}" in _layout_text, f"MATE layout must have a top-panel launcher pointing at {_launcher_desktop}"
assert "applet-iid=NotificationAreaAppletFactory::NotificationArea" in _layout_text, "MATE layout must include the notification area (systray)"
assert "applet-iid=ClockAppletFactory::ClockApplet" in _layout_text, "MATE layout must include the clock applet"
assert "applet-iid=WnckletFactory::ShowDesktopApplet" in _layout_text, "MATE layout must include the show-desktop applet"
for _forbidden in ("brave", "ashyterm", "plank", "forja", "bigcommunity", "big-comm", "pamac"):
    assert _forbidden not in _layout_text.lower(), f"MATE layout must not contain {_forbidden}"
# Object placement: menu/launchers/notification-area/clock on the
# TOP panel, window-list/show-desktop on the BOTTOM panel;
# positions ascend within each panel (visual left-to-right).
_obj_sections = re.split(r"\n\[Object ", _layout_text)[1:]
_obj_panel = {}
_by_panel = {}
for _sec in _obj_sections:
    _name = _sec.split("]", 1)[0]
    _tp = re.search(r"toplevel-id=(\w+)", _sec).group(1)
    _obj_panel[_name] = _tp
    _by_panel.setdefault(_tp, []).append(int(re.search(r"position=(\d+)", _sec).group(1)))
assert _obj_panel.get("menu") == "top" and _obj_panel.get("notification-area") == "top" and _obj_panel.get("clock") == "top", f"Brisk Menu, tray and clock must be on the TOP panel (got {_obj_panel})"
assert all(_obj_panel.get(_launcher_obj) == "top" for _launcher_obj in ("launcher-caja", "launcher-firefox", "launcher-terminal", "launcher-mensagens", "launcher-settings")), f"All five launchers must be on the TOP panel (got {_obj_panel})"
assert _obj_panel.get("window-list") == "bottom" and _obj_panel.get("show-desktop") == "bottom", f"Window list and show-desktop must be on the BOTTOM panel (got {_obj_panel})"
assert "dock" not in _obj_panel, f"MATE layout must not define a dock object (got {_obj_panel})"
assert len(_obj_sections) == 10, f"MATE layout must define exactly 10 objects (got {len(_obj_sections)})"
assert all(_v == sorted(_v) for _v in _by_panel.values()), f"MATE layout positions must ascend within each panel (got {_by_panel})"

# dconf defaults: profile + keyfile.
_dconf_profile = root / "airootfs/etc/dconf/profile/user"
assert _dconf_profile.exists(), "dconf profile is missing (sessions would not read the Venom MATE defaults)"
assert "system-db:local" in _dconf_profile.read_text(encoding="utf-8"), "dconf profile must read the local system database"
assert "system-db:site" not in _dconf_profile.read_text(encoding="utf-8"), "dconf profile must NOT reference a site database (no site.d sources exist; the missing db spammed xsession-errors and coincided with live panel applet load failures in the mate-v1 install test)"
_dconf_keyfile = root / "airootfs/etc/dconf/db/local.d/00-venom-mate"
assert _dconf_keyfile.exists(), "Venom MATE dconf defaults keyfile is missing"
_dconf_text = _dconf_keyfile.read_text(encoding="utf-8")
assert "default-layout='venom'" in _dconf_text, "MATE defaults must select the Venom panel layout"
assert "gtk-theme='Materia-dark'" in _dconf_text, "MATE defaults must set the Materia-dark GTK theme"
assert "icon-theme='venom'" in _dconf_text, "MATE defaults must set the Venom icon theme"
assert "font-name='Noto Sans 10'" in _dconf_text, "MATE defaults must set the Noto Sans interface font"
assert "enable-animations=false" in _dconf_text, "MATE defaults must disable animations (weak-laptop tuning)"
assert "[org/mate/marco/general]" in _dconf_text and "theme='Materia-dark'" in _dconf_text, "Marco must use the Materia-dark window border theme"
# dconf group names must match the REAL GSettings schema paths,
# verified against the installed gschema files (mate-desktop /
# mate-settings-daemon): org.mate.interface lives at
# /org/mate/desktop/interface/, org.mate.background at
# /org/mate/desktop/background/, org.mate.Marco.general at
# /org/mate/marco/general/ (lowercase) and org.mate.peripherals-mouse
# at /org/mate/desktop/peripherals/mouse/. Groups written at the
# naive paths are silently ignored by every MATE component (caught
# by the chroot desktop preview, Dec 9, 2026).
assert "[org/mate/desktop/interface]" in _dconf_text, "interface defaults must use the real schema path /org/mate/desktop/interface/"
assert "[org/mate/desktop/background]" in _dconf_text, "background defaults must use the real schema path /org/mate/desktop/background/"
assert "[org/mate/desktop/peripherals/mouse]" in _dconf_text, "mouse defaults must use the real schema path /org/mate/desktop/peripherals/mouse/"
assert "compositing-manager=true" in _dconf_text, "Marco compositing must be ON (modern look with shadows, not the flat uncomposited stock look)"
assert "picture-filename='/usr/share/backgrounds/venom/venom-wallpaper.png'" in _dconf_text, "MATE defaults must set the Venom wallpaper"
assert "picture-options='zoom'" in _dconf_text, "MATE wallpaper must be zoomed"
assert "cursor-theme='Bibata-Modern-Classic'" in _dconf_text, "MATE defaults must set the Bibata cursor"
# Bibata trim (Dec 9, 2026 — the MATE ISO hit 2.01 GiB, over GitHub's
# 2 GiB Release limit): the AUR package ships twelve cursor variants
# (~337 MB) but Venom only uses Bibata-Modern-Classic, so
# customize_airootfs.sh must drop the other eleven from the live root
# (the installed system still gets the full package via pacstrap).
assert "for _venom_cursor in /usr/share/icons/Bibata-*" in customize_text, "customize_airootfs.sh must trim the unused Bibata cursor variants from the live image"
assert "*/Bibata-Modern-Classic) ;;" in customize_text, "Bibata trim must keep Bibata-Modern-Classic"
# Clock: hora + DATA dd/mm/aaaa sempre visíveis na barra (Carlos,
# Dec 9, 2026). O applet usa o schema relocatable
# org.mate.panel.applet.clock (verificado no mate-panel 1.28.1: keys
# format/custom-format/show-date) instanciado no caminho do objeto
# "clock" do layout — os defaults abaixo miram exatamente esse caminho.
assert "[org/mate/panel/objects/clock/prefs]" in _dconf_text, "MATE defaults must configure the clock applet at the layout object's prefs path"
assert "format='custom'" in _dconf_text, "Clock must use the custom format (hora + data escritos)"
assert "custom-format='%H:%M  %d/%m/%Y'" in _dconf_text, "Clock custom format must show 24h time + dd/mm/yyyy date"
assert "show-date=true" in _dconf_text, "Clock must keep show-date=true (a data aparece mesmo se o formato voltar a 24-hour)"
# Sem prefs do Dock: o objeto "dock" NÃO existe mais no layout
# (Carlos removeu a extensão do dock em Dec 9, 2026 ~18:27 —
# "Deixa a barra padrão. É o que vai funcionar"), então os
# defaults não podem carregar a seção de prefs dele. O PACOTE
# mate-applet-dock continua nos manifestos (só o objeto do
# painel saiu).
assert "[org/mate/panel/objects/dock/prefs]" not in _dconf_text, "MATE defaults must not configure Dock prefs (the layout has no dock object — Carlos removed the dock extension, Dec 9, 2026)"
# Barra padrão com UM ajuste (Carlos, Dec 9, 2026 ~18:28): a
# lista de janelas roda com os defaults de fábrica, exceto o
# agrupamento — "o que for do mesmo programa abrir empilhado;
# programa diferente abre do lado". group-windows='always'
# empilha as janelas do mesmo programa num botão só.
assert "[org/mate/panel/objects/window-list/prefs]" in _dconf_text, "MATE defaults must configure the window list at the layout object's prefs path"
assert "group-windows='always'" in _dconf_text, "Window list must stack windows of the same program into a single button (group-windows='always', Carlos Dec 9, 2026)"
assert "mate-applet-dock" in packages and "mate-applet-dock" in iso_packages, "mate-applet-dock must be in both manifests (it provides the compact grouped task buttons)"
# Caja desktop icons: Home + Trash visible, Computer + Network hidden,
# volumes shown — the same set the XFCE edition's xfce4-desktop.xml
# shows (asserted here in their dconf form).
assert "home-icon-visible=true" in _dconf_text, "Caja desktop must show the Home icon"
assert "trash-icon-visible=true" in _dconf_text, "Caja desktop must show the Trash icon"
assert "computer-icon-visible=false" in _dconf_text, "Caja desktop must hide the Computer icon"
assert "network-icon-visible=false" in _dconf_text, "Caja desktop must hide the Network icon"
# The defaults must travel into the installed system: venom-pacstrap
# copies /etc/dconf + the layout file (venom-apply-desktop re-checks
# both — asserted in the installed-desktop section below).
assert "usr/share/mate-panel/layouts/venom.layout" in pacstrap_script, "venom-pacstrap must copy the MATE panel layout into the installed system"
assert "/etc/dconf/db/local.d/00-venom-mate" in pacstrap_script, "venom-pacstrap must copy the Venom MATE dconf defaults into the installed system"
# Venom Calendário: the XFCE edition's clock-click entry point does
# not exist under MATE (the MATE clock applet opens its own calendar
# and has no "command" property). The tool itself still ships and
# travels, for parity with the XFCE edition and for manual launch.
assert (root / "airootfs/usr/local/bin/venom-calendario").exists(), "venom-calendario must exist in the profile (kept for parity with the XFCE edition)"
assert 'install -D -m 0755 /usr/local/bin/venom-calendario "$target_root/usr/local/bin/venom-calendario"' in pacstrap_script, "venom-pacstrap must copy venom-calendario into the installed system"
# General guard (the build #147 defect class): EVERY Venom tool
# invoked by a desktop config that venom-pacstrap copies into the
# installed system (launchers, autostart entries) must itself be in
# venom-pacstrap's copy list — a target config pointing at a tool the
# target never receives is a dead control (the build #147 QEMU
# install test caught exactly this class in the XFCE edition).
_referenced_tools = set()
for _cfg_path in (root / "airootfs/usr/share/applications/sobre-venom.desktop",
                  root / "airootfs/usr/share/applications/venom-nightlight.desktop",
                  root / "airootfs/etc/xdg/autostart/venom-nightlight-apply.desktop",
                  root / "airootfs/etc/xdg/autostart/venom-brightness.desktop",
                  root / "airootfs/etc/xdg/autostart/venom-wallpaper.desktop"):
    _referenced_tools.update(re.findall(r"Exec=(?:/usr/local/bin/)?(venom-[a-z-]+)", _cfg_path.read_text(encoding="utf-8")))
for _tool in sorted(_referenced_tools):
    assert f'install -D -m 0755 /usr/local/bin/{_tool} "$target_root/usr/local/bin/{_tool}"' in pacstrap_script, f"venom-pacstrap must copy {_tool} into the installed system (a desktop config that travels there invokes it)"
# Autostart entries must be visible to MATE (OnlyShowIn), or the
# wallpaper hook and the night-light watcher never run in this edition.
for _auto in ("venom-wallpaper.desktop", "venom-nightlight-apply.desktop", "venom-brightness.desktop"):
    _auto_text = (root / f"airootfs/etc/xdg/autostart/{_auto}").read_text(encoding="utf-8")
    assert "OnlyShowIn=MATE;" in _auto_text, f"{_auto} must autostart under MATE (OnlyShowIn=MATE)"
# Installer launcher trust under Caja: customize seeds
# metadata::trusted (the Nautilus-family mechanism Caja checks) with
# the same time-boxed, read-back-verified block the XFCE edition uses
# for its xfdesktop checksum — the checksum mechanism itself must NOT
# be used here.
assert "metadata::trusted" in customize_text, "customize_airootfs.sh must seed metadata::trusted for the installer launcher (the Caja trust mechanism)"
assert "metadata::xfce-exe-checksum" not in customize_text, "customize_airootfs.sh must not use the xfdesktop checksum mechanism in the MATE edition"

# --- Installed system must get the Venom desktop, not stock MATE ---
# Step 1: venom-pacstrap seeds the target's /etc/skel (before the user step).
assert 'for item in .config/gtk-3.0 .config/gtk-4.0 .config/fastfetch .config/shelly' in pacstrap_script, "venom-pacstrap must list the GTK, fastfetch and Shelly skel config to copy"
assert 'cp -a "/etc/skel/$item" "$target_root/etc/skel/$item"' in pacstrap_script, "venom-pacstrap must copy the live skel config into the target's /etc/skel"
# Step 1b: the MATE defaults are system files, not skel files —
# venom-pacstrap copies /etc/dconf into the target and refuses without
# them (the anti-stock lock), and venom-apply-desktop re-checks both
# the dconf tree and the layout file with live fallbacks.
assert 'cp -a /etc/dconf/. "$target_root/etc/dconf/"' in pacstrap_script, "venom-pacstrap must copy the dconf defaults tree CONTENTS into the installed system (a plain cp -a of the dir nests it into /etc/dconf/dconf when the target dir already exists — proven by the mate-v1 install test)"
assert "Refusing to install: live /etc/dconf Venom MATE defaults are missing" in pacstrap_script, "venom-pacstrap must refuse to install without the Venom MATE defaults"

# Step 2: venom-installer runs venom-apply-desktop after its user step
# and applies the config to the created user's home. It runs from the
# live environment with the target root, because the script lives on
# the live ISO only (the step order is asserted in the installer
# block above).
assert "[APPLY_DESKTOP, TARGET]" in installer_text, "venom-installer must call venom-apply-desktop with the target root"

apply_path = root / "airootfs/usr/local/bin/venom-apply-desktop"
assert apply_path.exists(), "venom-apply-desktop script is missing from the live airootfs"
apply_script = apply_path.read_text(encoding="utf-8")
assert ".config/gtk-3.0" in apply_script and ".config/fastfetch" in apply_script and ".config/shelly" in apply_script, "venom-apply-desktop must copy the GTK, fastfetch and Shelly skel config"
assert ".config/xfce4" not in apply_script and ".config/Thunar" not in apply_script, "venom-apply-desktop must not copy XFCE/Thunar config in the MATE edition"
assert "etc/dconf" in apply_script and "00-venom-mate" in apply_script, "venom-apply-desktop must re-check the target's Venom MATE dconf defaults (fallback copy)"
assert "usr/share/mate-panel/layouts/venom.layout" in apply_script, "venom-apply-desktop must re-check the target's MATE panel layout (fallback copy)"
assert '"$target_root"/home/*' in apply_script, "venom-apply-desktop must iterate the target's user homes"
assert "uid < 1000" in apply_script, "venom-apply-desktop must only apply the desktop to regular users (UID >= 1000)"
assert "chown -R" in apply_script, "venom-apply-desktop must fix ownership of the copied config"
assert "/etc/skel" in apply_script, "venom-apply-desktop must seed the target's /etc/skel as a fallback"

# --- Venom branding art (branding/venom) ---
# Carlos's own art: venom-logo.png (snake + "VENOM OS" lettering),
# venom-icon.png (snake head) and venom-menu.png (round serpent face).
# build-iso.sh derives the live icons from them (hicolor venom.png
# for the Venom apps/installer, venom-menu.png for the Whisker button, and
# the installer sidebar icon under /usr/share/venom-installer).
for logo_file in ("venom-logo.png", "venom-icon.png", "venom-menu.png"):
    logo_path = root / "branding/venom" / logo_file
    assert logo_path.exists() and logo_path.stat().st_size > 0, f"Branding logo file {logo_file} is missing"
# The logos travel in the repo as base64 text (the GitHub push cannot carry
# binaries); the workflows decode them before the check runs. The encoded
# copy must match the real PNG byte for byte, so the ISO always gets the
# exact logo.
import base64 as _b64
for logo_file in ("venom-logo.png", "venom-icon.png", "venom-menu.png"):
    b64_path = root / "branding/venom" / (logo_file + ".b64")
    assert b64_path.exists(), f"Encoded logo {b64_path} is missing"
    assert _b64.b64decode(b64_path.read_text()) == (root / "branding/venom" / logo_file).read_bytes(), f"Encoded logo {logo_file}.b64 does not match {logo_file}"
for workflow_file in (".github/workflows/build-iso.yml", ".github/workflows/static-checks.yml"):
    workflow_text = (root / workflow_file).read_text()
    assert "base64 -d branding/venom/venom-logo.png.b64" in workflow_text, f"{workflow_file} must decode the Venom logo before the check"
    assert "base64 -d branding/venom/venom-icon.png.b64" in workflow_text, f"{workflow_file} must decode the Venom icon before the check"
    assert "base64 -d branding/venom/venom-menu.png.b64" in workflow_text, f"{workflow_file} must decode the Whisker menu logo before the check"
# Venom wallpaper (Carlos, Dec 6, 2026): blue snake face on pure black.
# Same base64 transport as the branding logos; the workflows decode it
# before the check runs, and venom-pacstrap copies it into the installed
# system (applications loop).
wallpaper_path = root / "airootfs/usr/share/backgrounds/venom/venom-wallpaper.png"
assert wallpaper_path.exists() and wallpaper_path.stat().st_size > 0, "Venom wallpaper file is missing"
wallpaper_b64 = root / "airootfs/usr/share/backgrounds/venom/venom-wallpaper.png.b64"
assert wallpaper_b64.exists(), "Encoded wallpaper is missing"
assert _b64.b64decode(wallpaper_b64.read_text()) == wallpaper_path.read_bytes(), "Encoded wallpaper .b64 does not match venom-wallpaper.png"
assert "usr/share/backgrounds/venom/venom-wallpaper.png" in pacstrap_script, "venom-pacstrap must copy the Venom wallpaper into the installed system"
for workflow_file in (".github/workflows/build-iso.yml", ".github/workflows/static-checks.yml"):
    workflow_text = (root / workflow_file).read_text()
    assert "base64 -d airootfs/usr/share/backgrounds/venom/venom-wallpaper.png.b64" in workflow_text, f"{workflow_file} must decode the Venom wallpaper before the check"
assert "branding/venom" in build_script, "build-iso.sh must derive the live icons from the Venom branding art"

# --- Venom wallpaper: dconf default + session-start hook ---
# Under MATE there is no xfdesktop fallback file to replace: the
# wallpaper is the dconf system DEFAULT (org.mate.background in
# 00-venom-mate, asserted in the MATE desktop section above), so a
# fresh account shows the serpent with no per-monitor configuration
# at all — the whole build-#120 defect class (xfdesktop falling back
# to a stock image on outputs the skel did not name) does not exist
# here. The XFCE edition's snake-JPEG fallback transport must NOT
# ship in this edition.
assert not (root / "airootfs/usr/share/backgrounds/venom/snake.jpg.b64").exists(), "The xfdesktop snake-JPEG fallback transport must not ship in the MATE edition"
assert "snake.jpg.b64" not in customize_text and "xfce-blue.jpg" not in customize_text, "customize_airootfs.sh must not decode an xfdesktop wallpaper fallback in the MATE edition"
# Session-start hook (parity with the XFCE edition): a script + XDG
# autostart entry (every user, live and installed) that re-asserts
# the wallpaper in the USER's settings via gsettings at every login —
# and must never fail the session (the dconf default covers a hook
# failure).
hook_script = root / "airootfs/usr/local/bin/venom-wallpaper"
assert hook_script.exists(), "Venom wallpaper hook script is missing"
_hook_text = hook_script.read_text(encoding="utf-8")
assert "gsettings set org.mate.background picture-filename" in _hook_text, "Wallpaper hook must set the wallpaper via gsettings (org.mate.background)"
assert "picture-options" in _hook_text, "Wallpaper hook must set the wallpaper picture-options (zoom)"
assert "xfconf-query" not in _hook_text and "xfdesktop" not in _hook_text, "Wallpaper hook must not use xfconf/xfdesktop in the MATE edition"
assert "/usr/share/backgrounds/venom/venom-wallpaper.png" in _hook_text, "Wallpaper hook must set the Venom wallpaper file"
hook_desktop = root / "airootfs/etc/xdg/autostart/venom-wallpaper.desktop"
assert hook_desktop.exists(), "Venom wallpaper autostart entry is missing"
_hook_desktop_text = hook_desktop.read_text(encoding="utf-8")
assert "Exec=/usr/local/bin/venom-wallpaper" in _hook_desktop_text, "Wallpaper autostart entry must run venom-wallpaper"
assert "/usr/local/bin/venom-wallpaper" in pacstrap_script, "venom-pacstrap must copy the wallpaper hook script into the installed system"
assert "etc/xdg/autostart/venom-wallpaper.desktop" in pacstrap_script, "venom-pacstrap must copy the wallpaper autostart entry into the installed system"
# Tray blue (build #120): the systray network/bluetooth icons were
# missing from the Venom overlay in #119 (0 of 194 network-*.svg and 0
# of 5 bluetooth-*.svg), so nm-applet/blueman fell through to the gray
# parent theme — the wired icon in the #119 tray is
# network-wired-activated-symbolic (no network-wired-symbolic.svg
# exists in Papirus-Dark). The overlay generation must copy them too.
assert "network*.svg" in customize_text and "bluetooth*.svg" in customize_text, "customize_airootfs.sh must copy the systray network/bluetooth icons into the Venom overlay"

# The new script must be executable in the ISO image.
assert '["/usr/local/bin/venom-apply-desktop"]="0:0:755"' in profiledef_text, "profiledef must mark venom-apply-desktop executable"

# --- Delivery: the build ends at the GitHub artifact (expires in 1
# day); the public 24-hour link is created OUTSIDE the build by Muse
# (storage.to), because the old in-workflow bashupload step hung the
# run for hours (build #127) and bashupload truncates downloads
# (proven Dec 5, 2026). The checksum must go into the artifact folder
# too, so the artifact really contains ISO + checksum.
build_workflow = (root / ".github/workflows/build-iso.yml").read_text()
assert "retention-days: 1" in build_workflow, "GitHub artifact must expire after 1 day"
assert "name: venom-iso" in build_workflow, "Artifact must be named venom-iso"
assert "tee scripts/out/SHA256SUMS" in build_workflow, "Checksum must be written into scripts/out so it goes into the artifact"
assert "bashupload" not in build_workflow, "bashupload must stay out of the build (broken host: truncates downloads and hangs the run)"

print("Package, MATE, Firefox, Shelly, Venom installer and AUR repository checks passed.")
PY
bash -n profiledef.sh airootfs/root/customize_airootfs.sh
bash -n scripts/build-aur-packages.sh
bash -n scripts/build-iso.sh
bash -n scripts/check-venom.sh
bash -n airootfs/usr/local/bin/venom-pacstrap
bash -n airootfs/usr/local/bin/venom-apply-desktop
bash -n airootfs/usr/local/bin/venom-wallpaper
bash -n airootfs/usr/local/bin/venom-brightness-login
bash -n airootfs/usr/local/lib/venom/venom-backlight
