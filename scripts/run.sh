#!/usr/bin/env bash
# 以 SERVER 模式启动 Web 版本（同源托管前端 + API）。
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if ! resolve_java 2>/dev/null; then
  echo "[zeqi_web] 未找到 JDK 21，获取项目内便携 JDK..."
  "$(dirname "${BASH_SOURCE[0]}")/fetch-jdk.sh"
  resolve_java
fi
resolve_node

if [[ ! -x "$REPO_ROOT/gradlew" && ! -f "$REPO_ROOT/gradlew" ]]; then
  echo "[zeqi_web] 尚未获取上游源码或构建产物，请先运行 scripts/build.sh" >&2
  exit 1
fi

BOOT_JAR="$(find_boot_jar)"
if [[ -z "$BOOT_JAR" ]]; then
  echo "[zeqi_web] 尚未构建，请先运行 scripts/build.sh" >&2
  exit 1
fi

if [[ ! -f "$ZEQI_DB_TEMPLATE" ]]; then
  echo "[zeqi_web] 缺少脱敏模板库：$ZEQI_DB_TEMPLATE" >&2
  echo "[zeqi_web] 请先运行 scripts/fetch-template-db.sh" >&2
  exit 1
fi

DRIVER_DIR="$REPO_ROOT/build/patchright-driver"
if [[ ! -f "$DRIVER_DIR/package/cli.js" ]]; then
  echo "[zeqi_web] 缺少 Patchright driver，正在补装..."
  (cd "$REPO_ROOT" && ./gradlew installPatchrightDriver)
fi

mkdir -p "$ZEQI_DATA_DIR"
DISPLAY_HOST="$SERVER_ADDRESS"
[[ "$DISPLAY_HOST" == "0.0.0.0" ]] && DISPLAY_HOST="127.0.0.1"

echo "[zeqi_web] 数据目录: $ZEQI_DATA_DIR"
echo "[zeqi_web] 监听地址: http://$SERVER_ADDRESS:$SERVER_PORT"
echo "[zeqi_web] 浏览器访问: http://$DISPLAY_HOST:$SERVER_PORT"
if [[ "$SERVER_ADDRESS" == "0.0.0.0" ]]; then
  echo "[zeqi_web] ⚠ 已绑定 0.0.0.0：该实例无内置登录鉴权，局域网内可直接访问个人求职数据。"
  echo "[zeqi_web]   建议只在内网/临时使用，或在前置反向代理上配置 Basic Auth / 访问控制。"
fi
echo "[zeqi_web] 按 Ctrl+C 停止（它会同时释放受控浏览器与 SQLite 连接）。"

exec "$JAVA_HOME/bin/java" \
  -Dfile.encoding=UTF-8 \
  -Dsun.stdout.encoding=UTF-8 \
  -Dsun.stderr.encoding=UTF-8 \
  -Dplaywright.cli.dir="$DRIVER_DIR" \
  -jar "$BOOT_JAR" \
  --spring.profiles.active=web \
  --spring.config.additional-location="file:$WEB_DIR/config/"
