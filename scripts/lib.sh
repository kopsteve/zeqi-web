#!/usr/bin/env bash
# ZeQi Web 部署层公共环境解析。
# 被 build.sh / run.sh / fetch-template-db.sh 复用，统一数据目录、端口与 JDK/Node 解析。
set -euo pipefail

WEB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 允许通过 .env 覆盖默认值；已 export 的变量优先。
if [[ -f "$WEB_DIR/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$WEB_DIR/.env"
  set +a
fi

# 上游 ZeQi 源码目录：默认放在本项目的 .zeqi-src/（由 ensure_source 自动克隆）。
export ZEQI_SRC_REPO="${ZEQI_SRC_REPO:-https://github.com/banbanzhige/zeqi.git}"
export ZEQI_SRC_DIR="${ZEQI_SRC_DIR:-$WEB_DIR/.zeqi-src}"
REPO_ROOT="$ZEQI_SRC_DIR"

# ---- Web 运行时默认值 -------------------------------------------------------
# 默认只监听回环地址，避免一个无鉴权的个人求职数据实例直接暴露到局域网。
# 确需局域网访问时把 SERVER_ADDRESS 改成 0.0.0.0，并务必配合反向代理加认证。
export SERVER_ADDRESS="${SERVER_ADDRESS:-127.0.0.1}"
export SERVER_PORT="${SERVER_PORT:-9527}"
export ZEQI_RUN_MODE="${ZEQI_RUN_MODE:-server}"
export ZEQI_DATA_DIR="${ZEQI_DATA_DIR:-$WEB_DIR/data}"
export ZEQI_DB_TEMPLATE="${ZEQI_DB_TEMPLATE:-$WEB_DIR/template/zeqi.db}"

# Web 形态关闭桌面壳专属能力
export ZEQI_AUTO_OPEN_UI="false"
export ZEQI_UPDATE_ENABLED="false"
export ZEQI_UPDATE_AUTO_CHECK="false"
export ZEQI_BROWSER_EAGER_INIT="false"

# ---- 工具链解析 -------------------------------------------------------------
resolve_java() {
  local candidates=() candidate

  # 项目内便携 JDK（scripts/fetch-jdk.sh 下载）优先级最高，保证不依赖系统环境。
  candidates+=("$WEB_DIR/runtime/jdk/Contents/Home")
  candidates+=("$WEB_DIR/runtime/jdk")

  [[ -n "${JAVA_HOME:-}" ]] && candidates+=("$JAVA_HOME")

  if [[ -x /usr/libexec/java_home ]]; then
    local mac_jdk
    mac_jdk="$(/usr/libexec/java_home -v 21 2>/dev/null || true)"
    [[ -n "$mac_jdk" ]] && candidates+=("$mac_jdk")
  fi

  if command -v brew >/dev/null 2>&1; then
    local brew_prefix
    brew_prefix="$(brew --prefix openjdk@21 2>/dev/null || true)"
    [[ -n "$brew_prefix" ]] && candidates+=("$brew_prefix/libexec/openjdk.jdk/Contents/Home")
    [[ -n "$brew_prefix" ]] && candidates+=("$brew_prefix")
  fi

  for candidate in "${candidates[@]}"; do
    [[ -x "$candidate/bin/java" ]] || continue
    if "$candidate/bin/java" -version 2>&1 | head -1 | grep -q 'version "21'; then
      export JAVA_HOME="$candidate"
      export PATH="$candidate/bin:$PATH"
      return 0
    fi
  done

  cat >&2 <<'EOF'
[zeqi_web] 未找到 JDK 21。请任选一种方式安装后重试：
  macOS : brew install openjdk@21
  Linux : 安装 OpenJDK 21，并 export JAVA_HOME=/path/to/jdk-21
  也可以把 JAVA_HOME 指向已有的 JDK 21。
EOF
  return 1
}

resolve_node() {
  if ! command -v node >/dev/null 2>&1; then
    echo "[zeqi_web] 未找到 Node.js，请安装 Node.js 20.9 及以上版本。" >&2
    return 1
  fi
  local major
  major="$(node -p 'process.versions.node.split(".")[0]')"
  if (( major < 20 )); then
    echo "[zeqi_web] Node.js 版本过低（当前 $(node -v)），需要 20.9 及以上。" >&2
    return 1
  fi
  export PLAYWRIGHT_NODEJS_PATH="$(command -v node)"
}

# 确保上游源码存在；缺失时从 GitHub 克隆到 ZEQI_SRC_DIR。
ensure_source() {
  if [[ -x "$REPO_ROOT/gradlew" || -f "$REPO_ROOT/gradlew" ]]; then
    return 0
  fi
  if [[ -e "$REPO_ROOT" && -n "$(ls -A "$REPO_ROOT" 2>/dev/null)" ]]; then
    echo "[zeqi_web] ZEQI_SRC_DIR 指向的目录非空但不含 Gradle 工程：$REPO_ROOT" >&2
    return 1
  fi
  command -v git >/dev/null 2>&1 || { echo "[zeqi_web] 未找到 git，无法获取上游源码。" >&2; return 1; }

  local ref="${ZEQI_SRC_REF:-}"
  local proxy="${ZEQI_GH_PROXY:-https://ghfast.top}"
  local url="${ZEQI_SRC_REPO}"
  local clone_urls=()
  [[ -n "$proxy" ]] && clone_urls+=("${proxy%/}/$url")
  clone_urls+=("$url")

  echo "[zeqi_web] 获取上游源码：$url -> $REPO_ROOT"
  mkdir -p "$(dirname "$REPO_ROOT")"
  local cu try
  for try in "${clone_urls[@]}"; do
    rm -rf "$REPO_ROOT"
    if [[ -n "$ref" ]]; then
      git clone --depth 1 --branch "$ref" "$try" "$REPO_ROOT" && return 0
    else
      git clone --depth 1 "$try" "$REPO_ROOT" && return 0
    fi
    echo "[zeqi_web] 克隆失败，尝试下一个地址..." >&2
  done
  echo "[zeqi_web] 无法克隆上游源码，请手动 clone 后设置 ZEQI_SRC_DIR。" >&2
  return 1
}

# 找到 Spring Boot 产出的可执行 jar（排除 -plain.jar）。
find_boot_jar() {
  local jar
  jar="$(find "$REPO_ROOT/build/libs" -maxdepth 1 -type f -name 'zeqi-*.jar' ! -name '*-plain.jar' 2>/dev/null | sort | head -1)"
  [[ -n "$jar" ]] && printf '%s\n' "$jar"
}
