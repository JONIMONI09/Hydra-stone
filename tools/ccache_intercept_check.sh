#!/usr/bin/env bash
# ccache_intercept_check.sh — prove, from a `ccache -s` stats file, that
# the compiler wrapper intercepted at least one compile AND that a hit
# occurred (R25: a caching mechanism that cannot be proven to intercept
# is decoration; a proof that cannot fail is worthless).
#
# Usage:
#   tools/ccache_intercept_check.sh <stats_file>
# Exit codes:
#   0 = interception proven (at least one hit in the stats)
#   1 = no hit (wrapper not in the compiler path, or caching disabled)
#   2 = usage/read error
#
# Version-tolerant (measured against the ccache source, 2026-12-04,
# https://github.com/ccache/ccache — core/statistics.cpp):
#   ccache 4.x prints a ratio table:
#       Cacheable calls: 2 / 2 (100.00%)
#         Hits:          1 / 2 (50.00%)
#           Direct:      1 / 1 (100.00%)
#   ccache 3.x printed "Hit rate: 50.00 %". Both shapes are accepted;
#   the 4.x "Hit rate" line does NOT exist (the original build-test
#   proof grepped for it and failed on every 4.x runner — CI run
#   47418109596, both build-test legs).
set -u
STATS="${1:?usage: ccache_intercept_check.sh <stats_file>}"
if [ ! -r "$STATS" ]; then
  echo "ccache_intercept_check: cannot read stats file: $STATS" >&2
  exit 2
fi
if grep -Eq '^[[:space:]]*Hits:[[:space:]]*[1-9]' "$STATS" \
   || grep -Eqi 'hit rate:?[[:space:]]*[1-9]' "$STATS"; then
  echo "ok: ccache intercepted a compile and at least one hit occurred"
  exit 0
fi
echo "ccache_intercept_check: FAIL - no hit in the stats (the cc/gcc" >&2
echo "wrapper is not in the compiler path, or caching is disabled)." >&2
echo "Stats file content:" >&2
head -n 20 "$STATS" >&2
exit 1
