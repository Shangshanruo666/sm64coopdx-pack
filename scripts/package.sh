#!/usr/bin/env bash
# 打包驱动：调用本仓库 packaging/ 下集成的打包实现（来自 Toad114514/sm64iquedx 的
# tools/package.sh 与 platform/*，已按本仓库命名习惯调整并提交在仓库内）。
#
# 用法: bash scripts/package.sh <linux|steamos|windows|macos-arm|macos-intel|android>
#
# 产物会被复制到 sm64coopdx/<outputDir>/bundle/，并统一改成
#   "<packId> <packVersion>[ 平台标签].<后缀>"
# 命名；collect-bundle / publish-release 直接收集该目录。
#
# 所有打包参数读取 config/build-config.json 的 packaging 段。
set -euo pipefail

PLATFORM="${1:?用法: package.sh <linux|steamos|windows|macos-arm|macos-intel|android>}"
CFG=config/build-config.json
REPO_ROOT="$(pwd)"
PACKAGING_DIR="$REPO_ROOT/packaging"
[ -f "$CFG" ] || { echo "::error::缺少 $CFG"; exit 1; }
[ -f "$PACKAGING_DIR/package.sh" ] || { echo "::error::缺少 packaging/package.sh"; exit 1; }
[ -d sm64coopdx ] || { echo "::error::缺少 sm64coopdx 源码树（先 Clone 上游）"; exit 1; }

cfg_get() {
  python3 - "$CFG" "$1" <<'PY' | tr -d '\r'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
cur = d
for k in sys.argv[2].split("."):
    if not isinstance(cur, dict) or k not in cur:
        cur = None
        break
    cur = cur[k]
if cur is None:
    print("")
elif isinstance(cur, bool):
    print("true" if cur else "false")
else:
    print(cur)
PY
}

PACK_ID="$(cfg_get packaging.packId)"
PACK_VERSION="$(cfg_get packaging.packVersion)"
OUTPUT_REL="$(cfg_get packaging.outputDir)"
[ -n "$PACK_ID" ] && [ -n "$PACK_VERSION" ] && [ -n "$OUTPUT_REL" ] || {
  echo "::error::build-config.json 缺少 packaging.packId/packVersion/outputDir"
  exit 1
}

FORMAT_KEY=""
LABEL=""
case "$PLATFORM" in
  linux)       FORMAT_KEY=linux;   LABEL=Linux ;;
  steamos)     FORMAT_KEY=steamos; LABEL=SteamOS ;;
  windows)     FORMAT_KEY=windows; LABEL=Windows ;;
  macos-arm)   FORMAT_KEY=macos;   LABEL=macOS-ARM ;;
  macos-intel) FORMAT_KEY=macos;   LABEL=macOS-Intel ;;
  android)     FORMAT_KEY=;        LABEL=Android ;;
  *) echo "::error::未知平台: $PLATFORM"; exit 1 ;;
esac
FORMAT=all
[ -n "$FORMAT_KEY" ] && FORMAT="$(cfg_get "packaging.formats.$FORMAT_KEY")"
[ -n "$FORMAT" ] || FORMAT=all
if [ "$PLATFORM" != android ]; then
  case "$FORMAT" in
    all|auto|deb|rpm|arch|mac|setup|zip|no) ;;
    *) echo "::error::packaging.formats 值无效: $FORMAT"; exit 1 ;;
  esac
fi

ROOT_ABS="$(cd sm64coopdx && pwd)"
DIST_ABS="$ROOT_ABS/dist"
BUNDLE_DIR="$ROOT_ABS/$OUTPUT_REL/bundle"
mkdir -p "$BUNDLE_DIR"

# Windows Inno Setup 图标：使用上游源码树 res/icon.ico（iss 同目录引用）
if [ -f "$ROOT_ABS/res/icon.ico" ]; then
  cp -f "$ROOT_ABS/res/icon.ico" "$PACKAGING_DIR/platform/windows/icon.ico"
fi

copied=0
copy_first() {
  # copy_first <ROOT 下 glob> <目标文件名>
  local pat="$1" dest="$2" f
  for f in "$ROOT_ABS"/$pat; do
    [ -f "$f" ] || continue
    cp -f "$f" "$BUNDLE_DIR/$dest"
    echo "  -> $dest"
    copied=$((copied + 1))
    return 0
  done
  return 1
}

run_package() {
  ( cd "$ROOT_ABS" && IQDX_OUT_ROOT="$ROOT_ABS" \
      sh "$PACKAGING_DIR/package.sh" \
        --root "$ROOT_ABS" --dist "$DIST_ABS" --version "$PACK_VERSION" "$@" )
}

echo "== 打包: $PLATFORM (format=$FORMAT) =="

case "$PLATFORM" in
  linux|steamos)
    run_package -f "$FORMAT"
    copy_first '*.deb' "$PACK_ID $PACK_VERSION $LABEL.deb" || true
    copy_first '*.rpm' "$PACK_ID $PACK_VERSION $LABEL.rpm" || true
    for f in "$ROOT_ABS"/*.pkg.tar.*; do
      [ -f "$f" ] || continue
      cp -f "$f" "$BUNDLE_DIR/$PACK_ID $PACK_VERSION $LABEL.${f##*.}"
      echo "  -> $PACK_ID $PACK_VERSION $LABEL.${f##*.}"
      copied=$((copied + 1))
      break
    done
    copy_first '*-portable.zip' "$PACK_ID $PACK_VERSION $LABEL Portable.zip" || true
    ;;
  windows)
    run_package -f "$FORMAT"
    copy_first '*-setup.exe' "$PACK_ID $PACK_VERSION $LABEL.exe" || true
    copy_first '*-portable.zip' "$PACK_ID $PACK_VERSION $LABEL Portable.zip" || true
    ;;
  macos-arm|macos-intel)
    run_package -f "$FORMAT"
    # package.sh -f all 在 macOS 只出 dmg + .app zip；pkg 由 mkmac.sh --pkg 单独提供
    if command -v pkgbuild >/dev/null 2>&1; then
      ( cd "$ROOT_ABS" && IQDX_OUT_ROOT="$ROOT_ABS" \
          sh "$PACKAGING_DIR/platform/darwin/mkmac.sh" "$DIST_ABS" "$PACK_VERSION" --pkg )
    else
      echo "::warning::缺少 pkgbuild，跳过 .pkg"
    fi
    copy_first '*.dmg' "$PACK_ID $PACK_VERSION $LABEL.dmg" || true
    copy_first '*.pkg' "$PACK_ID $PACK_VERSION $LABEL.pkg" || true
    copy_first '*macos-*.zip' "$PACK_ID $PACK_VERSION $LABEL.zip" || true
    ;;
  android)
    # Gradle 产出的 apk 由 collect_apk 收进 dist（build-android 已签名并保留在输出目录）
    run_package --apk -f no
    for f in "$DIST_ABS"/*.apk; do
      [ -f "$f" ] || continue
      cp -f "$f" "$BUNDLE_DIR/$PACK_ID $PACK_VERSION $LABEL.apk"
      echo "  -> $PACK_ID $PACK_VERSION $LABEL.apk"
      copied=$((copied + 1))
      break
    done
    ;;
esac

if [ "$copied" -eq 0 ]; then
  echo "::error::打包没有产出任何可收集的产物（platform=$PLATFORM format=$FORMAT）"
  exit 1
fi
echo "== 打包完成: 收集到 $copied 个产物到 $OUTPUT_REL/bundle =="
ls -lh "$BUNDLE_DIR"
