# systemd units (canonical copies in this repo)

`system/` holds the six system units and `user/` the two user
units, byte-identical to `cros-helpers/systemd/`. They are not
installed from cros-helpers at package-build time; each distro
package carries its own copies (`arch/cros-bin/*.service`,
`debian/files/systemd/`, `fedora/files/systemd/`) so an AUR,
`.deb`, or Copr build is self-contained. If the helpers units
change, re-copy them into all four places and check with
`diff -r` against this directory.

The tarball itself ships only `cros-session.target` (user); the
session entry `/usr/share/wayland-sessions/cros.desktop` also
ships in the tarball. Packages install these units disabled:
helpers run as session children by default, and enabling the
units is a documented manual step (see `arch/README.md`).
