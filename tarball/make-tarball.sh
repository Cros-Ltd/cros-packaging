#!/bin/sh
# make-tarball.sh — build the Cros release tarball for one flavor.
#
# Usage: make-tarball.sh glibc [out-dir]
#
# Staging (all under a mktemp dir; source repos are never touched):
#   1. meson setup + compile + DESTDIR install of cros-helpers and
#      cros-session (--prefix=/usr)
#   2. copy of the cros-shell tree (Build/dest-release) usr/ as-is
#   3. LICENSE + NOTICE of each repo under usr/share/licenses/cros-*/
#      (the shell tree already ships its own plus chromium-credits.html)
#   4. runit system services (the helpers dirs with a log/ subdir) under
#      usr/share/cros/services/runit/ (inert until --enable-services)
#   5. install.sh, uninstall.sh, FILES, VERSION at the tarball root
#
# Inputs (env overrides; defaults are relative to the Cros checkout
# that holds this repo):
#   CROS_HELPERS_DIR  (…/Repos/cros-helpers)
#   CROS_SESSION_DIR  (…/Repos/cros-session)
#   CROS_SHELL_TREE   (…/Build/dest-release, holds usr/)
#   CROS_VERSION      (…/Repos/cros-shell/pins/chromium.version)
# Output: <out-dir>/cros-<ver>-<flavor>-x86_64.tar.zst
#   (default out-dir …/Build/dist)
#
# Requires: meson, ninja, python3, tar, zstd. Run it where those
# exist — on this project, inside the cros-void container (the NixOS
# host has no meson). Needs no root: tar entries are forced to 0:0.
set -eu

usage() {
  echo "usage: make-tarball.sh glibc [out-dir]" >&2
  exit 2
}

[ "${1:-}" = "glibc" ] || {
  if [ "${1:-}" = "musl" ]; then
    echo "make-tarball.sh: musl tarball is post-MVP (plan Task 7)" >&2
  else
    usage
  fi
  exit 2
}
FLAVOR="glibc"

HERE=$(cd "$(dirname -- "$0")" && pwd)
CROS_DIR=$(cd "$HERE/../../.." && pwd)
HELPERS_DIR="${CROS_HELPERS_DIR:-$CROS_DIR/Repos/cros-helpers}"
SESSION_DIR="${CROS_SESSION_DIR:-$CROS_DIR/Repos/cros-session}"
SHELL_TREE="${CROS_SHELL_TREE:-$CROS_DIR/Build/dest-release}"
VERSION="${CROS_VERSION:-$(cat "$CROS_DIR/Repos/cros-shell/pins/chromium.version")}"
OUT_DIR="${2:-${CROS_DIST_DIR:-$CROS_DIR/Build/dist}}"
[ -n "$VERSION" ] || { echo "make-tarball.sh: empty version" >&2; exit 1; }

missing=""
for tool in meson ninja python3 tar zstd; do
  command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
[ -z "$missing" ] || {
  echo "make-tarball.sh: missing tools:$missing" >&2
  exit 1
}
[ -f "$HELPERS_DIR/meson.build" ] || {
  echo "make-tarball.sh: no helpers repo: $HELPERS_DIR" >&2
  exit 1
}
[ -f "$SESSION_DIR/meson.build" ] || {
  echo "make-tarball.sh: no session repo: $SESSION_DIR" >&2
  exit 1
}
[ -x "$SHELL_TREE/usr/lib/cros-shell/chrome" ] || {
  echo "make-tarball.sh: no shell tree: $SHELL_TREE" >&2
  exit 1
}

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT INT TERM
STAGE="$WORK/stage"
mkdir -p "$STAGE"

build_one() { # build_one <name> <srcdir> [meson args...]
  name="$1"
  src="$2"
  shift 2
  echo "make-tarball.sh: [$name] meson setup"
  meson setup "$WORK/b-$name" "$src" --prefix=/usr --buildtype=release "$@" \
    >"$WORK/log-$name-setup.txt" 2>&1 || {
    tail -n 20 "$WORK/log-$name-setup.txt" >&2
    echo "make-tarball.sh: [$name] meson setup failed" >&2
    exit 1
  }
  echo "make-tarball.sh: [$name] ninja"
  ninja -C "$WORK/b-$name" >"$WORK/log-$name-build.txt" 2>&1 || {
    tail -n 20 "$WORK/log-$name-build.txt" >&2
    echo "make-tarball.sh: [$name] build failed" >&2
    exit 1
  }
  echo "make-tarball.sh: [$name] DESTDIR install"
  DESTDIR="$STAGE" meson install -C "$WORK/b-$name" \
    >"$WORK/log-$name-install.txt" 2>&1 || {
    tail -n 20 "$WORK/log-$name-install.txt" >&2
    echo "make-tarball.sh: [$name] install failed" >&2
    exit 1
  }
}

build_one helpers "$HELPERS_DIR"
# No -Dchromium-src: the CrosIcons theme needs a Chromium tree, so the
# session build skips it by design (same as the Void e2e runs).
build_one session "$SESSION_DIR"

echo "make-tarball.sh: copying shell tree"
cp -a "$SHELL_TREE/usr/." "$STAGE/usr/"

echo "make-tarball.sh: licenses"
for repo in helpers session; do
  case "$repo" in
    helpers) src="$HELPERS_DIR" ;;
    session) src="$SESSION_DIR" ;;
  esac
  mkdir -p "$STAGE/usr/share/licenses/cros-$repo"
  cp -a "$src/LICENSE" "$src/NOTICE" "$STAGE/usr/share/licenses/cros-$repo/"
done
[ -f "$STAGE/usr/share/licenses/cros-shell/chromium-credits.html" ] || {
  echo "make-tarball.sh: shell tree lacks chromium-credits.html" >&2
  exit 1
}

echo "make-tarball.sh: runit services"
mkdir -p "$STAGE/usr/share/cros/services/runit"
n_svc=0
for svc_dir in "$HELPERS_DIR"/runit/*/; do
  [ -f "${svc_dir}run" ] && [ -d "${svc_dir}log" ] || continue
  cp -a "$svc_dir" "$STAGE/usr/share/cros/services/runit/"
  n_svc=$((n_svc + 1))
done
[ "$n_svc" -gt 0 ] || {
  echo "make-tarball.sh: no runit system services found" >&2
  exit 1
}
echo "make-tarball.sh: staged $n_svc runit system service(s)"

printf 'cros %s %s x86_64\n' "$VERSION" "$FLAVOR" >"$STAGE/VERSION"
cp -a "$HERE/install.sh" "$HERE/uninstall.sh" "$STAGE/"
chmod 0755 "$STAGE/install.sh" "$STAGE/uninstall.sh"
(cd "$STAGE" && find usr etc -mindepth 1 | LC_ALL=C sort >FILES)

for required in \
  usr/lib/cros-shell/chrome \
  usr/bin/cros-session \
  usr/bin/cros-helpers-run \
  usr/share/wayland-sessions/cros.desktop \
  etc/pam.d/cros \
  etc/pam.d/cros-lock \
; do
  grep -qxF "$required" "$STAGE/FILES" || {
    echo "make-tarball.sh: staged tree lacks $required" >&2
    exit 1
  }
done
echo "make-tarball.sh: staged $(wc -l <"$STAGE/FILES") paths"

mkdir -p "$OUT_DIR"
TARBALL="$OUT_DIR/cros-$VERSION-$FLAVOR-x86_64.tar.zst"
echo "make-tarball.sh: packing $TARBALL"
# Two steps, not a pipe: /bin/sh has no pipefail, so a failed tar must
# not slip through behind a successful zstd.
tar --sort=name --owner=0 --group=0 --numeric-owner \
  -C "$STAGE" -cf "$WORK/cros.tar" usr etc install.sh uninstall.sh FILES VERSION
zstd -T0 -q "$WORK/cros.tar" -o "$TARBALL.tmp"
mv -f "$TARBALL.tmp" "$TARBALL"
sha256sum "$TARBALL"
du -h "$TARBALL"
echo "make-tarball.sh: done: $TARBALL"
