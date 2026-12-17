#!/usr/bin/env bash
# 从官方 Release 下载脱敏模板库 zeqi.db（首次启动用于初始化空数据库）。
# 只取 SQLite 模板，不会接触任何个人数据。
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

RELEASE="${ZEQI_RELEASE:-v1.1.8}"
GH_PROXY="${ZEQI_GH_PROXY:-https://ghfast.top}"
TARGET="$ZEQI_DB_TEMPLATE"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

if [[ -s "$TARGET" ]]; then
  echo "[zeqi_web] 模板库已存在：$TARGET"
  exit 0
fi
mkdir -p "$(dirname "$TARGET")"

download_asset() {
  local asset="$1"
  local url="https://github.com/banbanzhige/zeqi/releases/download/$RELEASE/$asset"
  echo "[zeqi_web] 下载 $asset ..."

  if curl -fL --retry 2 --retry-delay 2 --connect-timeout 15 \
      -o "$TMP_DIR/$asset" "${GH_PROXY%/}/$url"; then
    return 0
  fi
  if command -v gh >/dev/null 2>&1; then
    gh release download "$RELEASE" -R banbanzhige/zeqi -p "$asset" -D "$TMP_DIR" --clobber
    return 0
  fi
  curl -fL --retry 3 --retry-delay 2 -o "$TMP_DIR/$asset" "$url"
}

extract_template() {
  local zip="$1" entry
  entry="$(unzip -Z1 "$zip" 2>/dev/null | grep -E '(^|/)template/zeqi\.db$' | head -1 || true)"
  [[ -n "$entry" ]] || return 1
  unzip -p "$zip" "$entry" > "$TARGET.tmp"
  if file "$TARGET.tmp" | grep -q 'SQLite'; then
    mv "$TARGET.tmp" "$TARGET"
    return 0
  fi
  rm -f "$TARGET.tmp"
  return 1
}

# 先试体积较小的更新包；其中若不含模板库，再回退到完整便携包。
UPDATE_ASSET="zeqi-update-$RELEASE.zip"
if download_asset "$UPDATE_ASSET" && extract_template "$TMP_DIR/$UPDATE_ASSET"; then
  echo "[zeqi_web] 已提取模板库：$TARGET"
  exit 0
fi
rm -f "$TMP_DIR/$UPDATE_ASSET"

echo "[zeqi_web] 更新包中未找到模板库，回退下载完整便携包（约 330MB）..."
FULL_ASSET="ZeQi-Portable-Full-$RELEASE-win-x64.zip"
download_asset "$FULL_ASSET"
if extract_template "$TMP_DIR/$FULL_ASSET"; then
  echo "[zeqi_web] 已提取模板库：$TARGET"
  exit 0
fi

echo "[zeqi_web] 未能从 Release 中提取模板库，请检查版本号或手动放置 zeqi.db 到：$TARGET" >&2
exit 1
