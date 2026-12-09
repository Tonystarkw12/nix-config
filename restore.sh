#!/usr/bin/env bash
# restore.sh — 从快照还原整机软件环境
#
# 用法:
#   bash restore.sh              # 全量还原
#   bash restore.sh --only nix   # 只跑 nix 部分
#   bash restore.sh --skip conda # 跳过 conda
#   bash restore.sh --only env   # 只还原加密环境变量
#   bash restore.sh --dry-run    # 只打印, 不执行
#
# 前置条件:
#   - Python 3 (环境变量阶段需要)
#   - age, 或已安装 Nix (工具会用 nix shell 临时获取 age)
#   - Nix 已安装 (https://nixos.org/download/)
#   - home-manager 已安装 (https://nix-community.github.io/home-manager/)
#   - 当前用户有 sudo 权限 (apt 需要)

set -euo pipefail
cd "$(dirname "$0")"

# ── 颜色 ──
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'

DRY_RUN=false
ONLY=""
SKIP=""
FAILURES=0

# ── 参数解析 ──
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --only)
      [[ $# -ge 2 && -n "$2" && "$2" != --* ]] || { echo "--only 缺少阶段名" >&2; exit 2; }
      ONLY="$2"; shift 2 ;;
    --skip)
      [[ $# -ge 2 && -n "$2" && "$2" != --* ]] || { echo "--skip 缺少阶段名" >&2; exit 2; }
      SKIP="$2"; shift 2 ;;
    *)         echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

VALID_STAGES="env nix apt pip pipx npm pnpm cargo snap gem nvm mise uv duckdb conda"
for selected in "$ONLY" "$SKIP"; do
  [[ -z "$selected" ]] && continue
  if [[ " $VALID_STAGES " != *" $selected "* ]]; then
    echo "未知阶段: $selected" >&2
    echo "可用阶段: $VALID_STAGES" >&2
    exit 2
  fi
done

run() {
  if $DRY_RUN; then
    echo -e "${YELLOW}[dry-run]${NC} $*"
  else
    echo -e "${CYAN}>>>${NC} $*"
    if eval "$@"; then
      return 0
    else
      local rc=$?
      FAILURES=$((FAILURES + 1))
      echo -e "${RED}✗ 命令失败 (exit $rc): $*${NC}" >&2
    fi
  fi
  return 0
}

should_run() {
  local name="$1"
  if [[ -n "$ONLY" && "$ONLY" != "$name" ]]; then return 1; fi
  if [[ "$SKIP" == "$name" ]]; then return 1; fi
  return 0
}

log_step() {
  echo ""
  echo -e "${GREEN}━━━ $1 ━━━${NC}"
}

success() {
  if $DRY_RUN; then
    echo -e "${YELLOW}↪ dry-run, 不执行本阶段${NC}"
  elif [[ $FAILURES -gt 0 ]]; then
    echo -e "${YELLOW}⚠ 已有 $FAILURES 个命令失败, 不标记为完全成功${NC}"
  else
    echo -e "${GREEN}✓ $1${NC}"
  fi
}

# ============================================================
# 加密环境变量 (最先加载, 供后续安装使用)
# ============================================================
if should_run env; then
  log_step "1/14 加密环境变量"
  run "python3 -I _tools/env_restore.py --install"
  if ! $DRY_RUN && [[ $FAILURES -gt 0 ]]; then
    echo -e "${RED}环境变量还原失败, 停止后续安装${NC}" >&2
    exit 1
  fi
  if ! $DRY_RUN && [[ -f "$HOME/.config/nix-config/environment.env" ]]; then
    set -a
    . "$HOME/.config/nix-config/environment.env"
    set +a
  fi
fi


# ============================================================
# Nix / Home Manager (核心, 必跑)
# ============================================================
if should_run nix; then
  log_step "2/14 Nix Home Manager"
  if ! command -v home-manager &>/dev/null; then
    echo -e "${RED}home-manager 未安装, 请先安装:${NC}"
    echo "  https://nix-community.github.io/home-manager/"
    exit 1
  fi
  run "home-manager switch --flake .#tony"
  success "nix programs + home.packages 已还原"
fi

# ============================================================
# APT 手动包 (需要 sudo)
# ============================================================
if should_run apt; then
  log_step "3/14 APT 手动包"
  if [[ -f snapshots/apt-manual.txt ]]; then
    # 过滤掉已经由 nix 管理的包, 避免冲突
    NIX_MANAGED="git curl wget vim neovim tmux zsh jq ripgrep fd bat eza fzf htop btop"
    APT_PKGS=()
    while read -r pkg; do
      skip=false
      for nix_pkg in $NIX_MANAGED; do
        if [[ "$pkg" == "$nix_pkg" ]]; then skip=true; break; fi
      done
      $skip || APT_PKGS+=("$pkg")
    done < snapshots/apt-manual.txt

    echo "将安装 ${#APT_PKGS[@]} 个 apt 包 (已排除 nix 管理的)"
    if [[ ${#APT_PKGS[@]} -gt 0 ]]; then
      run "sudo apt-get update -qq"
      run "sudo apt-get install -y ${APT_PKGS[*]}"
    fi
  else
    echo -e "${YELLOW}snapshots/apt-manual.txt 不存在, 跳过${NC}"
  fi
fi

# ============================================================
# Pip 全局包
# ============================================================
if should_run pip; then
  log_step "4/14 Pip 全局包"
  if [[ -f snapshots/pip-freeze.txt ]]; then
    # 排除 editable (-e) 安装, 那些需要单独处理
    GREP_PIP=$(command -v rg || command -v grep)
    PIP_COUNT=$($GREP_PIP -cv '^\-e\|^\#' snapshots/pip-freeze.txt 2>/dev/null || echo 0)
    echo "将安装 $PIP_COUNT 个 pip 包 (跳过 -e editable)"
    run "python3 -m pip install --user -r <($GREP_PIP -v '^\-e\|^\#' snapshots/pip-freeze.txt)"
    success "pip 包已还原"
    echo -e "${YELLOW}注意: editable 包 (bruker-lark, topspincli 等) 需要手动 cd 到目录 pip install -e .${NC}"
  else
    echo -e "${YELLOW}snapshots/pip-freeze.txt 不存在, 跳过${NC}"
  fi
fi

# ============================================================
# Pipx 包
# ============================================================
if should_run pipx; then
  log_step "5/14 Pipx 包"
  if [[ -f snapshots/pipx.txt ]] && command -v pipx &>/dev/null; then
    while read -r line; do
      [[ -z "$line" ]] && continue
      # 格式: package==version 或 package
      pkg=$(echo "$line" | awk '{print $1}')
      echo "  pipx install $pkg"
      run "pipx install $pkg -f" 2>/dev/null || echo -e "${YELLOW}  $pkg 已存在或安装失败, 跳过${NC}"
    done < snapshots/pipx.txt
    success "pipx 包已还原"
  else
    echo -e "${YELLOW}pipx 未安装或快照不存在, 跳过${NC}"
  fi
fi

# ============================================================
# npm 全局包
# ============================================================
if should_run npm; then
  log_step "6/14 npm 全局包"
  if [[ -f snapshots/npm-global.txt ]]; then
    while read -r line; do
      [[ -z "$line" ]] && continue
      # 从 parseable 路径提取包名
      pkg=$(basename "$line")
      [[ "$pkg" == "node_modules" ]] && continue
      echo "  npm install -g $pkg"
      run "npm install -g $pkg" 2>/dev/null || echo -e "${YELLOW}  $pkg 安装失败, 跳过${NC}"
    done < snapshots/npm-global.txt
    success "npm 全局包已还原"
  else
    echo -e "${YELLOW}snapshots/npm-global.txt 不存在, 跳过${NC}"
  fi
fi

# ============================================================
# pnpm + bun 全局包
# ============================================================
if should_run pnpm; then
  log_step "7/14 pnpm & bun 全局包"
  # pnpm
  if [[ -f snapshots/pnpm.txt ]] && command -v pnpm &>/dev/null; then
    PNPM_PKGS=$(cat snapshots/pnpm.txt | tr '\n' ' ')
    echo "  pnpm add -g $PNPM_PKGS"
    run "pnpm add -g $PNPM_PKGS" 2>/dev/null || echo -e "${YELLOW}  部分 pnpm 包安装失败${NC}"
  else
    echo -e "${YELLOW}pnpm 未安装或快照不存在, 跳过${NC}"
  fi
  # bun
  if [[ -f snapshots/bun.txt ]] && command -v bun &>/dev/null; then
    while read -r line; do
      [[ -z "$line" ]] && continue
      # 从 tree 格式提取包名: "├── pkg@version" -> "pkg"
      pkg=$(echo "$line" | sed 's/.*[├└]──\? //' | sed 's/@[^@]*$//')
      [[ -z "$pkg" || "$pkg" == *node_modules* ]] && continue
      echo "  bun add -g $pkg"
      run "bun add -g $pkg" 2>/dev/null || echo -e "${YELLOW}  $pkg 安装失败, 跳过${NC}"
    done < snapshots/bun.txt
  else
    echo -e "${YELLOW}bun 未安装或快照不存在, 跳过${NC}"
  fi
  success "pnpm & bun 包已还原"
fi

# ============================================================
# Cargo + Go 全局包
# ============================================================
if should_run cargo; then
  log_step "8/14 Cargo & Go 全局包"
  # cargo
  if [[ -f snapshots/cargo.txt ]] && command -v cargo &>/dev/null; then
    while read -r pkg; do
      [[ -z "$pkg" ]] && continue
      echo "  cargo install $pkg"
      run "cargo install $pkg" 2>/dev/null || echo -e "${YELLOW}  $pkg 已存在或安装失败, 跳过${NC}"
    done < snapshots/cargo.txt
    success "cargo 包已还原"
  else
    echo -e "${YELLOW}cargo 未安装或快照不存在, 跳过${NC}"
  fi
  # go
  if [[ -f snapshots/go.txt ]] && command -v go &>/dev/null; then
    GOPATH="${GOPATH:-$(go env GOPATH 2>/dev/null || echo "$HOME/go")}"
    while read -r pkg; do
      [[ -z "$pkg" ]] && continue
      echo "  go install ${pkg}@latest"
      run "go install ${pkg}@latest" 2>/dev/null || echo -e "${YELLOW}  $pkg 安装失败, 跳过${NC}"
    done < snapshots/go.txt
    success "go 包已还原"
  else
    echo -e "${YELLOW}go 未安装或快照不存在, 跳过${NC}"
  fi
fi

# ============================================================
# Snap / Gem / Nvm / Mise / Uv / 本地二进制
# ============================================================
if should_run snap; then
  log_step "9/14 Snap 包"
  if [[ -f snapshots/snap.txt ]] && command -v snap &>/dev/null; then
    while read -r pkg; do
      [[ -z "$pkg" ]] && continue
      echo "  snap install $pkg"
      run "sudo snap install $pkg" 2>/dev/null || echo -e "${YELLOW}  $pkg 已存在或失败, 跳过${NC}"
    done < snapshots/snap.txt
  else
    echo -e "${YELLOW}snap 未安装或快照不存在, 跳过${NC}"
  fi
fi

if should_run gem; then
  log_step "10/14 Ruby Gems"
  if [[ -f snapshots/gem.txt ]] && command -v gem &>/dev/null; then
    while read -r pkg; do
      [[ -z "$pkg" ]] && continue
      echo "  gem install $pkg"
      run "gem install $pkg" 2>/dev/null || echo -e "${YELLOW}  $pkg 已存在或失败, 跳过${NC}"
    done < snapshots/gem.txt
  else
    echo -e "${YELLOW}gem 未安装或快照不存在, 跳过${NC}"
  fi
fi

if should_run nvm; then
  log_step "11/14 nvm Node 版本"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [[ -f snapshots/nvm-versions.txt ]] && [ -s "$NVM_DIR/nvm.sh" ]; then
    . "$NVM_DIR/nvm.sh" 2>/dev/null
    while read -r ver; do
      [[ -z "$ver" ]] && continue
      echo "  nvm install $ver"
      run "nvm install $ver" 2>/dev/null || echo -e "${YELLOW}  $ver 已存在或失败${NC}"
    done < snapshots/nvm-versions.txt
  else
    echo -e "${YELLOW}nvm 未安装或快照不存在, 跳过${NC}"
  fi
fi

if should_run mise; then
  log_step "12/14 mise 工具链"
  if [[ -f snapshots/mise.txt ]] && command -v mise &>/dev/null; then
    while read -r line; do
      [[ -z "$line" ]] && continue
      # 格式: "tool  version  ..."
      tool=$(echo "$line" | awk '{print $1}')
      ver=$(echo "$line" | awk '{print $2}')
      [[ "$tool" == "Tool" || -z "$ver" ]] && continue
      echo "  mise install ${tool}@${ver}"
      run "mise install ${tool}@${ver}" 2>/dev/null || echo -e "${YELLOW}  ${tool}@${ver} 已存在或失败${NC}"
    done < snapshots/mise.txt
  else
    echo -e "${YELLOW}mise 未安装或快照不存在, 跳过${NC}"
  fi
fi

if should_run uv; then
  log_step "uv tool"
  if [[ -f snapshots/uv-tool.txt ]] && command -v uv &>/dev/null; then
    while read -r line; do
      [[ -z "$line" ]] && continue
      # 格式: "package v0.1.0" 或 "  - binary"
      pkg=$(echo "$line" | awk '{print $1}')
      [[ "$pkg" == "-" || "$pkg" == *"v"* ]] && continue
      echo "  uv tool install $pkg"
      run "uv tool install $pkg" 2>/dev/null || echo -e "${YELLOW}  $pkg 已存在或失败${NC}"
    done < snapshots/uv-tool.txt
  else
    echo -e "${YELLOW}uv 未安装或快照不存在, 跳过${NC}"
  fi
fi

# ============================================================
# DuckDB + uv python
# ============================================================
if should_run duckdb; then
  log_step "13/14 DuckDB + uv python"
  if [[ -f snapshots/duckdb.txt ]]; then
    while read -r ver; do
      [[ -z "$ver" ]] && continue
      echo "  安装 DuckDB $ver"
      # DuckDB 官方安装脚本
      run "curl -fsSL https://install.duckdb.org | sh -s -- --version $ver" 2>/dev/null || echo -e "${YELLOW}  DuckDB $ver 安装失败${NC}"
    done < snapshots/duckdb.txt
  else
    echo -e "${YELLOW}快照不存在, 跳过${NC}"
  fi
fi

if should_run uv; then
  log_step "uv python 版本"
  if [[ -f snapshots/uv-python.txt ]] && command -v uv &>/dev/null; then
    while read -r line; do
      [[ -z "$line" ]] && continue
      # 格式: "cpython-3.11.14-linux-x86_64-gnu" 或 "3.11.14  ..."
      ver=$(echo "$line" | grep -oP '[\d]+\.[\d]+\.[\d]+' | head -1)
      [[ -z "$ver" ]] && continue
      echo "  uv python install $ver"
      run "uv python install $ver" 2>/dev/null || echo -e "${YELLOW}  $ver 已存在或失败${NC}"
    done < snapshots/uv-python.txt
  else
    echo -e "${YELLOW}uv 未安装或快照不存在, 跳过${NC}"
  fi
fi

# ============================================================
# Conda / Mamba 环境
# ============================================================
if should_run conda; then
  log_step "14/14 Conda / Mamba 环境"
  CONDA_DIR="snapshots/conda"
  if [[ -d "$CONDA_DIR" ]]; then
    YAML_COUNT=$(ls "$CONDA_DIR"/*.yaml 2>/dev/null | wc -l)
    echo "找到 $YAML_COUNT 个环境 YAML"
    for yaml in "$CONDA_DIR"/*.yaml; do
      [[ -f "$yaml" ]] || continue
      env_name=$(basename "$yaml" .yaml)
      if conda env list 2>/dev/null | grep -q "^$env_name "; then
        echo -e "${YELLOW}  $env_name 已存在, 跳过${NC}"
      else
        echo "  conda env create -n $env_name -f $yaml"
        run "conda env create -n $env_name -f $yaml" 2>/dev/null || echo -e "${YELLOW}  $env_name 创建失败${NC}"
      fi
    done
    success "conda 环境已还原"
  else
    echo -e "${YELLOW}snapshots/conda/ 目录不存在${NC}"
    echo "运行 bash snapshots/refresh-snapshots.sh --conda-yaml 先导出环境"
  fi
fi

# ============================================================
# 完成
# ============================================================
echo ""
if $DRY_RUN; then
  echo -e "${CYAN}━━━ dry-run 完成, 未执行安装 ━━━${NC}"
elif [[ $FAILURES -gt 0 ]]; then
  echo -e "${RED}━━━ 还原结束: $FAILURES 个命令失败 ━━━${NC}" >&2
else
  echo -e "${GREEN}━━━ 还原完成: 0 个命令失败 ━━━${NC}"
fi
echo "验证: bash verify.sh"
if [[ $FAILURES -gt 0 ]]; then
  exit 1
fi
exit 0
