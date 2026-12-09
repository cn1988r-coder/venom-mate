# Venom OS MATE — ISO profile

Build profile for the **Venom OS** live ISO, **MATE edition**
(repository `cn1988r-coder/venom-mate`; the XFCE edition lives in its
own repository). Brazilian-only, MATE desktop, always the LTS kernel,
installer is Venom's own graphical installer (`venom-installer`),
store is Shelly. The profile root is this repository root (flat
layout): `profiledef.sh`, `packages.x86_64`, `pacman.conf`,
`airootfs/`, `syslinux/`, `efiboot/`, `branding/`, `scripts/`.

The layout is a flat archiso profile structure; the build itself uses
plain upstream archiso (`mkarchiso` from the `archiso` package) with
mkinitcpio and `linux-lts` — no forked mkarchiso, no dracut, no
third-party repository. Only Venom OS identity appears anywhere in
the ISO: the base distribution is only a build base, and nothing of
it is identified, branded or credited in the system.

## Hard rules

- **Brazilian-only**: live session is `pt_BR.UTF-8` only, keyboard
  ABNT2 (`br` / `abnt2` / `abnt2`); the installer opens in Portuguese.
- **Always LTS kernel**: `linux-lts` + `linux-lts-headers` everywhere;
  the regular `linux` package is blocked by `IgnorePkg = linux` in
  every pacman.conf. Syslinux and systemd-boot entries boot
  `vmlinuz-linux-lts` / `initramfs-linux-lts.img`.
- **MATE desktop**: two panels — a top panel (Brisk Menu, clock with
  the time and the date in DD/MM/YYYY, notification area) and a
  bottom panel with the window buttons in the compact style, each
  app's windows grouped/stacked under a single button with the
  open-window count. Marco window manager, Caja file manager.
  Materia-dark + Venom icon theme + Bibata-Modern-Classic cursor,
  Noto Sans. Screen brightness is saved on shutdown and restored on
  boot and login (`venom-brightness-restore`), so the level the user
  set survives a reboot.
- **Apps only**: Firefox, Shelly (the store, with its own original
  name and icon), Timeshift, Venom Mensagens, and Venom's own system
  monitor (`venom-monitor`, "Monitor do Sistema" — it replaces the
  stock MATE system monitor). No LibreOffice, no Pamac, no Snap —
  Flatpak yes.
- **Installer installs Venom only**: `venom-installer` runs
  `venom-pacstrap` with the full Venom
  manifest; the locks in `venom-pacstrap` and `venom-apply-desktop`
  refuse to install a bare system or a stock-looking desktop.
  `scripts/check-venom.sh` asserts all of this, including that
  no branding, package, repository or configuration from the base
  distribution reaches the live or the installed system (the base
  stays only a base, never identified).
- **System updates are Arch-only** (`pacman -Syu`); Venom apps update
  through the separate terminal commands `venom` / `venom-update` /
  `venom-install` (see `airootfs/etc/pacman-venom.conf`).

## Build

Inside an Arch Linux system or container:

```sh
bash scripts/check-venom.sh   # static checks (needs python3-yaml)
bash scripts/build-aur-packages.sh  # builds papirus-folders,
                                    # python-clickgen, bibata-cursor-theme,
                                    # shelly, grub-btrfs-git and brisk-menu
                                    # into /repo and stages the
                                    # venom-mensagens and venom-monitor
                                    # packages there
bash scripts/build-iso.sh           # assembles the profile and runs mkarchiso
```

The ISO appears in `scripts/out/` as `venom-mate-<date>-x86_64.iso`.
GitHub Actions builds it on push (`.github/workflows/build-iso.yml`,
manual dispatch too) and publishes a GitHub Release named
**Venom OS MATE** (tag `venom-mate-v1`) with the ISO as a single
asset — that release link is the download link.

## Known gaps

- **Wallpaper**: the Venom wallpaper (black background, blue snake
  face) is integrated — desktop background in the live and installed
  system; the boot menu (syslinux) and GRUB still use plain dark
  colours (no branded boot image yet).
- **Boot path is the same as the old Arch ISO** (syslinux BIOS flow),
  so this re-base alone does not prove the VM boot failure fixed —
  the ISO still needs a real boot test (QEMU/VM) before it can be
  trusted to boot on Carlos's machine.
