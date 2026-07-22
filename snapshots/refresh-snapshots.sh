#!/usr/bin/env bash
# refresh-snapshots.sh — 重新抓取所有包管理器状态, 更新 snapshots/ 目录
#
# 用法:  bun run snapshots/refresh-snapshots.sh   (或 bash 直接跑)
# 输出:  nix-config/snapshots/*.txt
#
# 注: conda YAML 全量导出 (133 env) 较慢, 默认跳过。加 --conda-yaml 启用。

set -euo pipefail
cd "$(dirname "$0")"

echo "==> apt manual"
apt-mark showmanual 2>/dev/null | sort -u > apt-manual.txt || true

echo "==> brew"
if command -v brew >/dev/null 2>&1; then
  brew list --formula > brew-formula.txt
  brew list --cask    > brew-cask.txt
else
  echo "    brew 未安装, 跳过"
fi

echo "==> pip"
pip freeze           > pip-freeze.txt 2>/dev/null || true
pip list --format=freeze 2>/dev/null | awk -F== '{print $1}' | sort -u > pip-names.txt

echo "==> pipx"
pipx list --short    > pipx.txt 2>/dev/null || true

echo "==> npm -g"
# openagents node 是主要全局包来源
OPENAGENTS_NODE="$HOME/.openagents/nodejs"
if [ -d "$OPENAGENTS_NODE/lib/node_modules" ]; then
  ls "$OPENAGENTS_NODE/lib/node_modules/" 2>/dev/null | sort -u > npm-global.txt || true
else
  npm root -g >/dev/null 2>&1 && \
    npm list -g --depth=0 --parseable 2>/dev/null | tail -n+2 > npm-global.txt || true
fi

echo "==> cargo install"
cargo install --list 2>/dev/null | grep "^[a-zA-Z]" | awk '{print $1}' > cargo.txt || true

echo "==> bun -g"
if command -v bun >/dev/null 2>&1; then
  bun pm ls -g 2>/dev/null > bun.txt || true
else
  echo "    bun 未安装, 跳过"
fi

echo "==> pnpm -g"
if command -v pnpm >/dev/null 2>&1; then
  PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
  ls "$PNPM_HOME/" 2>/dev/null | grep -v -E '^(bin|store|global|pnpm|pnpx)$' | sort -u > pnpm.txt || true
else
  echo "    pnpm 未安装, 跳过"
fi

echo "==> go global bins"
if command -v go >/dev/null 2>&1; then
  GOPATH="${GOPATH:-$(go env GOPATH 2>/dev/null || echo "$HOME/go")}"
  ls "$GOPATH/bin/" 2>/dev/null | sort -u > go.txt || true
else
  echo "    go 未安装, 跳过"
fi

echo "==> mamba envs"
MAMBA_ENVS="$HOME/.local/share/mamba/envs"
if [ -d "$MAMBA_ENVS" ]; then
  ls "$MAMBA_ENVS/" 2>/dev/null | sort -u > mamba-envs.txt || true
else
  echo "    mamba envs 目录不存在, 跳过"
fi

echo "==> conda env list"
if command -v conda >/dev/null 2>&1; then
  conda env list 2>/dev/null | awk 'NR>2 && $1!="" && $1!="#" {print $1}' > conda-envs.txt
else
  echo "    conda 未安装, 跳过"
fi

echo "==> snap"
if command -v snap >/dev/null 2>&1; then
  snap list 2>/dev/null | awk 'NR>1 {print $1}' | sort -u > snap.txt || true
else
  echo "    snap 未安装, 跳过"
fi

echo "==> gem (ruby)"
if command -v gem >/dev/null 2>&1; then
  gem list --local 2>/dev/null | awk '{print $1}' | sort -u > gem.txt || true
else
  echo "    gem 未安装, 跳过"
fi

echo "==> yarn -g"
if command -v yarn >/dev/null 2>&1; then
  yarn global list 2>/dev/null | grep 'info "' | sed 's/.*"//' | sed 's/@[^@]*$//' | sort -u > yarn.txt || true
else
  echo "    yarn 未安装, 跳过"
fi

echo "==> nvm node versions"
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  . "$NVM_DIR/nvm.sh" 2>/dev/null
  nvm ls 2>/dev/null | grep -oP 'v[\d.]+' | sort -u > nvm-versions.txt || true
else
  echo "    nvm 未安装, 跳过"
fi

echo "==> mise"
if command -v mise >/dev/null 2>&1; then
  mise list 2>/dev/null > mise.txt || true
else
  echo "    mise 未安装, 跳过"
fi

echo "==> uv tool"
if command -v uv >/dev/null 2>&1; then
  uv tool list 2>/dev/null > uv-tool.txt || true
else
  echo "    uv 未安装, 跳过"
fi

echo "==> ~/.local/bin"
if [ -d "$HOME/.local/bin" ]; then
  ls "$HOME/.local/bin/" 2>/dev/null | sort -u > local-bin.txt || true
else
  echo "    ~/.local/bin 不存在, 跳过"
fi

echo "==> duckdb"
if [ -d "$HOME/.duckdb/cli" ]; then
  ls "$HOME/.duckdb/cli/" 2>/dev/null | sort -u > duckdb.txt || true
else
  echo "    duckdb 未安装, 跳过"
fi

echo "==> uv python"
if command -v uv >/dev/null 2>&1; then
  uv python list --only-installed 2>/dev/null > uv-python.txt || true
else
  echo "    uv 未安装, 跳过"
fi

echo "==> standalone ~/.local/bin (非 pipx/uv 来源)"
{
  # pipx 的二进制
  pipx list 2>/dev/null | grep '^\s*-' | awk '{print $2}' 2>/dev/null
  # uv 的二进制
  uv tool list 2>/dev/null | grep '^\s*-' | awk '{print $2}' 2>/dev/null
} | sort -u > /tmp/_managed_bins.txt 2>/dev/null || true
if [ -d "$HOME/.local/bin" ]; then
  comm -23 <(ls "$HOME/.local/bin/" 2>/dev/null | sort -u) /tmp/_managed_bins.txt > standalone-bin.txt 2>/dev/null || true
fi
rm -f /tmp/_managed_bins.txt

echo ""
echo "==> 快照已刷新:"
wc -l *.txt 2>/dev/null

# 可选: 导出所有 conda/mamba 环境的 environment.yaml
if [[ "${1:-}" == "--conda-yaml" ]]; then
  echo ""
  echo "==> 导出 conda 环境 YAML..."
  mkdir -p conda

  # conda env list 输出格式: name path  或  path path
  # 用 -p <path> 导出, 环境名从路径提取
  conda env list 2>/dev/null | awk 'NR>2 && $NF!="" && $NF!="#" {print $NF}' | while read -r env_path; do
    [[ -z "$env_path" ]] && continue
    env_name=$(basename "$env_path")
    echo "    $env_name"
    conda env export -p "$env_path" --no-builds > "conda/${env_name}.yaml" 2>/dev/null || true
  done

  echo "    完成: $(ls conda/*.yaml 2>/dev/null | wc -l) 个 YAML"
fi
