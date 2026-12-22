# Arch Linux: cros-bin (AUR-ready, not yet published)

`cros-bin/` is an AUR-ready `-bin` PKGBUILD: it repackages the
published release tarball
(`cros-160.0.8177.0-glibc-x86_64.tar.zst`, sha256 in the PKGBUILD)
with the systemd units from `../systemd/` next to it. Nothing is
compiled. `cros-git/` is a stub for the heavy from-source build; see
`cros-git/README.md`.

Status: the package is built and smoke-tested locally (see
`../reports/l8-packages.md` in the project reports). It is **not
published to the AUR** — that needs the author's AUR account.

## Build and install locally

```sh
cd arch/cros-bin
makepkg --printsrcinfo > .SRCINFO   # already committed; regenerate after edits
makepkg -si                          # builds, resolves depends, installs
/usr/lib/cros-shell/chrome --version   # Chromium 160.0.8177.0
```

Local builds without network: put the tarball in the build directory
first (makepkg reuses a source file that is already present), or
point `source[0]` at a `file://` URL and refresh `sha256sums`.

Remove with `sudo pacman -R cros-bin`. System dependencies stay
installed; any Linux desktop uses them.

## What the package installs

- The tarball trees `usr/` and `etc/` as-is, except the inert
  `usr/share/cros/services/runit/` copy (Void's runit source; the
  xbps package installs that one under `/etc/sv`).
- Session entry `/usr/share/wayland-sessions/cros.desktop` (ships in
  the tarball) — pick **Cros** in your display manager, or run
  `cros-session` from a TTY.
- System units in `/usr/lib/systemd/system/`: `cros-host-bridge`,
  `cros-powerd`, `cros-session-manager`, `cros-shill-nm-adapter`,
  `cros-shim-spaced`, `cros-shim-timedate`.
- User units in `/usr/lib/systemd/user/`: `cros-desktop-bridge`,
  `xdg-desktop-portal-cros`, plus `cros-session.target` from the
  tarball.

Units are installed **disabled**, like the Void runit services.
Helpers run as session children by default (`CROS_HELPERS=auto`);
the session detects supervised helpers on its own. To supervise
them instead (optional):

```sh
sudo systemctl enable cros-host-bridge cros-powerd cros-session-manager \
  cros-shill-nm-adapter cros-shim-spaced cros-shim-timedate
systemctl --user enable cros-desktop-bridge xdg-desktop-portal-cros
```

Do not enable both modes for the same helper; `CROS_HELPERS=0` in
`/etc/cros/features.conf` tells the session to never start its own
children. Details: cros-docs `install/arch.md`.

## Publish to the AUR (author account required)

An agent cannot do this step: it needs the author's own AUR
account and SSH key. Exact steps, when publishing:

1. Create the account at https://aur.archlinux.org (if none yet),
   add your SSH public key, and make sure the account name can own
   `cros-bin`.
2. Clone the empty AUR repo and copy this directory's files in:
   `PKGBUILD`, `.SRCINFO`, `cros-bin.install`, and the eight
   `*.service` files next to the PKGBUILD (the PKGBUILD lists them
   as local sources; all of them must be committed).
3. Regenerate `.SRCINFO` and check it in the clone:
   `makepkg --printsrcinfo > .SRCINFO`
4. Review once with `namcap PKGBUILD` (install `namcap` if needed)
   and a fresh `makepkg -si` in a clean box.
5. Commit and push the AUR repo:
   `git add . && git commit -m 'initial import: cros-bin 160.0.8177.0-1' && git push aur master`
   (the AUR remote URL is `ssh://aur@aur.archlinux.org/cros-bin.git`).
6. Verify the package page shows the PKGBUILD and sources, then
   test `yay -S cros-bin` (or `paru`) from a clean account/box.
7. Announce/update only after that test passes. For a new tarball:
   bump `pkgver`/`pkgrel`, update the tarball sha256, regenerate
   `.SRCINFO`, and push the AUR repo again.

Keep the unit copies in sync: if `cros-helpers/systemd/` changes,
copy the files here and into `debian/files/` and `fedora/files/`,
then confirm with `diff -r` against `../systemd/`.
