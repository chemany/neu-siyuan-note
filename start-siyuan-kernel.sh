#!/usr/bin/env bash
# start-siyuan-kernel.sh
#
# Guard against the user-data disk not being mounted yet when pm2 resurrects
# at boot. /root/code/MindOcean/user-data is a symlink to /mnt/hddbay1/... and
# that mount is declared "nofail" in /etc/fstab, so pm2 can start before it is
# ready. A dangling symlink then makes InitUserStore() fail (MkdirAll on the
# symlink -> "file exists"), leaving globalUserStore == nil and breaking every
# unified login with "user store not initialized".
#
# This wrapper waits for the path to resolve to a real directory before
# launching the kernel, and exits non-zero on timeout so pm2 retries.
set -u

export SIYUAN_WEB_MODE="${SIYUAN_WEB_MODE:-true}"
export SIYUAN_WORKSPACE_PATH="${SIYUAN_WORKSPACE_PATH:-/root/code/MindOcean/user-data/notes}"
export SIYUAN_USER_DATA_ROOT="${SIYUAN_USER_DATA_ROOT:-/root/code/MindOcean/user-data/notes}"
# JWT secret must be provided by the environment (pm2 ecosystem / shell profile).
# Never hardcode it here: this file is tracked in a public repository.
if [ -z "${SIYUAN_JWT_SECRET:-}" ]; then
    echo "[start-siyuan-kernel] ERROR: SIYUAN_JWT_SECRET is not set. Refusing to start." >&2
    echo "  Set it via pm2 ecosystem env or: export SIYUAN_JWT_SECRET=<value>" >&2
    exit 1
fi
export SIYUAN_JWT_SECRET
export SIYUAN_PORT="${SIYUAN_PORT:-6806}"
export SIYUAN_ACCESS_AUTH_CODE_BYPASS="${SIYUAN_ACCESS_AUTH_CODE_BYPASS:-true}"

USER_DATA_DIR="${SIYUAN_USER_DATA_CHECK:-/root/code/MindOcean/user-data}"
TIMEOUT_SECONDS="${SIYUAN_START_WAIT_SECONDS:-180}"

waited=0
while [ ! -d "$USER_DATA_DIR" ]; do
    if [ "$waited" -ge "$TIMEOUT_SECONDS" ]; then
        echo "[start-siyuan-kernel] ERROR: $USER_DATA_DIR not ready after ${TIMEOUT_SECONDS}s (disk not mounted). Exiting 1 so pm2 retries." >&2
        exit 1
    fi
    sleep 1
    waited=$((waited + 1))
done

echo "[start-siyuan-kernel] $USER_DATA_DIR ready after ${waited}s; launching kernel on port ${SIYUAN_PORT}"

cd /root/code/neu-siyuan-note/kernel || exit 1
exec /root/code/neu-siyuan-note/kernel/siyuan-kernel --mode=2 --port="${SIYUAN_PORT}" --wd=/root/code/neu-siyuan-note
