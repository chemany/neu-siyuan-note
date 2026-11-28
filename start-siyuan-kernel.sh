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
#
# REQUIRED ENVIRONMENT
#   SIYUAN_JWT_SECRET  Must be supplied externally. It is intentionally NOT
#     hardcoded here because this file lives in a public repository.
#
#   本机存放位置（不在仓库内，迁移机器时必须一并带走）：
#       ~/.siyuan-env.sh    chmod 600，内容形如
#           export SIYUAN_JWT_SECRET="<value>"
#
#   启动/重启内核的正确方式：
#       source ~/.siyuan-env.sh
#       HOME=/home/jason PM2_HOME=/home/jason/.pm2 \
#         pm2 restart siyuan-kernel --update-env
#
#   --update-env 不可省略，否则 pm2 不会把当前 shell 的变量传给进程。
#   注意：该 secret 必须与 unified-settings-service 使用的完全一致，
#   否则统一登录签发的 token 无法被内核验证。
set -u

export SIYUAN_WEB_MODE="${SIYUAN_WEB_MODE:-true}"
export SIYUAN_WORKSPACE_PATH="${SIYUAN_WORKSPACE_PATH:-/root/code/MindOcean/user-data/notes}"
export SIYUAN_USER_DATA_ROOT="${SIYUAN_USER_DATA_ROOT:-/root/code/MindOcean/user-data/notes}"
# JWT secret must be provided by the environment (pm2 ecosystem / shell profile).
# Never hardcode it here: this file is tracked in a public repository.
if [ -z "${SIYUAN_JWT_SECRET:-}" ]; then
    echo "[start-siyuan-kernel] ERROR: SIYUAN_JWT_SECRET is not set. Refusing to start." >&2
    echo "  Fix on this machine:" >&2
    echo "    source ~/.siyuan-env.sh" >&2
    echo "    HOME=/home/jason PM2_HOME=/home/jason/.pm2 pm2 restart siyuan-kernel --update-env" >&2
    echo "  (密钥文件 ~/.siyuan-env.sh 不在仓库内，迁移机器需一并复制；" >&2
    echo "   值必须与 unified-settings-service 的 SIYUAN_JWT_SECRET 一致)" >&2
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
