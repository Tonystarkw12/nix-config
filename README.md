# nix-config — 全量服务器软件环境备份

> Personal full-stack server environment backup: Nix Home Manager + 40+ package-source snapshots + one-shot restore.

![Platform](https://img.shields.io/badge/platform-Ubuntu%2022.04%2F24.04-E95420?logo=ubuntu&logoColor=white)
![Nix](https://img.shields.io/badge/Nix-Flakes-5277C3?logo=nixos&logoColor=white)
![Home Manager](https://img.shields.io/badge/Home%20Manager-declarative-5277C3)
![Snapshot sources](https://img.shields.io/badge/snapshot%20sources-40%2B-blue)
![Records](https://img.shields.io/badge/records-4500%2B-blue)
![Conda envs](https://img.shields.io/badge/conda%20envs-140-green)

单台 Ubuntu 服务器（x86_64-linux）的完整软件环境备份仓：

- **Declarative 层**：`flake.nix` + `home.nix` 声明式管理 nix 包与 dotfiles（§A–§K 全量清单）
- **快照层**：`snapshots/` 记录 nix 覆盖不到的一切 —— apt/brew/pip/npm/cargo/conda… 共 40+ 来源、4500+ 条记录、140 份 conda 环境 YAML
- **还原层**：`restore.sh` 一键重放、`verify.sh` 与快照对账、`package-mapping.md` 记录非 nix 包 → nixpkgs 的迁移映射

## 一键还原

```bash
git clone https://github.com/Tonystarkw12/nix-config.git ~/nix-config
cd ~/nix-config
bash restore.sh              # 全量还原
bash restore.sh --dry-run    # 预览不执行
bash restore.sh --only nix   # 只跑 nix 部分
bash restore.sh --skip conda # 跳过 conda (慢, 140 env)
```

## 验证环境

```bash
bash verify.sh               # 对比当前环境与快照差异
```

## 目录结构

```
nix-config/
├── flake.nix              # Flake 入口 (nixpkgs unstable + home-manager)
├── home.nix               # Home Manager 主配置 (§A-§K 全量清单)
├── restore.sh             # 一键还原脚本
├── verify.sh              # 环境验证脚本
├── package-mapping.md     # 非 nix 包 → nixpkgs 迁移映射
└── snapshots/
    ├── refresh-snapshots.sh   # 重新抓取脚本
    ├── conda/                 # 140 份 conda/mamba 环境 YAML
    ├── docker-compose/        # docker-compose 项目 yml 备份
    └── *.txt                  # 40+ 来源快照 (见下表)
```

## 快照源覆盖

| 类别 | 快照文件 | 还原方式 |
|------|----------|----------|
| 系统包 | `apt-manual.txt` · `brew-formula/cask.txt` · `snap.txt` · `flatpak.txt` | `apt/brew/snap/flatpak install` |
| Python | `pip-freeze/names.txt` · `pipx.txt` · `uv-tool.txt` · `uv-python.txt` | `pip install -r` / `pipx install` / `uv tool install` |
| Conda | `conda-envs.txt` · `mamba-envs.txt` · `conda/*.yaml` | `conda env create -f` |
| Node/JS | `npm-global.txt` · `pnpm.txt` · `bun.txt` · `yarn.txt` · `nvm-versions.txt` · `fnm-versions.txt` | `npm/pnpm/bun -g` · `nvm/fnm install` |
| Rust/Go/Ruby | `cargo.txt` · `rustup-toolchains.txt` · `go.txt` · `gem.txt` | `cargo/go/gem install` |
| 版本管理 | `asdf-plugins.txt` · `mise.txt` | `asdf plugin add` / `mise install` |
| Nix | `nix-profile.txt` | 迁入 `home.nix` |
| 二进制 | `local-bin.txt` · `standalone-bin.txt` · `duckdb.txt` · `x-cmd.txt` | 逐个下载/拷贝 |
| 编辑器/终端 | `nvim-plugins.txt` · `tmux-plugins.txt` · `zsh-plugins.txt` · `user-fonts.txt` | 插件管理器 / `fc-cache` |
| 系统/服务 | `systemd-services.txt` · `crontab.txt` · `autostart.txt` | `systemctl` / `crontab` |
| Docker | `docker-containers/images/volumes.txt` · `docker-compose-projects.txt` · `docker-compose/*.yml` | `docker` / `docker compose up` |

## 快速开始（仅 nix 层）

```bash
# 1. 安装 Nix
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install

# 2. 启用 Flakes
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf

# 3. 应用配置
cd ~/nix-config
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

## 维护

```bash
bash snapshots/refresh-snapshots.sh            # 更新快照
bash snapshots/refresh-snapshots.sh --conda-yaml  # 导出 conda YAML (慢, 140 env)
nix flake update                               # 更新 flake inputs
home-manager switch --flake .#tony             # 重新应用配置
```
