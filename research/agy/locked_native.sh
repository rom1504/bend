#!/usr/bin/env bash
# Memory-safe serialized + RAM-capped wrapper for native self-hosted compiler runs.
# Serializes heavy native builds on `/tmp/agy_native_build.lock` and caps virtual
# memory (`ulimit -v`, default 2 GiB) + wall time (`timeout`, default 120s) so
# runaway allocations fail fast with ENOMEM instead of triggering host OOM.
set -euo pipefail
VMEM_KB="${AGY_NATIVE_VMEM_KB:-2097152}"
TIMEOUT_S="${AGY_NATIVE_TIMEOUT:-120}"
ulimit -v "${VMEM_KB}"
exec flock /tmp/agy_native_build.lock timeout -k 10 "${TIMEOUT_S}" "$@"
