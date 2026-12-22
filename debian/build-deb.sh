#!/bin/sh
# build-deb.sh — build cros-bin .deb from the published release tarball.
#
# Usage: debian/build-deb.sh [tarball] [out-dir]
#   tarball  default: $CROS_TARBALL, else the v0.1.0-alpha release URL
#            is NOT fetched implicitly; pass a local path (the default
#            local path is ../../Build/dist/ next to this repo, the
#            project's build tree). See README.md for the curl form.
#   out-dir  default: ./dist (repo root) — pass the repo dist/ to
#            collect several distro artifacts in one place.
#
# Requires: dpkg-deb, tar, zstd. Run it in a Debian/Ubuntu box
# (cros-debian / cros-ubuntu); the host need not have dpkg tooling.
# Staging is a mktemp dir; source trees are never touched.
# The .deb is one file for Debian 13 and Ubuntu 24.04+: Depends uses
# alternatives (e.g. libgtk-3-0t64 | libgtk-3-0) where the two
# distros renamed the package.
set -eu

HERE=$(cd "$(dirname -- "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
TARBALL="${1:-${CROS_TARBALL:-$ROOT/../../Build/dist/cros-160.0.8177.0-glibc-x86_64.tar.zst}}"
OUT_DIR="${2:-$ROOT/dist}"

for tool in dpkg-deb tar zstd; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "build-deb.sh: missing tool: $tool" >&2
    exit 1
  }
done
[ -f "$TARBALL" ] || {
  echo "build-deb.sh: tarball not found: $TARBALL" >&2
  echo "build-deb.sh: download the v0.1.0-alpha release tarball first" >&2
  echo "build-deb.sh: (URL and sha256 are in debian/README.md)" >&2
  exit 1
}
echo "build-deb.sh: tarball sha256:"
sha256sum "$TARBALL"

VERSION=$(sed -n 's/^Version: //p' "$HERE/control")
ARCH=$(sed -n 's/^Architecture: //p' "$HERE/control")
OUT="$OUT_DIR/cros-bin_${VERSION}_${ARCH}.deb"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT INT TERM
STAGE="$WORK/stage"
mkdir -p "$STAGE"

echo "build-deb.sh: extracting tarball"
mkdir -p "$WORK/tree"
tar --zstd -xf "$TARBALL" -C "$WORK/tree"
cp -a "$WORK/tree/usr" "$WORK/tree/etc" "$STAGE/"

# Extraction as a user drops the sandbox setuid bit; the .deb must
# carry it (dpkg-deb --root-owner-group only fixes owners).
chmod 4755 "$STAGE/usr/lib/cros-shell/chrome_sandbox"

# The runit tree is Void's supervision source; systemd units replace
# it here (same rule as arch/ and fedora/).
rm -rf "$STAGE/usr/share/cros/services/runit"

echo "build-deb.sh: systemd units"
mkdir -p "$STAGE/usr/lib/systemd/system" "$STAGE/usr/lib/systemd/user"
for u in "$HERE"/files/systemd/system/*.service; do
  install -Dm644 "$u" "$STAGE/usr/lib/systemd/system/$(basename -- "$u")"
done
for u in "$HERE"/files/systemd/user/*.service; do
  install -Dm644 "$u" "$STAGE/usr/lib/systemd/user/$(basename -- "$u")"
done
# usr/lib/systemd/user/cros-session.target and
# usr/share/wayland-sessions/cros.desktop arrive with the tarball.

echo "build-deb.sh: control"
mkdir -p "$STAGE/DEBIAN"
SIZE=$(du -sk --exclude=DEBIAN "$STAGE" | cut -f1)
sed "s/^Installed-Size: .*/Installed-Size: $SIZE/" "$HERE/control" \
  >"$STAGE/DEBIAN/control"
for s in postinst prerm postrm; do
  install -Dm755 "$HERE/maintainer/$s" "$STAGE/DEBIAN/$s"
done
# /etc files are conffiles: user edits survive upgrades, `apt remove`
# keeps them, `apt purge` deletes them (standard Debian behavior).
printf '%s\n' \
  '/etc/cros/features.conf' \
  '/etc/pam.d/cros' \
  '/etc/pam.d/cros-lock' >"$STAGE/DEBIAN/conffiles"

mkdir -p "$OUT_DIR"
echo "build-deb.sh: packing $OUT (installed-size ${SIZE} KiB)"
dpkg-deb --root-owner-group --build "$STAGE" "$OUT.tmp"
mv -f "$OUT.tmp" "$OUT"
sha256sum "$OUT"
ls -lh "$OUT"
echo "build-deb.sh: done: $OUT"
