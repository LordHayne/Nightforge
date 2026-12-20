#!/bin/bash
# Test series that start Wine must not start it from Nightforge's own Components folder: a running Nightforge counts every
# process whose program file lies under ~/Library/Application Support/Nightforge as its own (Engine.own(in:under:)) and may end it.
# So the series run a copy of the installed engine in build/engine-cache, named after the engine version and the state of its
# wine binary. cp -Rc is an APFS clone: no space, hardly any time, and the same files at the same stand, so Rosetta keeps
# what it translated. The source is only read.
#   . scripts/engine-copy-lib.sh && nightforge_engine_copy
#   $NIGHTFORGE_ENGINE_COPY is the copy's Libraries/Wine/bin, empty if there is none; $NIGHTFORGE_ENGINE_COPY_WHY says why.
# Not printed: called as "$(…)" the reason would stay behind in the subshell.
NIGHTFORGE_ENGINE_SOURCE_ROOT="${NIGHTFORGE_ENGINE_SOURCE_ROOT:-$HOME/Library/Application Support/Nightforge/Components/winecx}"

nightforge_engine_copy() {
  NIGHTFORGE_ENGINE_COPY=""
  NIGHTFORGE_ENGINE_COPY_WHY=""
  local root cache src ver stamp name target tmp bad
  root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  cache="${NIGHTFORGE_ENGINE_CACHE:-$root/build/engine-cache}"
  src="$(ls -d "$NIGHTFORGE_ENGINE_SOURCE_ROOT"/*/ 2>/dev/null | sort -V | tail -1 || true)"
  src="${src%/}"
  if [ -z "$src" ] || [ ! -x "$src/Libraries/Wine/bin/wine" ]; then
    NIGHTFORGE_ENGINE_COPY_WHY="no installed winecx engine"
    return 0
  fi
  ver="$(basename "$src")"
  stamp="$(stat -f '%m-%z' "$src/Libraries/Wine/bin/wine64-preloader" 2>/dev/null || stat -f '%m-%z' "$src/Libraries/Wine/bin/wineserver")"
  name="winecx-$ver-$stamp"
  target="$cache/$name"
  if [ ! -x "$target/Libraries/Wine/bin/wine" ] || [ ! -e "$target/.complete" ]; then
    mkdir -p "$cache"
    # a copy of its own name per run, renamed only when whole: an aborted run leaves nothing a later one could take
    tmp="$cache/.partial-$name-$$"
    rm -rf "$tmp"
    if ! cp -Rc "$src" "$tmp" 2>/dev/null; then
      rm -rf "$tmp"
      # not the same volume: an ordinary copy would take 1.3 GB and minutes each time, the series says so and skips
      NIGHTFORGE_ENGINE_COPY_WHY="the build folder is not on the engine's APFS volume (cp -c failed)"
      return 0
    fi
    # symlinks: relative ones stay valid; one that pointed back into Nightforge's folder would defeat the copy
    bad="$(find "$tmp" -type l -exec readlink {} \; | grep -F "/Application Support/Nightforge" | head -1 || true)"
    if [ -n "$bad" ]; then
      rm -rf "$tmp"
      NIGHTFORGE_ENGINE_COPY_WHY="the engine has a link back into Nightforge's folder ($bad)"
      return 0
    fi
    if [ -x "$target/Libraries/Wine/bin/wine" ] && [ -e "$target/.complete" ]; then
      # a second run in this worktree was faster: its copy may already be in use, so the target stays and only our own goes
      rm -rf "$tmp"
    else
      touch "$tmp/.complete"
      rm -rf "$target"
      mv "$tmp" "$target"
    fi
  fi
  # older versions and stands, and leftovers of aborted runs, in the cache's own folder only: a partial copy only
  # when the run named in it (the number at its end) is gone, an older engine only when no process runs from it
  local old pid running
  running="$(ps -axo command= 2>/dev/null || true)"
  for old in "$cache"/winecx-* "$cache"/.partial-*; do
    [ -e "$old" ] || continue
    [ "$old" = "$target" ] && continue
    case "$old" in "$cache"/*) ;; *) continue ;; esac
    case "$(basename "$old")" in
      .partial-*)
        pid="${old##*-}"
        case "$pid" in ''|*[!0-9]*) ;; *) kill -0 "$pid" 2>/dev/null && continue ;; esac
        ;;
      *)
        printf '%s\n' "$running" | grep -qF -- "$old/" && continue
        ;;
    esac
    rm -rf "$old"
  done
  # shellcheck disable=SC2034
  NIGHTFORGE_ENGINE_COPY="$target/Libraries/Wine/bin"
}
