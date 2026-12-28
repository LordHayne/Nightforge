#!/bin/bash
# Runs the Swift test series at once, as the CI does:
#   scripts/run-tests.sh                  every tests/*Test, as many at a time as the Mac has cores
#   scripts/run-tests.sh -P 2             two at a time
#   scripts/run-tests.sh VDFTest EpicTest only these
#   scripts/run-tests.sh --changed [ref]  only those a change since ref (origin/main) touches: a quick look, a merge wants them all
#
# The app is compiled once up front and each series then builds only its own files (scripts/testbuild/swiftc);
# NIGHTFORGE_TEST_FULL_BUILDS=1 has every series compile all of it again, as swiftc alone would.
#
# Each series writes to a log of its own in build/test-logs (or NIGHTFORGE_TEST_LOGS), and its exit code is kept beside its name
# right after it ends, so one that doesn't even build counts as failed. The logs of failed series are
# printed at the end; on GitHub every log is, each in a group of its own. Any failure: exit code 1.
# tests/CatalogProbe isn't a series: it only prints what it finds in a real Steam install.
set -euo pipefail
cd "$(dirname "$0")/.."

# One series, called by xargs below: its log, its exit code, and always 0 back, so xargs runs the rest.
if [ "${1:-}" = "--one" ]; then
  name="$(basename "$3")"
  start=$SECONDS
  rc=0
  bash "$3/run.sh" > "$2/$name.log" 2>&1 || rc=$?
  echo "$rc" > "$2/$name.rc"
  if [ "$rc" = 0 ]; then
    echo "✓ $name ($((SECONDS - start)) s)"
  else
    echo "✗ $name: exit $rc ($((SECONDS - start)) s)"
  fi
  exit 0
fi

JOBS="$(sysctl -n hw.ncpu)"
SERIES=()
CHANGED=""
BASE="origin/main"
while [ $# -gt 0 ]; do
  case "$1" in
    -P) JOBS="$2"; shift 2 ;;
    --changed)
      CHANGED=1
      shift
      if [ $# -gt 0 ] && git rev-parse -q --verify "$1^{commit}" > /dev/null; then BASE="$1"; shift; fi
      ;;
    /*|tests/*) SERIES+=("${1%/}"); shift ;;
    *) SERIES+=("tests/${1%/}"); shift ;;
  esac
done
if [ -n "$CHANGED" ]; then
  # In a step of its own: a failure inside < <(…) goes unseen, and "nothing is touched" would be said of a script that broke.
  affected="$(scripts/testbuild/affected.py "$BASE")" || { echo "✗ scripts/testbuild/affected.py failed: run the series you need by name" >&2; exit 1; }
  while IFS= read -r dir; do [ -z "$dir" ] || SERIES+=("$dir"); done <<< "$affected"
  if [ ${#SERIES[@]} -eq 0 ]; then
    echo "✓ No test series is touched by the changes since $BASE"
    exit 0
  fi
  echo "▸ Only what the changes since $BASE touch; before a merge, run them all"
elif [ ${#SERIES[@]} -eq 0 ]; then
  for dir in tests/*Test; do SERIES+=("$dir"); done
fi
LOGS="${NIGHTFORGE_TEST_LOGS:-build/test-logs}"
# Another run in this folder still writes its logs there: this one takes a place of its own (on 24.12.2026 two of them wiped
# each other's exit codes, 17 passed series counted as failed and a failed one went missing).
if pid="$(cat "$LOGS/.running" 2>/dev/null)" && [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
  LOGS="$LOGS-$$"
  echo "▸ Another run is under way here: the logs of this one go to $LOGS"
fi
rm -rf "$LOGS" && mkdir -p "$LOGS"
echo $$ > "$LOGS/.running"

# Only when a chosen series builds the whole app: a handful of small ones have nothing to share.
# shellcheck source=testbuild/compile-once.sh
. scripts/testbuild/compile-once.sh
if grep -qs 'Sources/Nightforge/\*\.swift' "${SERIES[@]/%//run.sh}"; then
  compile_app_once "$JOBS"
fi

echo "▸ Running ${#SERIES[@]} test series, $JOBS at a time …"
# A series xargs couldn't start has no exit code below, so it counts as failed there.
printf '%s\n' "${SERIES[@]}" | xargs -P "$JOBS" -n 1 "$PWD/scripts/run-tests.sh" --one "$LOGS" || true

FAILED=()
for dir in "${SERIES[@]}"; do
  name="$(basename "$dir")"
  # No exit code: the series never finished.
  rc="$(cat "$LOGS/$name.rc" 2>/dev/null || echo "none")"
  if [ -n "${GITHUB_ACTIONS:-}" ]; then
    echo "::group::$name (exit $rc)"
    cat "$LOGS/$name.log" 2>/dev/null || true
    echo "::endgroup::"
  fi
  [ "$rc" = 0 ] || FAILED+=("$name")
done
if [ ${#FAILED[@]} -gt 0 ]; then
  for name in "${FAILED[@]}"; do
    rc="$(cat "$LOGS/$name.rc" 2>/dev/null || echo "none")"
    [ -z "${GITHUB_ACTIONS:-}" ] || echo "::error title=$name failed::exit $rc, its log follows"
    echo "──── $name: exit $rc ────"
    cat "$LOGS/$name.log" 2>/dev/null || true
  done
  echo "✗ ${#FAILED[@]} of ${#SERIES[@]} series failed: ${FAILED[*]} (logs in $LOGS)" >&2
  exit 1
fi
# A check that needs what this Mac lacks (an engine, mingw, Rosetta) says so in its log: said here, or it looks like a pass.
SKIPPED="$(grep -lE '^– .*skipped' "$LOGS"/*.log 2>/dev/null | xargs -n 1 basename 2>/dev/null | sed 's/\.log$//' | sort | paste -sd ' ' - || true)"
[ -z "$SKIPPED" ] || echo "– Not everything was checked on this Mac, parts were skipped in: $SKIPPED"
echo "✓ All ${#SERIES[@]} series passed (logs in $LOGS)"
