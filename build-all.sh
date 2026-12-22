#!/bin/sh
# build-all.sh — build every Cros binary package from the release
# tarball into dist/, with a SHA256SUMS file. No CI anywhere: run it
# on a host that has the distro tools, or let it delegate per distro
# to the project distroboxes (cros-arch, cros-debian, cros-fedora,
# cros-void) when they exist.
#
# Usage: ./build-all.sh [tarball] [out-dir]
#   tarball  default: $CROS_TARBALL, else
#            ../../Build/dist/cros-160.0.8177.0-glibc-x86_64.tar.zst
#            (the project's build tree). Its sha256 must match the
#            pinned v0.1.0-alpha checksum below; set
#            CROS_ALLOW_ANY_TARBALL=1 to build from another tarball
#            (the PKGBUILD/spec/template pins then disagree with it
#            and each distro build will say so).
#   out-dir  default: ./dist
#
# Artifacts: cros-bin-*.pkg.tar.zst (arch/), cros-bin_*.deb
# (debian/), cros-bin-*.rpm (fedora/), cros-*.xbps (void/), plus a
# copy of the tarball itself and SHA256SUMS covering all of them.
#
# A distro whose tooling is reachable neither on the host nor in a
# box is skipped with a warning; the summary at the end names what
# was produced and what was skipped. Set SKIP_ARCH=1 SKIP_DEB=1
# SKIP_RPM=1 SKIP_XBPS=1 to force a subset.
set -eu

HERE=$(cd "$(dirname -- "$0")" && pwd)
EXPECTED_SHA256='536253a31205a62a6f77fb2b9a80a9336b5268f610d7438b3d6d44ae4ec1d347'
TARBALL="${1:-${CROS_TARBALL:-$HERE/../../Build/dist/cros-160.0.8177.0-glibc-x86_64.tar.zst}}"
OUT_DIR="${2:-$HERE/dist}"
DISTROBOX="${DISTROBOX:-distrobox}"

[ -f "$TARBALL" ] || {
  echo "build-all.sh: tarball not found: $TARBALL" >&2
  exit 1
}
for tool in tar zstd sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "build-all.sh: missing host tool: $tool" >&2
    exit 1
  }
done
ACTUAL_SHA256=$(sha256sum "$TARBALL" | cut -d' ' -f1)
if [ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ] && [ "${CROS_ALLOW_ANY_TARBALL:-0}" != "1" ]; then
  echo "build-all.sh: tarball sha256 mismatch:" >&2
  echo "build-all.sh:   got      $ACTUAL_SHA256" >&2
  echo "build-all.sh:   expected $EXPECTED_SHA256" >&2
  echo "build-all.sh: set CROS_ALLOW_ANY_TARBALL=1 to build anyway" >&2
  exit 1
fi
VERSION=$(basename -- "$TARBALL" | sed 's/^cros-//; s/-glibc-x86_64\.tar\.zst$//')
mkdir -p "$OUT_DIR"
OUT_DIR=$(cd "$OUT_DIR" && pwd)
echo "build-all.sh: tarball $TARBALL (cros $VERSION)"
echo "build-all.sh: output $OUT_DIR"

PRODUCED=""
SKIPPED=""
note_produced() { PRODUCED="$PRODUCED $1"; }
note_skipped() { SKIPPED="$SKIPPED $1"; }

box_exists() {
  command -v "$DISTROBOX" >/dev/null 2>&1 || return 1
  "$DISTROBOX" list 2>/dev/null | grep -qE "\\| $1[[:space:]]+\\|"
}
in_box() { # in_box <name> <command...>
  box="$1"; shift
  "$DISTROBOX" enter "$box" -- sh -c "$*"
}

# --- Arch -------------------------------------------------------------
build_arch() {
  [ "${SKIP_ARCH:-0}" = "1" ] && { note_skipped arch '(skipped by env)'; return 0; }
  PKGDIR="$HERE/arch/cros-bin"
  if command -v makepkg >/dev/null 2>&1; then
    cp -f "$TARBALL" "$PKGDIR/"
    ( cd "$PKGDIR" && makepkg -f --noconfirm >/dev/null && makepkg --printsrcinfo >.SRCINFO )
  elif box_exists cros-arch; then
    cp -f "$TARBALL" "$PKGDIR/"
    in_box cros-arch "cd '$PKGDIR' && makepkg -f --noconfirm >/dev/null && makepkg --printsrcinfo > .SRCINFO" || return 1
  else
    note_skipped arch '(no makepkg here, no cros-arch box)'
    return 0
  fi
  for f in "$PKGDIR"/cros-bin-"$VERSION"-*-x86_64.pkg.tar.zst; do
    [ -f "$f" ] || continue
    cp -f "$f" "$OUT_DIR/"
    note_produced "$(basename -- "$f")"
  done
}

# --- Debian / Ubuntu ---------------------------------------------------
build_deb() {
  [ "${SKIP_DEB:-0}" = "1" ] && { note_skipped deb '(skipped by env)'; return 0; }
  if command -v dpkg-deb >/dev/null 2>&1; then
    "$HERE/debian/build-deb.sh" "$TARBALL" "$OUT_DIR" >/dev/null
  elif box_exists cros-debian; then
    in_box cros-debian "cd '$HERE' && ./debian/build-deb.sh '$TARBALL' '$OUT_DIR'" >/dev/null || return 1
  elif box_exists cros-ubuntu; then
    in_box cros-ubuntu "cd '$HERE' && ./debian/build-deb.sh '$TARBALL' '$OUT_DIR'" >/dev/null || return 1
  else
    note_skipped deb '(no dpkg-deb here, no cros-debian/cros-ubuntu box)'
    return 0
  fi
  for f in "$OUT_DIR"/cros-bin_"$VERSION"-*_amd64.deb; do
    [ -f "$f" ] || continue
    case " $PRODUCED " in *" $(basename -- "$f") "*) ;; *) note_produced "$(basename -- "$f")" ;; esac
  done
}

# --- Fedora ------------------------------------------------------------
build_rpm() {
  [ "${SKIP_RPM:-0}" = "1" ] && { note_skipped rpm '(skipped by env)'; return 0; }
  if command -v rpmbuild >/dev/null 2>&1; then
    stage_and_build_rpm
  elif box_exists cros-fedora; then
    in_box cros-fedora "TOP=\$(mktemp -d); mkdir -p \"\$TOP/SOURCES\" \"\$TOP/SPECS\" \"\$TOP/BUILD\" \"\$TOP/RPMS\" \"\$TOP/SRPMS\"; cp -f '$TARBALL' \"\$TOP/SOURCES/\"; cp -f '$HERE'/fedora/files/systemd/system/*.service '$HERE'/fedora/files/systemd/user/*.service \"\$TOP/SOURCES/\"; cp -f '$HERE/fedora/cros-bin.spec' \"\$TOP/SPECS/\"; rpmbuild -ba --define \"_topdir \$TOP\" \"\$TOP/SPECS/cros-bin.spec\" >/dev/null; find \"\$TOP/RPMS\" -name 'cros-bin-*.rpm' -exec cp -f {} '$OUT_DIR/' \\;; rm -rf \"\$TOP\"" || return 1
  else
    note_skipped rpm '(no rpmbuild here, no cros-fedora box)'
    return 0
  fi
  for f in "$OUT_DIR"/cros-bin-"$VERSION"-*.rpm; do
    [ -f "$f" ] || continue
    case " $PRODUCED " in *" $(basename -- "$f") "*) ;; *) note_produced "$(basename -- "$f")" ;; esac
  done
}

stage_and_build_rpm() { # host path (also mirrored for the box below)
  TOP=$(mktemp -d)
  trap 'rm -rf "$TOP"' EXIT INT TERM
  mkdir -p "$TOP/SOURCES" "$TOP/SPECS" "$TOP/BUILD" "$TOP/RPMS" "$TOP/SRPMS"
  cp -f "$TARBALL" "$TOP/SOURCES/"
  cp -f "$HERE"/fedora/files/systemd/system/*.service \
        "$HERE"/fedora/files/systemd/user/*.service "$TOP/SOURCES/"
  cp -f "$HERE/fedora/cros-bin.spec" "$TOP/SPECS/"
  rpmbuild -ba --define "_topdir $TOP" "$TOP/SPECS/cros-bin.spec" >/dev/null
  find "$TOP/RPMS" -name 'cros-bin-*.rpm' -exec cp -f {} "$OUT_DIR/" \;
}

# --- Void (xbps) ---------------------------------------------------------
build_xbps() {
  [ "${SKIP_XBPS:-0}" = "1" ] && { note_skipped xbps '(skipped by env)'; return 0; }
  VP="${CROS_VOID_PACKAGES:-$HERE/../../Build/void-packages}"
  [ -x "$VP/xbps-src" ] || {
    note_skipped xbps '(no void-packages tree; set CROS_VOID_PACKAGES)'
    return 0
  }
  sync_cmd="rm -rf '$VP/srcpkgs/cros' && cp -a '$HERE/void/srcpkgs/cros' '$VP/srcpkgs/cros' && mkdir -p '$VP/hostdir/sources/cros-$VERSION' && cp -f '$TARBALL' '$VP/hostdir/sources/cros-$VERSION/'"
  if box_exists cros-void; then
    in_box cros-void "sh -c \"$sync_cmd\" && cd '$VP' && ./xbps-src pkg cros" >/dev/null || return 1
  elif [ "$(id -u)" != "0" ] && [ -x "$VP/xbps-src" ]; then
    sh -c "$sync_cmd" || return 1
    ( cd "$VP" && ./xbps-src pkg cros >/dev/null ) || return 1
  else
    note_skipped xbps '(xbps-src needs a non-root host or the cros-void box)'
    return 0
  fi
  # binpkgs accumulates old revisions; ship only the newest one.
  NEWEST=$(ls "$VP"/hostdir/binpkgs/cros-"$VERSION"_*.x86_64.xbps 2>/dev/null | sort -V | tail -n 1)
  if [ -n "$NEWEST" ] && [ -f "$NEWEST" ]; then
    cp -f "$NEWEST" "$OUT_DIR/"
    note_produced "$(basename -- "$NEWEST")"
  fi
}

build_arch
build_deb
build_rpm
build_xbps

cp -f "$TARBALL" "$OUT_DIR/"
echo "build-all.sh: writing SHA256SUMS"
: >"$OUT_DIR/SHA256SUMS.tmp"
for f in "$OUT_DIR"/cros-bin-*.pkg.tar.zst "$OUT_DIR"/cros-bin_*.deb \
         "$OUT_DIR"/cros-bin-*.rpm "$OUT_DIR"/cros-"$VERSION"_*.xbps \
         "$OUT_DIR/$(basename -- "$TARBALL")"; do
  [ -f "$f" ] || continue
  ( cd "$OUT_DIR" && sha256sum "$(basename -- "$f")" ) >>"$OUT_DIR/SHA256SUMS.tmp"
done
mv "$OUT_DIR/SHA256SUMS.tmp" "$OUT_DIR/SHA256SUMS"

echo "build-all.sh: produced:$PRODUCED"
[ -n "$SKIPPED" ] && echo "build-all.sh: skipped:$SKIPPED"
echo "build-all.sh: artifacts in $OUT_DIR:"
ls -lh "$OUT_DIR"
[ -f "$OUT_DIR/SHA256SUMS" ] && cat "$OUT_DIR/SHA256SUMS"
