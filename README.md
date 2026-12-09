# nix-config — 全量服务器软件环境备份

> Personal full-stack server environment backup: Nix Home Manager + 40+ package-source snapshots + one-shot restore.

![Platform](https://img.shields.io/badge/platform-Ubuntu%2022.04%2F24.04-E95420?logo=ubuntu&logoColor=white)
![Nix](https://img.shields.io/badge/Nix-Flakes-5277C3?logo=nixos&logoColor=white)
![Home Manager](https://img.shields.io/badge/Home%20Manager-declarative-5277C3)
![Snapshot sources](https://img.shields.io/badge/snapshot%20sources-40%2B-blue)
![Records](https://img.shields.io/badge/records-4500%2B-blue)
![Conda envs](https://img.shields.io/badge/conda%20envs-140-green)

单台 Ubuntu 服务器（x86_64-linux）的完整软件环境备份仓：

- **声明式层**：`flake.nix` + `home.nix` 声明式管理 Nix 包与 shell 程序（§A–§D 生效，§E–§K 为注释形式的历史清单）
- **快照层**：`snapshots/` 记录 Nix 覆盖不到的一切 —— apt/brew/pip/npm/cargo/conda… 共 40+ 来源、140 份 conda 环境 YAML
- **加密环境层**：`secrets/environment.json.age` 保存允许列表内的环境变量，私钥留在仓库外
- **还原层**：`restore.sh` 一键重放、`verify.sh` 与快照对账、`package-mapping.md` 记录非 Nix 包 → nixpkgs 的迁移映射

## Agent 入口

- `AGENTS.md`：任务路由与安全边界
- `CONTEXT.md`：采集、还原、对账流程与检查
- `_shared/project-rules.md`：路径约定、已知限制与快照规范

## 一键还原

```bash
git clone https://github.com/Tonystarkw12/nix-config.git ~/nix-config
cd ~/nix-config
bash restore.sh              # 全量还原
bash restore.sh --dry-run    # 预览不执行；真实还原有失败时退出码为 1
bash restore.sh --only nix   # 只跑 nix 部分
bash restore.sh --skip conda # 跳过 conda (慢, 140 env)
bash restore.sh --only env   # 只还原加密环境变量
```

环境变量详情、私钥迁移和故障排查见 [secrets/README.md](secrets/README.md)。

## 验证环境

`verify.sh` 比较规范化后的成员与版本，不再只比较行数。结果分为 `match`、`fail`、`extra`、`manual`：

- 缺失或版本不一致：退出码 1。
- 额外项、editable 包、Go 包名/二进制名映射等需人工核对：退出码 0，但会明确标注。
- `conda-envs.txt` 混有名称、路径和重复 `base`，当前会标为 `manual`；`mamba-envs.txt` 若只含路径也会要求重新采集，不把名称与路径混合比较。
- `verify.sh` 首先解密校验 `secrets/environment.json.age`；快照损坏或缺私钥时直接失败，不打印值。

```bash
bash verify.sh               # 内容级对账：成员、版本、路径规范化
python3 -I _tools/verify_env.py --only pip   # 只查指定来源，可重复 --only
python3 -I _tools/test_verify_env.py         # 离线测试，不读取真实环境
```

## 目录结构

```
nix-config/
├── AGENTS.md              # Agent 入口（路由）
├── CONTEXT.md             # 采集 / 还原 / 对账契约
├── _shared/
│   └── project-rules.md   # 项目规则与已知限制
├── _tools/
│   ├── check_links.py     # 文档链接与输入路径检查
│   ├── verify_env.py      # 内容级环境对账
│   ├── test_verify_env.py # 对账离线测试
│   ├── env_backup.py     # 按允许列表采集并 age 加密
│   ├── env_restore.py    # 解密、校验并生成 shell/systemd 加载文件
│   ├── env_common.py     # 环境变量安全解析与 age 工具封装
│   ├── test_env.py       # 环境变量离线测试
│   └── backup-compose.sh  # compose 多文件备份
├── secrets/
│   ├── age-recipient.txt       # age 公钥（可提交）
│   ├── environment.allowlist   # 118 个批准变量名（可提交）
│   ├── environment.json.age    # 加密环境快照（可提交）
│   └── README.md               # 私钥备份与迁移说明
├── flake.nix              # Flake 入口 (nixpkgs unstable + home-manager)
├── home.nix               # Home Manager 主配置 (§A-§D 生效，§E-§K 历史清单)
├── restore.sh             # 一键还原脚本
├── verify.sh              # 环境验证脚本
├── package-mapping.md     # 非 nix 包 → nixpkgs 迁移映射
└── snapshots/
    ├── refresh-snapshots.sh   # 重新抓取脚本
    ├── conda/                 # 140 份 conda/mamba 环境 YAML
    ├── docker-compose/        # compose 备份；多文件带序号，MANIFEST.tsv 记录顺序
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
| § E | 服务 / GUI / 驱动 / 系统层 | 注释清单 |
| § F | Linuxbrew 完整清单 | 注释清单 |
| § G | pip 全局包 | 注释清单 |
| § H | pipx 包 | 注释清单 |
| § I | npm 全局包 | 注释清单 |
| § J | cargo install 包 | 注释清单 |
| § K | conda/mamba 环境 | 注释清单；YAML 在 `snapshots/conda/` |

## 维护

```bash
bash snapshots/refresh-snapshots.sh            # 更新快照
bash snapshots/refresh-snapshots.sh --conda-yaml  # 导出 conda YAML (慢, 140 env)
python3 -I _tools/env_backup.py --allow-missing --verify  # 更新加密环境变量快照
nix flake update                               # 更新 flake inputs
home-manager switch --flake .#tony             # 重新应用配置
```
