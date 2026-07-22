# Nix Home Manager 配置 — 全量服务器软件环境

> 服务器: Ubuntu 22.04/24.04, x86_64-linux
> 快照覆盖: 23 个包管理源, 2200+ 条记录

## 一键还原

```bash
git clone <this-repo> ~/nix-config
cd ~/nix-config
bash restore.sh              # 全量还原
bash restore.sh --dry-run    # 预览不执行
bash restore.sh --only nix   # 只跑 nix 部分
bash restore.sh --skip conda # 跳过 conda (慢)
```

## 验证环境

```bash
bash verify.sh               # 对比当前环境与快照差异
```

## 目录结构

```
nix-config/
├── flake.nix                     # Flake 入口
├── home.nix                      # Home Manager 主配置 (§A-§K 全量清单)
├── restore.sh                    # 一键还原脚本
├── verify.sh                     # 环境验证脚本
├── snapshots/                    # 快照数据源 (23 个文件)
│   ├── apt-manual.txt            # apt 手动安装
│   ├── brew-formula.txt          # linuxbrew formula
│   ├── brew-cask.txt             # linuxbrew cask
│   ├── pip-freeze.txt            # pip freeze
│   ├── pip-names.txt             # pip 包名
│   ├── pipx.txt                  # pipx 独立环境
│   ├── npm-global.txt            # npm 全局 (openagents)
│   ├── bun.txt                   # bun 全局
│   ├── pnpm.txt                  # pnpm 全局
│   ├── yarn.txt                  # yarn 全局
│   ├── cargo.txt                 # cargo install
│   ├── go.txt                    # go bin
│   ├── gem.txt                   # ruby gems
│   ├── snap.txt                  # snap 包
│   ├── nvm-versions.txt          # nvm node 版本
│   ├── mise.txt                  # mise 工具链
│   ├── uv-tool.txt               # uv tool
│   ├── uv-python.txt             # uv python 版本
│   ├── duckdb.txt                # duckdb 版本
│   ├── local-bin.txt             # ~/.local/bin 全量
│   ├── standalone-bin.txt        # 独立二进制 (非 pipx/uv)
│   ├── conda-envs.txt            # conda 环境名
│   ├── mamba-envs.txt            # mamba 环境名
│   └── refresh-snapshots.sh      # 重新抓取脚本
└── README.md
```

## 快速开始

### 1. 安装 Nix

```bash
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

### 2. 启用 Flakes

```bash
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
```

### 3. 安装 Home Manager

```bash
nix run home-manager/master -- init --switch
```

### 4. 应用配置

```bash
cd ~/nix-config
home-manager switch --flake .#tony
```

## 包管理源覆盖

| 源 | 快照文件 | 还原方式 |
|---|---|---|
| apt | apt-manual.txt | `sudo apt install` |
| brew | brew-formula/cask.txt | `brew install` |
| pip | pip-freeze.txt | `pip install -r` |
| pipx | pipx.txt | `pipx install` |
| npm | npm-global.txt | `npm install -g` |
| bun | bun.txt | `bun add -g` |
| pnpm | pnpm.txt | `pnpm add -g` |
| cargo | cargo.txt | `cargo install` |
| go | go.txt | `go install` |
| gem | gem.txt | `gem install` |
| snap | snap.txt | `snap install` |
| nvm | nvm-versions.txt | `nvm install` |
| mise | mise.txt | `mise install` |
| uv | uv-tool.txt | `uv tool install` |
| duckdb | duckdb.txt | curl 安装 |
| conda | conda-envs.txt | `conda env create` |
| mamba | mamba-envs.txt | `conda env create` |

## 维护

```bash
# 更新快照
bash snapshots/refresh-snapshots.sh

# 导出 conda 环境 YAML (慢, 142 env)
bash snapshots/refresh-snapshots.sh --conda-yaml

# 更新 flake inputs
nix flake update

# 重新应用配置
home-manager switch --flake .#tony
```

## home.nix 章节

| 章节 | 内容 | 处理方式 |
|------|------|----------|
| § A | 用户 / 系统基础 | 直接配置 |
| § B | programs (git/zsh/bat/...) | Nix 管理 |
| § C | home.packages CLI 工具 | Nix 管理 |
| § D | Shell 别名 | 直接配置 |
| § E | GUI / 服务 / CUDA / 驱动 | 注释清单 |
| § F | Linuxbrew 完整清单 | 注释清单 |
| § G | pip 全局包 | 注释清单 |
| § H | pipx 包 | 注释清单 |
| § I | npm 全局包 | 注释清单 |
| § J | cargo install 包 | 注释清单 |
| § K | conda/mamba 环境 | 注释清单 |
