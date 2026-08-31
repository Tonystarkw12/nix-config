#!/usr/bin/env bash
# refresh-snapshots.sh — 重新抓取所有包管理器状态, 更新 snapshots/ 目录
#
# 用法:  bun run snapshots/refresh-snapshots.sh   (或 bash 直接跑)
# 输出:  nix-config/snapshots/*.txt
#
# 注: conda YAML 全量导出 (133 env) 较慢, 默认跳过。加 --conda-yaml 启用。

set -euo pipefail
cd "$(dirname "$0")"

# 存储布局: 包管理器数据区整体迁移到 /mnt/d1/tony/softwares, $HOME 软链接指回。
#   迁移: anaconda3 brew cargo go mamba pnpm pipx rustup npm-global .cache .bun uv-* local-bin
#   软链: ~/.cargo ~/.rustup ~/go ~/.cache ~/.local/bin ~/.local/share/{mamba,pnpm}
#   挂载失效时软链悬空, 各段自动跳过。
SOFTWARES="${SOFTWARES:-/mnt/d1/tony/softwares}"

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
# npm prefix 现位于 $SOFTWARES/npm-global
# (openagents node 的 lib/node_modules 是其自带捆绑包, 不属于 npm 全局, 不再采集)
if command -v npm >/dev/null 2>&1; then
  npm list -g --depth=0 --parseable 2>/dev/null | tail -n+2 > npm-global.txt || true
else
  echo "    npm 未安装, 跳过"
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
  # 真全局包在 $SOFTWARES/pnpm/global/v11/*/node_modules/ 下, 用 pnpm 自身列出
  pnpm list -g --depth=0 --parseable 2>/dev/null | tail -n+2 \
    | sed 's#.*/node_modules/##' | sort -u > pnpm.txt || true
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
MAMBA_ENVS="${MAMBA_ENVS:-$SOFTWARES/mamba/envs}"
[ -d "$MAMBA_ENVS" ] || MAMBA_ENVS="$HOME/.local/share/mamba/envs"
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
  # .npmrc 有 prefix/globalconfig 时 nvm.sh 拒绝加载并非零退出, 不能 kill 整个脚本
  if . "$NVM_DIR/nvm.sh" 2>/dev/null; then
    nvm ls 2>/dev/null | grep -oP 'v[\d.]+' | sort -u > nvm-versions.txt || true
  else
    echo "    nvm.sh 加载失败 (~/.npmrc prefix 冲突), 跳过"
  fi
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

echo "==> x-cmd packages"
X_CMD_SPHERE="$HOME/.x-cmd.root/local/data/pkg/sphere/X"
if [ -d "$X_CMD_SPHERE" ]; then
  find "$X_CMD_SPHERE" -path '*/tree.*/*/*/.x-cmd' -type d -printf '%h\n' \
    | while IFS= read -r package_dir; do
        printf '%s\t%s\n' "$(basename "$(dirname "$package_dir")")" "$(basename "$package_dir")"
      done \
    | sort -u > x-cmd.txt
else
  echo "    x-cmd 包目录不存在, 跳过"
fi

echo "==> ~/.local/bin"
LOCAL_BIN="${LOCAL_BIN:-$SOFTWARES/local-bin}"
[ -d "$LOCAL_BIN" ] || LOCAL_BIN="$HOME/.local/bin"
if [ -d "$LOCAL_BIN" ]; then
  ls "$LOCAL_BIN/" 2>/dev/null | sort -u > local-bin.txt || true
else
  echo "    $LOCAL_BIN 不存在, 跳过"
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

echo "==> nix profile"
if command -v nix >/dev/null 2>&1; then
  nix profile list 2>/dev/null > nix-profile.txt || true
else
  echo "    nix 未安装, 跳过"
fi

echo "==> flatpak"
if command -v flatpak >/dev/null 2>&1; then
  flatpak list --app --columns=application 2>/dev/null | sort -u > flatpak.txt || true
else
  echo "    flatpak 未安装, 跳过"
fi

echo "==> rustup toolchains"
if command -v rustup >/dev/null 2>&1; then
  rustup toolchain list 2>/dev/null > rustup-toolchains.txt || true
else
  echo "    rustup 未安装, 跳过"
fi

echo "==> fnm node versions"
if command -v fnm >/dev/null 2>&1; then
  fnm list 2>/dev/null > fnm-versions.txt || true
else
  echo "    fnm 未安装, 跳过"
fi

echo "==> vite-plus node 版本"
VP_BIN="$(command -v vp 2>/dev/null || true)"
[ -n "$VP_BIN" ] || VP_BIN="$HOME/.vite-plus/bin/vp"
if [ -x "$VP_BIN" ]; then
  "$VP_BIN" env ls 2>/dev/null \
    | sed -e 's/\x1b\[[0-9;]*m//g' -e 's/^\* *//' -e 's/[[:space:]]*current.*$//' \
    | grep -E '^v?[0-9]+\.[0-9]+' | sort -u > viteplus.txt || true
else
  echo "    vite-plus 未安装, 跳过"
fi

echo "==> asdf plugins"
if command -v asdf >/dev/null 2>&1; then
  asdf list 2>/dev/null > asdf-plugins.txt || true
else
  echo "    asdf 未安装, 跳过"
fi

echo "==> poetry"
if command -v poetry >/dev/null 2>&1; then
  # self show plugins 会联网做 metadata 检查, 网络阻塞时无限挂起; timeout 兜底
  timeout 30 poetry self show plugins 2>/dev/null > poetry-plugins.txt || true
else
  echo "    poetry 未安装, 跳过"
fi

echo "==> docker compose"
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  # compose 项目清单 (名称 + compose 文件路径)
  docker compose ls --format json 2>/dev/null | python3 -c "
import sys, json
data = json.load(sys.stdin)
for obj in data:
    name = obj.get('Name', '')
    files = obj.get('ConfigFiles', '')
    status = obj.get('Status', '')
    if name and files:
        print(f'{name}\t{files}\t{status}')
" 2>/dev/null | sort -u > docker-compose-projects.txt || true

  # 运行中容器清单 (名称 | 镜像 | 状态)
  docker ps --format '{{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null | sort > docker-containers.txt || true

  # 所有使用的镜像
  docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | sort -u > docker-images.txt || true

  # docker 卷
  docker volume ls --format '{{.Name}}' 2>/dev/null | sort -u > docker-volumes.txt || true

  # 备份所有 compose 文件到 snapshots/docker-compose/
  echo "    备份 compose 文件..."
  mkdir -p docker-compose
  # 逐行读取 compose 项目, 用 sudo 备份 root 所有的文件
  while IFS=$'\t' read -r proj comp _; do
    for f in ${comp//,/ }; do
      [ -f "$f" ] || continue
      safe_name="${proj//\//_}"
      safe_name="${safe_name// /_}"
      if [ -r "$f" ]; then
        cp "$f" "docker-compose/${safe_name}.yml" 2>/dev/null && echo "    $f -> docker-compose/${safe_name}.yml"
      else
        sudo cp "$f" "docker-compose/${safe_name}.yml" 2>/dev/null && sudo chown "$(id -u):$(id -g)" "docker-compose/${safe_name}.yml" && echo "    $f -> docker-compose/${safe_name}.yml (sudo)"
      fi
    done
  done < docker-compose-projects.txt || true
  echo "    已备份 $(ls docker-compose/*.yml 2>/dev/null | wc -l) 个 compose 文件"
else
  echo "    docker 未安装或 daemon 未运行, 跳过"
fi

echo "==> crontab"
crontab -l 2>/dev/null | grep -v '^#\|^$' > crontab.txt || true

echo "==> tmux plugins"
if [ -d "$HOME/.tmux/plugins" ]; then
  ls "$HOME/.tmux/plugins/" 2>/dev/null | sort -u > tmux-plugins.txt || true
else
  echo "    tmux plugins 目录不存在, 跳过"
fi

echo "==> neovim plugins"
if [ -d "$HOME/.local/share/nvim/lazy" ]; then
  ls "$HOME/.local/share/nvim/lazy/" 2>/dev/null | sort -u > nvim-plugins.txt || true
else
  echo "    neovim lazy 目录不存在, 跳过"
fi

echo "==> zsh plugins"
{
  # oh-my-zsh custom plugins
  if [ -d "$HOME/.oh-my-zsh/custom/plugins" ]; then
    ls "$HOME/.oh-my-zsh/custom/plugins/" 2>/dev/null
  fi
  # zinit
  if [ -d "$HOME/.local/share/zinit" ]; then
    ls "$HOME/.local/share/zinit/plugins/" 2>/dev/null
  fi
} | sort -u > zsh-plugins.txt || true

echo "==> user fonts"
if [ -d "$HOME/.local/share/fonts" ]; then
  ls "$HOME/.local/share/fonts/" 2>/dev/null | sort -u > user-fonts.txt || true
else
  echo "    用户字体目录不存在, 跳过"
fi

echo "==> systemd 非标准服务"
systemctl list-unit-files --type=service --state=enabled 2>/dev/null \
  | grep -v '^UNIT\|^$' \
  | awk '{print $1}' \
  | grep -vE 'systemd|dbus|getty|ssh|cron|apt|network|resolv|udev|mount|swap|slice|scope|session|user@|login|suspend|hibernate|hybrid|power|shutdown|reboot|kmod|keyboard|console|syslog|journal|time|remote|tmp|machine|containers|cloud|snap|unattended|motd|setvtrgb|e2scrub|fstrim|logrotate|man-db|popularity|apt-daily|dpkg|fwupd|packagekit|udisks|accounts-daemon|polkit|thermald|power-profiles|bluetooth|ModemManager|wpa_supplicant|NetworkManager|cups|avahi|colord|rtkit|bolt|switcheroo|gpu|apparmor|secureboot|clean|update-notifier|whoopsie|kerneloops|mcelog|irqbalance|smart' \
  > systemd-services.txt || true

echo "==> autostart"
if [ -d "$HOME/.config/autostart" ]; then
  ls "$HOME/.config/autostart/" 2>/dev/null | sort -u > autostart.txt || true
else
  echo "    autostart 目录不存在, 跳过"
fi

echo "==> standalone ~/.local/bin (非 pipx/uv 来源)"
{
  # pipx 的二进制
  pipx list 2>/dev/null | grep '^\s*-' | awk '{print $2}' 2>/dev/null
  # uv 的二进制
  uv tool list 2>/dev/null | grep '^\s*-' | awk '{print $2}' 2>/dev/null
} | sort -u > /tmp/_managed_bins.txt 2>/dev/null || true
if [ -d "$LOCAL_BIN" ]; then
  comm -23 <(ls "$LOCAL_BIN/" 2>/dev/null | sort -u) /tmp/_managed_bins.txt > standalone-bin.txt 2>/dev/null || true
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
