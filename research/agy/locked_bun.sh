#!/usr/bin/env bash
# Memory-safe serialized + time-bounded wrapper for `bun bend2/main.ts`.
# Serializes Bun (~11 GiB peak) on `/tmp/agy_bun_build.lock` so two Bun builds
# never stack to 22 GiB, while letting lightweight Node (1.5G) & native (2G) run.
set -euo pipefail
TIMEOUT_S="${AGY_BUN_TIMEOUT:-180}"
exec flock /tmp/agy_bun_build.lock timeout -k 10 "${TIMEOUT_S}" /home/ai/bend2_agy/selfhost/.assets/bin/bun /home/ai/bend2_agy/bend2/main.ts "$@"
