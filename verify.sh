#!/usr/bin/env bash
# verify.sh — 对比当前环境与快照, 找出成员和版本差异
set -euo pipefail
cd "$(dirname "$0")"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

miss=0

echo "━━━ 加密环境变量自检 ━━"
if ! python3 -I _tools/env_restore.py --check; then
  echo -e "${RED}加密环境变量快照不可用${NC}" >&2
  exit 1
fi

check_cmd() {
  if command -v "$1" &>/dev/null; then
    printf "${GREEN}✓${NC} %-20s %s\n" "$1" "$(${1} --version 2>/dev/null | head -1 || true)"
  else
    printf "${RED}✗${NC} %-20s 未安装\n" "$1"
    miss=$((miss + 1))
  fi
}

echo "━━━ 核心工具 ━━━"
for cmd in nix home-manager git zsh tmux neovim node go rustc python3 bun pnpm deno; do
  check_cmd "$cmd"
done

echo ""
echo "━━━ 包管理器内容对账 ━━━"
set +e
python3 -I _tools/verify_env.py "$@"
verify_rc=$?
set -e

if [[ $miss -gt 0 ]]; then
  echo -e "${RED}核心工具缺失: $miss${NC}" >&2
  exit 1
fi
exit "$verify_rc"
