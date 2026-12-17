#!/usr/bin/env bash
# 桌面快捷启动入口：启动 Web 服务，等待就绪后自动打开浏览器。
# 若服务已在运行，则直接打开页面。关闭终端或 Ctrl+C 即停止服务。
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DISPLAY_HOST="$SERVER_ADDRESS"
[[ "$DISPLAY_HOST" == "0.0.0.0" ]] && DISPLAY_HOST="127.0.0.1"
URL="http://$DISPLAY_HOST:$SERVER_PORT"

open_url() {
  [[ "${ZEQI_NO_OPEN:-0}" == "1" ]] && return 0
  case "$(uname -s)" in
    Darwin) open "$URL" >/dev/null 2>&1 || true ;;
    Linux)  xdg-open "$URL" >/dev/null 2>&1 || true ;;
  esac
}

health_ok() {
  curl -fsS --max-time 2 "$URL/api/health" >/dev/null 2>&1
}

if health_ok; then
  echo "[zeqi_web] 服务已在运行：$URL"
  open_url
  exit 0
fi

echo "[zeqi_web] 正在启动择栖 Web ..."
"$WEB_DIR/scripts/run.sh" &
SERVER_PID=$!

cleanup() {
  if kill -0 "$SERVER_PID" >/dev/null 2>&1; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
}
trap cleanup INT TERM

ready=false
for _ in $(seq 1 90); do
  if health_ok; then
    ready=true
    break
  fi
  if ! kill -0 "$SERVER_PID" >/dev/null 2>&1; then
    echo "[zeqi_web] 启动失败，请查看上方错误日志。" >&2
    wait "$SERVER_PID" || true
    exit 1
  fi
  sleep 1
done

if [[ "$ready" != true ]]; then
  echo "[zeqi_web] 等待服务就绪超时（90 秒），请查看上方日志。" >&2
else
  echo "[zeqi_web] 已就绪：$URL"
  open_url
fi

# 保持前台运行；Ctrl+C 会触发上面的 cleanup 优雅停止。
wait "$SERVER_PID"
