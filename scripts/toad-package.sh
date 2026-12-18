#!/usr/bin/env bash
# 默认打包方式：调用 Toad114514/sm64iquedx 的 tools/package.sh 与 platform/* 实现。
#
# 用法: bash scripts/toad-package.sh <linux|steamos|windows|macos-arm|macos-intel|android>
#
# 产物会被复制到 sm64coopdx/<outputDir>/bundle/，并统一改成
#   "<packId> <packVersion>[ 平台标签].<后缀>"
# 命名；collect-bundle / publish-release 直接收集该目录。
#
# 打包脚本每次从 Toad 模块仓库浅克隆（版本/地址可用 TOAD_PACKAGING_URL、
# TOAD_PACKAGING_REF 覆盖），再用 scripts/brand-toad.py 套用 config/build-config.json
# 的 toad.branding 名称。
set -euo pipefail

PLATFORM="${1:?用法: toad-package.sh <linux|steamos|windows|macos-arm|macos-intel|android>}"
CFG=config/build-config.json
[ -f "$CFG" ] || { echo "::error::缺少 $CFG"; exit 1; }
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

PACK_ID="$(cfg_get velopack.packId)"
PACK_VERSION="$(cfg_get velopack.packVersion)"
OUTPUT_REL="$(cfg_get velopack.outputDir)"
[ -n "$PACK_ID" ] && [ -n "$PACK_VERSION" ] && [ -n "$OUTPUT_REL" ] || {
  echo "::error::build-config.json 缺少 packId/packVersion/outputDir"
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
  android)     FORMAT_KEY=;        LABEL= ;;
  *) echo "::error::未知平台: $PLATFORM"; exit 1 ;;
esac
FORMAT=all
[ -n "$FORMAT_KEY" ] && FORMAT="$(cfg_get "toad.formats.$FORMAT_KEY")"
[ -n "$FORMAT" ] || FORMAT=all
if [ "$PLATFORM" != android ]; then
  case "$FORMAT" in
    all|auto|deb|rpm|arch|mac|setup|zip|no) ;;
    *) echo "::error::toad.formats 值无效: $FORMAT"; exit 1 ;;
  esac
fi

ROOT_ABS="$(cd sm64coopdx && pwd)"
DIST_ABS="$ROOT_ABS/dist"
BUNDLE_DIR="$ROOT_ABS/$OUTPUT_REL/bundle"
mkdir -p "$BUNDLE_DIR"

TOAD_URL="${TOAD_PACKAGING_URL:-https://github.com/Toad114514/sm64iquedx.git}"
TOAD_REF="${TOAD_PACKAGING_REF:-main}"
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
MODULE="$TMP/sm64iquedx"
if ! git clone --quiet --depth 1 --branch "$TOAD_REF" "$TOAD_URL" "$MODULE" 2>/dev/null; then
  git clone --quiet --depth 1 "$TOAD_URL" "$MODULE"
  git -C "$MODULE" fetch --quiet --depth 1 origin "$TOAD_REF"
  git -C "$MODULE" checkout --quiet FETCH_HEAD
fi

python3 scripts/brand-toad.py "$MODULE" "$CFG" "$ROOT_ABS"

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
      sh "$MODULE/tools/package.sh" \
        --root "$ROOT_ABS" --dist "$DIST_ABS" --version "$PACK_VERSION" "$@" )
}

echo "== Toad 打包: $PLATFORM (format=$FORMAT) =="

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
    copy_first '*-setup.exe' "$PACK_ID $PACK_VERSION.exe" || true
    copy_first '*-portable.zip' "$PACK_ID $PACK_VERSION $LABEL Portable.zip" || true
    ;;
  macos-arm|macos-intel)
    run_package -f "$FORMAT"
    # Toad 的 package.sh -f all 在 macOS 只出 dmg + .app zip；pkg 由其 mkmac.sh --pkg 单独提供
    if command -v pkgbuild >/dev/null 2>&1; then
      ( cd "$ROOT_ABS" && IQDX_OUT_ROOT="$ROOT_ABS" \
          sh "$MODULE/platform/darwin/mkmac.sh" "$DIST_ABS" "$PACK_VERSION" --pkg )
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
      cp -f "$f" "$BUNDLE_DIR/$PACK_ID $PACK_VERSION.apk"
      echo "  -> $PACK_ID $PACK_VERSION.apk"
      copied=$((copied + 1))
      break
    done
    ;;
esac

if [ "$copied" -eq 0 ]; then
  echo "::error::Toad 打包没有产出任何可收集的产物（platform=$PLATFORM format=$FORMAT）"
  exit 1
fi
echo "== Toad 打包完成: 收集到 $copied 个产物到 $OUTPUT_REL/bundle =="
ls -lh "$BUNDLE_DIR"
