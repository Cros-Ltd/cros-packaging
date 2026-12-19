#!/bin/sh
# uninstall.sh — remove everything install.sh installed. Idempotent.
#
# Usage: ./uninstall.sh
#
# Reads /var/lib/cros/manifest (written by install.sh) and removes
# every recorded file, symlink, and runit enablement, then prunes the
# recorded directories that are left empty. Pre-existing system
# directories are never removed (rmdir only takes empty ones). Run from
# the extracted tarball root, or as /usr/share/cros/uninstall.sh after
# installing. Missing manifest means nothing is installed: exit 0.
#
# DESTDIR (empty default) un-stages a DESTDIR install instead of /;
# root is required unless DESTDIR is set.
set -eu

for arg in "$@"; do
  case "$arg" in
    -h|--help) sed -n '2,/^#$/p' "$0" | sed 's/^# \?//'; exit 0 ;;
    *) echo "uninstall.sh: unknown option: $arg" >&2; exit 2 ;;
  esac
done

if [ "$(id -u)" -ne 0 ] && [ -z "${DESTDIR:-}" ]; then
  echo "uninstall.sh: run as root" >&2
  exit 1
fi

ROOT="${DESTDIR:-/}"
case "$ROOT" in /) ROOT="" ;; *) ROOT="${ROOT%/}" ;; esac
MANIFEST="$ROOT/var/lib/cros/manifest"
if [ ! -f "$MANIFEST" ]; then
  echo "uninstall.sh: $MANIFEST missing — nothing to uninstall"
  exit 0
fi

n_files=0
n_files=$(grep -c '^F ' "$MANIFEST" || true)
# Reverse the manifest without tac: files out before their parent dirs.
awk '{ lines[NR] = $0 } END { for (i = NR; i >= 1; i--) print lines[i] }' \
  "$MANIFEST" |
  while IFS= read -r line; do
    case "$line" in ''|\#*) continue ;; esac
    kind=${line%% *}
    path=${line#* }
    case "$path" in
      "$ROOT"/*) ;;
      *)
        echo "uninstall.sh: warning: outside root, skipped: $path" >&2
        continue
        ;;
    esac
    case "$kind" in
      F) rm -f -- "$path" ;;
      D) rmdir -- "$path" 2>/dev/null || true ;;
      *) echo "uninstall.sh: warning: bad manifest line: $line" >&2 ;;
    esac
  done

rm -f -- "$MANIFEST"
rmdir -- "$ROOT/var/lib/cros" 2>/dev/null || true
rmdir -- "$ROOT/var/lib" 2>/dev/null || true
rmdir -- "$ROOT/var" 2>/dev/null || true
# No update-desktop-database either (see install.sh): nothing outside
# the manifest is touched.
echo "uninstall.sh: removed $n_files installed file(s); empty Cros dirs pruned"
