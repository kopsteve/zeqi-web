#!/usr/bin/env bash
# 构建 Web 版本：安装前端依赖 -> 安装 Patchright driver -> 构建 Next.js 静态页 -> 打包 Spring Boot jar。
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if ! resolve_java 2>/dev/null; then
  echo "[zeqi_web] 未找到 JDK 21，获取项目内便携 JDK..."
  "$(dirname "${BASH_SOURCE[0]}")/fetch-jdk.sh"
  resolve_java
fi
resolve_node
ensure_source

# npm registry 镜像（installPatchrightDriver 会用 npm 安装 patchright-core）
export npm_config_registry="${npm_config_registry:-https://registry.npmmirror.com}"

if [[ ! -d "$REPO_ROOT/front/node_modules/next" ]]; then
  echo "[zeqi_web] 安装前端依赖（首次会下载，耗时数分钟）..."
  (
    cd "$REPO_ROOT/front"
    if command -v pnpm >/dev/null 2>&1; then
      pnpm install --frozen-lockfile --registry="$npm_config_registry" || pnpm install --registry="$npm_config_registry"
    else
      corepack enable >/dev/null 2>&1 || true
      corepack pnpm install --frozen-lockfile || corepack pnpm install
    fi
  )
fi

echo "[zeqi_web] 构建后端、前端静态产物与 Patchright driver..."
cd "$REPO_ROOT"
./gradlew installPatchrightDriver buildFrontend bootJar -PrebuildFrontend

echo
echo "[zeqi_web] 构建完成：$(find_boot_jar)"
echo "[zeqi_web] 下一步：scripts/fetch-template-db.sh（首次）然后 scripts/run.sh"
