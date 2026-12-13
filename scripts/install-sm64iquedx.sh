#!/usr/bin/env bash
# 安装 sm64iquedx 模块到已克隆的上游源码树。
#
# 用法: bash scripts/install-sm64iquedx.sh <源码树目录> [1=Android]
#
# 环境变量（由 workflow 传入）:
#   SM64IQUEDX_SOURCE  原版 | Shangshanruo port
#   SM64IQUEDX_URL     模块仓库地址（https://github.com/<owner>/<repo>[.git]）
#   SM64IQUEDX_REF     模块分支/标签
#   IS_CHINESE         true = 汉化上游，false = 原版上游
#   USE_DJUI_MODERN    true = 目标树已装 djui_modern
#
# 两种模块的安装器接口不同，必须分别调用:
#   原版 (Toad114514): 仓库根 install.sh，支持 --dir/--no-build/--no-deps/-y/-a/-c/-o/-d
#                       （不支持管道；需要仓库内的 tools/patch.sh 与 patches）
#   Shangshanruo port: 支持管道 `curl ... | bash -s <分支> [--android] [--djui_modern]`
set -euo pipefail

TREE_DIR="${1:?用法: install-sm64iquedx.sh <源码树目录> [1=Android]}"
ANDROID="${2:-0}"

SOURCE="${SM64IQUEDX_SOURCE:-原版}"
URL="${SM64IQUEDX_URL:?缺少 SM64IQUEDX_URL}"
REF="${SM64IQUEDX_REF:-main}"
CHINESE="${IS_CHINESE:-true}"
DJUI="${USE_DJUI_MODERN:-true}"

if [ "$SOURCE" = '不安装' ]; then
  echo "sm64iquedx: 选择不安装，跳过"
  exit 0
fi

TREE_ABS="$(cd "$TREE_DIR" && pwd)"

if [ "$SOURCE" = '原版' ]; then
  # 原版安装器要在模块仓库根目录运行（依赖 tools/patch.sh、patches/），只能先克隆。
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  module_dir="$tmp/sm64iquedx"
  if ! git clone --quiet --depth 1 --branch "$REF" "$URL" "$module_dir" 2>/dev/null; then
    git clone --quiet --depth 1 "$URL" "$module_dir"
    git -C "$module_dir" fetch --quiet --depth 1 origin "$REF"
    git -C "$module_dir" checkout --quiet FETCH_HEAD
  fi

  args=(--dir "$TREE_ABS" --no-build --no-deps -y)
  if [ "$CHINESE" = 'true' ]; then args+=(-c); else args+=(-o); fi
  if [ "$ANDROID" = '1' ]; then args+=(-a); fi
  if [ "$DJUI" = 'true' ]; then args+=(-d); fi

  ( cd "$module_dir" && sh install.sh "${args[@]}" )
  exit 0
fi

# Shangshanruo port：管道模式，位置参数是模块分支。
case "$URL" in
  *raw.githubusercontent.com/*) install_url="$URL" ;;
  *) install_url="${URL%.git}/raw/refs/heads/$REF/install.sh" ;;
esac

iq_extra=()
[ "$ANDROID" = '1' ] && iq_extra+=(--android)
[ "$DJUI" = 'true' ] && iq_extra+=(--djui_modern)

curl -LSs "$install_url" | bash -s "$REF" "${iq_extra[@]}"
