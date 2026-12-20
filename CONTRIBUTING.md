# Contributing to cros-packaging

`cros-packaging` builds the distributable Cros artifacts from the
`cros-shell`, `cros-helpers`, and `cros-session` trees:

- `tarball/` — `make-tarball.sh glibc` produces
  `cros-<ver>-glibc-x86_64.tar.zst` with `install.sh`/`uninstall.sh`
  (prefix `/`, idempotent, manifest-based removal).
- `void/` — the xbps-src template that repackages the tarball for Void
  Linux (the pilot distro).

General rules (commit style, DCO, gates, ground rules) are at the bottom of
this file. Product documentation lives in
[cros-docs](https://github.com/Cros-Ltd/cros-docs).

## Set up

Tarball builds run in the Void distrobox (the build host has no meson):

```sh
distrobox create --name cros-void --image ghcr.io/void-linux/void-glibc-full
distrobox enter cros-void
./tarball/make-tarball.sh glibc   # writes Build/dist/ next to the tree
```

## Tests

There is no unit suite; verification is the container matrix:

1. Fresh box: `install.sh`, `chrome --version`, `ldd` with no
   "not found", sandbox setuid bit present.
2. Nested smoke: headless weston + `cros-nested` (private runtime dir)
   reaches the user session, exo socket answers `wayland-info`, a GTK
   app from the distro opens through exo.
3. `uninstall.sh` leaves no installed paths behind (manifest check).

The xbps template's `distfiles` points at the published GitHub release
tarball with a pinned `checksum`; for local builds, pre-seed
`hostdir/sources/cros-<version>/` as documented at the top of the template
and refresh `checksum` after rebuilding the tarball. Never point the
template at local home paths.


## Commit style and DCO

One logical change per commit. Prefix with the area, imperative mood, no
period at the end:

```
session: resolve XDG user dirs, pin stock Files UI
patch: fix shelf matching for X11 windows
void: cros rev _9 (refresh tarball checksum)
docs: add Fedora install guide
```

Sign off every commit with the Developer Certificate of Origin:

```
git commit -s
Signed-off-by: Your Name <you@example.com>
```

Use a real name and an email you control (GitHub noreply addresses are fine).
Unsigned commits will be asked to be resent.

## Brand and attribution gates

Cros keeps upstream attribution visible and product naming clean:

- `cros-docs/tools/brand-gate.sh <path>` must pass for your paths.
- `cros-docs/tools/check-attribution.sh <repo>` must pass: LICENSE stays, and
  NOTICE keeps the AuraDE credit (https://github.com/Cam396/aurade).
- Third-party code keeps its original license and NOTICE entries. BSD-3 code
  may be reused with attribution; GPL code from other projects is read as
  design reference only and must not be copied into Cros (all Cros repos are
  BSD-3-Clause).

## Ground rules (all repos)

- Cros is a Linux desktop for any PC. It does not choose, recommend, or ship
  a browser: links and files open with the distro default app (xdg-open /
  mimeapps, never named in Cros docs or UI).
- There is no app store in Cros, not even a shortcut to the distro store.
- Widevine, proprietary codecs and similar are the distro's job; Cros does
  not embed or download proprietary CDM/codecs.
- Integration with the host system uses generic Linux standards (D-Bus,
  logind/elogind, NetworkManager, PipeWire, PAM `include login`). Distro
  specifics only when unavoidable, documented in cros-docs.
- Session/container tests must use a private runtime dir
  (`cros-nested` default) with their own PipeWire — never touch the host
  `/run/user/1000` audio stack.
- Never commit secrets, tokens, passwords, private IPs, personal hostnames,
  or personal home paths.
- Product language: Cros users are Linux desktop users. "Chromebook" refers
  only to real Chromebook hardware (e.g. a de-Googled Chromebook used as a
  test machine), never to Cros itself or its users.
