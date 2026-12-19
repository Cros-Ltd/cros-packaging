#!/bin/sh
# install.sh — install this Cros tarball onto / (prefix /usr). Idempotent.
#
# Usage: ./install.sh [--enable-services]
#
# Copies the tarball's usr/ and etc/ trees onto the filesystem, records
# every installed path in /var/lib/cros/manifest (read back by
# uninstall.sh), and drops a copy of uninstall.sh at
# /usr/share/cros/uninstall.sh. Re-running overwrites the same files and
# rewrites the manifest.
#
# --enable-services: on Void Linux only, install the runit system
# services to /etc/sv/<name> and link them into /var/service/.
# Without the flag the service sources stay inert under
# /usr/share/cros/services/runit/. On other distros the flag warns and
# does nothing (the file install still succeeds). The flag fails
# loudly when /var/service dangles (runsvdir not running): the file
# install is already committed then, so just re-run once runsvdir
# exists.
#
# DESTDIR (empty default) stages the install under a test root instead
# of /; root is required unless DESTDIR is set. Re-running rewrites the
# manifest from scratch, so repeat --enable-services (or uninstall
# first) to keep an enabled install enabled.
set -eu

ENABLE_SERVICES=0
for arg in "$@"; do
  case "$arg" in
    --enable-services) ENABLE_SERVICES=1 ;;
    -h|--help) sed -n '2,/^#$/p' "$0" | sed 's/^# \?//'; exit 0 ;;
    *) echo "install.sh: unknown option: $arg" >&2; exit 2 ;;
  esac
done

[ -f ./FILES ] && [ -d ./usr ] || {
  echo "install.sh: run from the extracted tarball root (FILES/usr missing)" >&2
  exit 1
}
if [ "$(id -u)" -ne 0 ] && [ -z "${DESTDIR:-}" ]; then
  echo "install.sh: run as root" >&2
  exit 1
fi

ROOT="${DESTDIR:-/}"
case "$ROOT" in /) ROOT="" ;; *) ROOT="${ROOT%/}" ;; esac
IS_ROOT=0
[ "$(id -u)" -eq 0 ] && IS_ROOT=1
# The tarball is usually extracted as a user but installed as root:
# root-owned files regardless of who extracted. (Symlinks made by this
# script are already root-owned; cp -a copies are not.)
own() { if [ "$IS_ROOT" -eq 1 ]; then chown -h 0:0 "$1"; fi; }
MANIFEST_DIR="$ROOT/var/lib/cros"
MANIFEST="$MANIFEST_DIR/manifest"
VERSION_STR=$(cat ./VERSION 2>/dev/null || echo "cros (unknown version)")
mkdir -p "$MANIFEST_DIR"
TMP_MANIFEST="$MANIFEST.new"
: >"$TMP_MANIFEST"

# Records go to the temp manifest during the file install, then to the
# live manifest once it is committed (service enablement appends).
MANIFEST_LIVE="$TMP_MANIFEST"
record_f() { printf 'F %s\n' "$1" >>"$MANIFEST_LIVE"; }
record_d() { printf 'D %s\n' "$1" >>"$MANIFEST_LIVE"; }

printf '# %s (installed %s)\n' "$VERSION_STR" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >"$TMP_MANIFEST"
# Parent dirs first: the reverse-order uninstall prunes children before
# these. (FILES itself skips the usr/etc starting points; var/* below
# are created by this script, not shipped in the tarball.)
record_d "$ROOT/var"
record_d "$ROOT/var/lib"
record_d "$MANIFEST_DIR"
record_d "$ROOT/usr"
record_d "$ROOT/etc"

n_files=0
n_dirs=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  src="./$rel"
  dest="$ROOT/$rel"
  if [ -L "$src" ] || [ -f "$src" ]; then
    mkdir -p "$(dirname -- "$dest")"
    cp -a "$src" "$dest"
    own "$dest"
    record_f "$dest"
    n_files=$((n_files + 1))
  elif [ -d "$src" ]; then
    mkdir -p "$dest"
    record_d "$dest"
    n_dirs=$((n_dirs + 1))
  else
    echo "install.sh: warning: $rel vanished, skipped" >&2
  fi
done <./FILES

enable_services() {
  id_like=""
  if [ -r "$ROOT/etc/os-release" ]; then
    # shellcheck disable=SC1090
    . "$ROOT/etc/os-release"
    id_like=" ${ID:-} ${ID_LIKE:-} "
  fi
  case "$id_like" in
    *" void "*) ;;
    *)
      echo "install.sh: not Void Linux, --enable-services skipped" >&2
      return 0
      ;;
  esac
  src_base="$ROOT/usr/share/cros/services/runit"
  if [ ! -d "$src_base" ]; then
    echo "install.sh: no runit services in tree, nothing to enable" >&2
    return 0
  fi
  enabled=0
  mkdir -p "$ROOT/etc/sv"
  record_d "$ROOT/etc/sv"
  # /var/service on Void is a symlink to the live runsvdir: never
  # mkdir over it (that would break supervision), and refuse when it
  # dangles (runsvdir is not running, e.g. inside a container).
  livedir="$ROOT/var/service"
  if [ -L "$livedir" ]; then
    if [ ! -d "$livedir" ]; then
      echo "install.sh: $livedir is a dangling symlink (runsvdir not running?); cannot enable services" >&2
      return 1
    fi
  elif [ ! -d "$livedir" ]; then
    mkdir -p "$livedir"
    record_d "$livedir"
  fi
  for svc_dir in "$src_base"/*/; do
    [ -f "${svc_dir}run" ] || continue
    name=$(basename -- "$svc_dir")
    if [ ! -f "${svc_dir}log/run" ]; then
      echo "install.sh: skipped (not a system daemon, no log service): $name"
      continue
    fi
    mkdir -p "$ROOT/etc/sv/$name"
    cp -a "${svc_dir}run" "$ROOT/etc/sv/$name/run"
    chmod 0755 "$ROOT/etc/sv/$name/run"
    own "$ROOT/etc/sv/$name/run"
    record_d "$ROOT/etc/sv/$name"
    record_f "$ROOT/etc/sv/$name/run"
    mkdir -p "$ROOT/etc/sv/$name/log"
    cp -a "${svc_dir}log/run" "$ROOT/etc/sv/$name/log/run"
    chmod 0755 "$ROOT/etc/sv/$name/log/run"
    own "$ROOT/etc/sv/$name/log/run"
    record_d "$ROOT/etc/sv/$name/log"
    record_f "$ROOT/etc/sv/$name/log/run"
    mkdir -p "$ROOT/var/log/$name"
    record_d "$ROOT/var/log/$name"
    ln -sfn "/etc/sv/$name" "$ROOT/var/service/$name"
    record_f "$ROOT/var/service/$name"
    echo "install.sh: enabled runit service: $name"
    enabled=$((enabled + 1))
  done
  echo "install.sh: enabled $enabled runit service(s); check with: sv status /var/service/cros-*"
}

# Recorded last among the files, so the reverse-order uninstall
# removes it first and the /usr/share/cros dir prunes cleanly.
# (Unlinking the running copy later is safe: the open file description
# survives the unlink.)
mkdir -p "$ROOT/usr/share/cros"
cp -a ./uninstall.sh "$ROOT/usr/share/cros/uninstall.sh"
chmod 0755 "$ROOT/usr/share/cros/uninstall.sh"
own "$ROOT/usr/share/cros/uninstall.sh"
record_f "$ROOT/usr/share/cros/uninstall.sh"

# Extracting the tarball as a user drops the sandbox setuid bit (tar
# refuses setuid for non-root), so restore it explicitly when root.
if [ "$IS_ROOT" -eq 1 ] && [ -f "$ROOT/usr/lib/cros-shell/chrome_sandbox" ]; then
  chmod 4755 "$ROOT/usr/lib/cros-shell/chrome_sandbox"
fi

# Commit the file install before touching services: if enablement
# fails, the manifest still describes exactly what is on disk.
mv -f "$TMP_MANIFEST" "$MANIFEST"
MANIFEST_LIVE="$MANIFEST"
if [ "$ENABLE_SERVICES" -eq 1 ]; then
  enable_services
fi
# No update-desktop-database: mimeinfo.cache is an optional cache (DMs
# and launchers scan the dirs directly), and refreshing it here would
# create or clobber a file the manifest does not own.
echo "install.sh: installed $VERSION_STR ($n_files files, $n_dirs dirs); manifest: $MANIFEST"
