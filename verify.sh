#!/usr/bin/env bash
# verify.sh — 对比当前环境与快照, 找出差异
set -euo pipefail
cd "$(dirname "$0")"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

ok=0; miss=0; extra=0

check_cmd() {
  if command -v "$1" &>/dev/null; then
    printf "${GREEN}✓${NC} %-20s %s\n" "$1" "$(${1} --version 2>/dev/null | head -1)"
  else
    printf "${RED}✗${NC} %-20s 未安装\n" "$1"
    ((miss++)) || true
  fi
}

check_file() {
  local name="$1" file="$2" cmd="$3"
  if [[ ! -f "$file" ]]; then
    printf "${YELLOW}⚠${NC} %-20s 快照不存在\n" "$name"
    return
  fi
  local snap_count current_count
  snap_count=$(wc -l < "$file")
  current_count=$(eval "$cmd" 2>/dev/null | wc -l)
  local diff=$((current_count - snap_count))
  if [[ $diff -eq 0 ]]; then
    printf "${GREEN}✓${NC} %-20s %d 包 (一致)\n" "$name" "$snap_count"
  elif [[ $diff -gt 0 ]]; then
    printf "${YELLOW}+${NC} %-20s 快照 %d → 当前 %d (+%d)\n" "$name" "$snap_count" "$current_count" "$diff"
    ((extra++)) || true
  else
    printf "${RED}-${NC} %-20s 快照 %d → 当前 %d (%d 缺失)\n" "$name" "$snap_count" "$current_count" "$diff"
    ((miss++)) || true
  fi
}

echo "━━━ 核心工具 ━━━"
for cmd in nix home-manager git zsh tmux neovim node go rustc python3 bun pnpm deno; do
  check_cmd "$cmd"
done

echo ""
echo "━━━ 包管理器快照对比 ━━━"
check_file "apt-manual"  snapshots/apt-manual.txt  "apt-mark showmanual"
check_file "brew-formula" snapshots/brew-formula.txt "brew list --formula"
check_file "pip"         snapshots/pip-freeze.txt  "pip freeze"
check_file "pipx"        snapshots/pipx.txt        "pipx list --short"
check_file "npm-g"       snapshots/npm-global.txt  "ls ~/.openagents/nodejs/lib/node_modules/"
check_file "cargo"       snapshots/cargo.txt       "cargo install --list | grep '^[a-zA-Z]'"
check_file "bun"         snapshots/bun.txt         "bun pm ls -g | grep -E '^[├└]'"
check_file "pnpm"        snapshots/pnpm.txt        "ls \$PNPM_HOME/ | grep -v -E '^(bin|store|global|pnpm|pnpx)\$'"
check_file "go"          snapshots/go.txt          "ls \$(go env GOPATH)/bin/"
check_file "conda-envs"  snapshots/conda-envs.txt  "conda env list | awk 'NR>2 && \$1!=\"\" && \$1!=\"#\"'"
check_file "mamba-envs"  snapshots/mamba-envs.txt  "ls ~/.local/share/mamba/envs/"
check_file "snap"        snapshots/snap.txt        "snap list | awk 'NR>1 {print \$1}'"
check_file "gem"         snapshots/gem.txt         "gem list --local | awk '{print \$1}'"
check_file "nvm"         snapshots/nvm-versions.txt ". \$NVM_DIR/nvm.sh 2>/dev/null; nvm ls | grep -oP 'v[\\d.]+'"
check_file "mise"        snapshots/mise.txt        "mise list 2>/dev/null | awk 'NR>1'"
check_file "uv-tool"     snapshots/uv-tool.txt     "uv tool list 2>/dev/null | grep -v '^-'"
check_file "duckdb"      snapshots/duckdb.txt      "ls ~/.duckdb/cli/"
check_file "uv-python"   snapshots/uv-python.txt   "uv python list --only-installed 2>/dev/null"
check_file "standalone"  snapshots/standalone-bin.txt "comm -23 <(ls ~/.local/bin/) <(cat <(pipx list 2>/dev/null | grep '^\\s*-' | awk '{print \$2}') <(uv tool list 2>/dev/null | grep '^\\s*-' | awk '{print \$2}') | sort -u)"

echo ""
if [[ $miss -eq 0 && $extra -eq 0 ]]; then
  echo -e "${GREEN}━━━ 环境与快照完全一致 ━━━${NC}"
else
  echo -e "${YELLOW}━━━ 差异: ${miss} 缺失, ${extra} 多出 ━━━${NC}"
fi
