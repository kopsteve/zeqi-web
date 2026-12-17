#!/usr/bin/env bash
# 下载便携 JDK 21（Eclipse Temurin）到 projects/zeqi_web/runtime/jdk，避免改动系统环境。
# 优先走国内镜像（默认清华 TUNA），失败再回退 Adoptium 的 GitHub Releases。
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

OS_NAME="$(uname -s)"
ARCH_NAME="$(uname -m)"

case "$OS_NAME" in
  Darwin) ASSET_OS="mac" ;;
  Linux)  ASSET_OS="linux" ;;
  *) echo "[zeqi_web] 暂不支持的系统：${OS_NAME}，请手动安装 JDK 21 并设置 JAVA_HOME。" >&2; exit 1 ;;
esac

case "$ARCH_NAME" in
  arm64|aarch64) ASSET_ARCH="aarch64" ;;
  x86_64|amd64)  ASSET_ARCH="x64" ;;
  *) echo "[zeqi_web] 暂不支持的架构：${ARCH_NAME}，请手动安装 JDK 21。" >&2; exit 1 ;;
esac

if [[ -x "$WEB_DIR/runtime/jdk/Contents/Home/bin/java" ]] \
   || [[ -x "$WEB_DIR/runtime/jdk/bin/java" ]]; then
  echo "[zeqi_web] 便携 JDK 已存在：$WEB_DIR/runtime/jdk"
  exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

MIRROR="${ZEQI_JDK_MIRROR:-https://mirrors.tuna.tsinghua.edu.cn/Adoptium}"
MIRROR_DIR="${MIRROR%/}/21/jdk/${ASSET_ARCH}/${ASSET_OS}"

echo "[zeqi_web] 查找 JDK 21（${ASSET_OS}/${ASSET_ARCH}）..."
ASSET="$(curl -fsSL --max-time 25 "$MIRROR_DIR/" 2>/dev/null \
  | grep -oE 'OpenJDK21U-jdk_[^"<]+\.tar\.gz' \
  | grep -E "_${ASSET_ARCH}_${ASSET_OS}_" \
  | grep -v -E 'debugimage|testimage' \
  | sort -u | tail -1 || true)"

downloaded=false
if [[ -n "$ASSET" ]]; then
  echo "[zeqi_web] 从镜像下载 $ASSET ..."
  if curl -fL --retry 2 --retry-delay 2 -o "$TMP_DIR/$ASSET" "$MIRROR_DIR/$ASSET"; then
    downloaded=true
  fi
fi

if [[ "$downloaded" != true ]]; then
  REPO="adoptium/temurin21-binaries"
  TAG="jdk-21.0.13.1+2"
  if command -v gh >/dev/null 2>&1; then
    TAG="$(gh release view -R "$REPO" --json tagName --jq '.tagName' 2>/dev/null || echo "$TAG")"
  fi
  VERSION="${TAG#jdk-}"
  VERSION="${VERSION//+/_}"
  ASSET="OpenJDK21U-jdk_${ASSET_ARCH}_${ASSET_OS}_hotspot_${VERSION}.tar.gz"
  echo "[zeqi_web] 镜像不可用，回退 GitHub 下载 $ASSET ..."
  if command -v gh >/dev/null 2>&1; then
    gh release download "$TAG" -R "$REPO" -p "$ASSET" -D "$TMP_DIR" --clobber
  else
    curl -fL --retry 3 --retry-delay 2 -o "$TMP_DIR/$ASSET" \
      "https://github.com/$REPO/releases/download/$TAG/$ASSET"
  fi
fi

tar -xzf "$TMP_DIR/$ASSET" -C "$TMP_DIR"
SRC_DIR="$(find "$TMP_DIR" -maxdepth 1 -type d -name 'jdk-*' | head -1)"
if [[ -z "$SRC_DIR" ]]; then
  echo "[zeqi_web] JDK 解压失败：未找到 jdk-* 目录。" >&2
  exit 1
fi

mkdir -p "$WEB_DIR/runtime"
rm -rf "$WEB_DIR/runtime/jdk"
mv "$SRC_DIR" "$WEB_DIR/runtime/jdk"
echo "[zeqi_web] 便携 JDK 已就绪：$WEB_DIR/runtime/jdk"
