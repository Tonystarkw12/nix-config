# Package Mapping: Non-Nix → Nix

> 生成时间: 2026-07-27
> 用途: 新机器还原时的参考映射，记录每个非 nix 包在 nixpkgs 的对应关系

---

## 统计总览

| 来源 | 总数 | 可 nix 化 | 保留原生 | 备注 |
|------|------|-----------|----------|------|
| apt CLI 工具 | ~120 | ~90 | ~30 | 库/系统包保留 apt |
| brew formula | 283 | ~200 | ~80 | brew-only 工具需查 nixpkgs |
| nix profile | 37 | 37 | 0 | 全部迁入 home.nix |
| npm global | 80 | ~10 | ~70 | AI CLI/PI 生态保留 npm |
| pnpm global | 29 | ~5 | ~24 | 大部分是 JS 生态 |
| bun global | 23 | ~5 | ~18 | 大部分是 JS 生态 |
| cargo | 7 | 3 | 4 | 部分有 nix 等价 |
| go | 3 | 2 | 1 | |
| snap | 18 | 6 | 12 | snap 运行时无法 nix 化 |
| standalone-bin | 102 | ~20 | ~80 | 大部分是自编译/私有工具 |
| uv-tool | 30 | 0 | 30 | Python 生态，保留 uv |
| gem | 84 | ~10 | ~74 | Ruby 生态，保留 gem |
| conda/mamba | 140+ envs | 0 | 140+ | 不建议 nix 化 |

---

## A. apt CLI 工具 → nixpkgs

### ✅ 有 nix 等价（可迁移到 home.packages）

| apt 包名 | nix 包名 | home.nix 状态 |
|----------|----------|---------------|
| aria2 | `aria2` | ✅ 已在 home.packages |
| autoconf | `autoconf` | ✅ 已在 home.packages |
| automake | `automake` | ✅ 已在 home.packages |
| bat | `bat` | ✅ programs.bat.enable |
| bison | `bison` | ✅ 已在 home.packages |
| btop | `btop` | ✅ programs.btop.enable |
| certbot | `certbot` | nix profile 已有 |
| chafa | `chafa` | ✅ 已在 home.packages |
| chrony | `chrony` | ❌ 需添加 |
| clamav | `clamav` | ❌ 需添加 |
| cockpit | `cockpit` | 系统服务，保留 apt |
| cmake | `cmake` | ✅ 已在 home.packages |
| cmatrix | `cmatrix` | ✅ 已在 home.packages |
| cron | `cron` | 系统服务，保留 apt |
| cryptsetup | `cryptsetup` | 系统工具，保留 apt |
| dash | `dash` | ❌ 需添加 |
| davfs2 | `davfs2` | 系统工具，保留 apt |
| direnv | `direnv` | ✅ 已在 home.packages |
| dos2unix | `dos2unix` | ✅ 已在 home.packages |
| e2fsprogs | `e2fsprogs` | 系统工具，保留 apt |
| efibootmgr | `efibootmgr` | 系统工具，保留 apt |
| ethtool | `ethtool` | ❌ 需添加 |
| expect | `expect` | ❌ 需添加 |
| fail2ban | `fail2ban` | 系统服务，保留 apt |
| fakeroot | `fakeroot` | ❌ 需添加 |
| fd-find | `fd` | ✅ programs.fd.enable |
| ffmpeg | `ffmpeg` | ✅ 已在 home.packages |
| file | `file` | ❌ 需添加 |
| flex | `flex` | ✅ 已在 home.packages |
| fzf | `fzf` | ✅ programs.fzf.enable |
| fuse3 | `fuse3` | 系统库，保留 apt |
| fvwm3 | `fvwm3` | GUI，保留 apt |
| gawk | `gawk` | ❌ 需添加 |
| gettext | `gettext` | ❌ 需添加 |
| gh | `gh` | ✅ programs.gh.enable |
| ghostty | `ghostty` | ❌ 需添加 |
| git | `git` | ✅ programs.git.enable |
| git-lfs | `git-lfs` | ✅ programs.git 配置 |
| glow | `glow` | ✅ 已在 home.packages |
| gnupg | `gnupg` | ✅ 已在 home.packages |
| gnuplot | `gnuplot` | ✅ 已在 home.packages |
| gocryptfs | `gocryptfs` | ❌ 需添加 |
| grep | `gnugrep` | ❌ 需添加 (注意包名不同) |
| gzip | `gzip` | ❌ 需添加 |
| hostname | `hostname` | ❌ 需添加 |
| hwinfo | `hwinfo` | ❌ 需添加 |
| htop | `htop` | ✅ programs.htop.enable |
| iftop | `iftop` | ❌ 需添加 |
| imagemagick | `imagemagick` | ✅ 已在 home.packages |
| inotify-tools | `inotify-tools` | ❌ 需添加 |
| ipmitool | `ipmitool` | ❌ 需添加 |
| ipset | `ipset` | 系统工具，保留 apt |
| iptables | `iptables` | 系统工具，保留 apt |
| jq | `jq` | ✅ programs.jq.enable |
| lftp | `lftp` | ❌ 需添加 |
| less | `less` | ❌ 需添加 |
| lsof | `lsof` | ❌ 需添加 |
| lvm2 | `lvm2` | 系统工具，保留 apt |
| m4 | `m4` | ✅ 已在 home.packages |
| maim | `maim` | ❌ 需添加 |
| mcrypt | `mcrypt` | ❌ 需添加 |
| mdadm | `mdadm` | 系统工具，保留 apt |
| mergerfs | `mergerfs` | 系统工具，保留 apt |
| miniupnpc | `miniupnpc` | ❌ 需添加 |
| mosh | `mosh` | ✅ 已在 home.packages |
| mpv | `mpv` | GUI，保留 apt |
| msmtp | `msmtp` | ❌ 需添加 |
| mtr | `mtr` | ❌ 需添加 |
| musl | `musl` | ❌ 需添加 |
| ncdu | `ncdu` | ✅ 已在 home.packages |
| ncurses | `ncurses` | ❌ 需添加 |
| neofetch | `neofetch` | ✅ 已在 home.packages |
| neovim | `neovim` | ✅ programs.neovim.enable |
| nginx | `nginx` | 系统服务，保留 apt |
| nix | `nix` | ✅ 已安装 |
| nmap | `nmap` | ✅ 已在 home.packages |
| nodejs | `nodejs` | ✅ programs.nodejs.enable |
| nvitop | `nvitop` | ✅ 已在 home.packages |
| openssl | `openssl` | ✅ 已在 home.packages |
| pandoc | `pandoc` | ✅ 已在 home.packages |
| parted | `parted` | 系统工具，保留 apt |
| patch | `patch` | ❌ 需添加 |
| pass | `pass` | ✅ 已在 home.packages |
| php | `php` | ❌ 需添加 |
| plocate | `plocate` | ❌ 需添加 |
| poppler-utils | `poppler_utils` | ✅ 已在 home.packages |
| psmisc | `psmisc` | ❌ 需添加 |
| python3 | `python3` | ✅ programs.python3.enable |
| qemu-system-x86 | `qemu` | ❌ 需添加 |
| qrencode | `qrencode` | ❌ 需添加 |
| ranger | `ranger` | ✅ 已在 home.packages |
| rclone | `rclone` | ✅ 已在 home.packages |
| redis | `redis` | 系统服务，保留 apt |
| ripgrep | `ripgrep` | ✅ programs.ripgrep.enable |
| rsync | `rsync` | ✅ 已在 home.packages |
| ruby | `ruby` | ❌ 需添加 |
| rsyslog | `rsyslog` | 系统服务，保留 apt |
| samba | `samba` | 系统服务，保留 apt |
| silversearcher-ag | `silver-searcher` | ❌ 需添加 (注意包名不同) |
| sl | `sl` | ✅ 已在 home.packages |
| smartmontools | `smartmontools` | ❌ 需添加 |
| socat | `socat` | ✅ 已在 home.packages |
| sqlite3 | `sqlite` | ❌ 需添加 (注意包名不同) |
| sshpass | `sshpass` | ✅ 已在 home.packages |
| sudo | `sudo` | 系统工具，保留 apt |
| swig | `swig` | ✅ 已在 home.packages |
| sysstat | `sysstat` | ❌ 需添加 |
| tar | `gnutar` | ❌ 需添加 (注意包名不同) |
| tcsh | `tcsh` | ❌ 需添加 |
| tesseract-ocr | `tesseract` | ✅ 已在 home.packages |
| texlive | `texlive` | nix profile 已有 miktex |
| tigervnc | `tigervnc` | ❌ 需添加 |
| timg | `timg` | ✅ 已在 home.packages |
| tldr | `tldr` | ✅ 已在 home.packages |
| traceroute | `traceroute` | ❌ 需添加 |
| trash-cli | `trash-cli` | ❌ 需添加 |
| tree | `tree` | ❌ 需添加 |
| tzdata | `tzdata` | ❌ 需添加 |
| udevil | `udevil` | 系统工具，保留 apt |
| unzip | `unzip` | ✅ 已在 home.packages |
| vim | `vim` | ✅ programs.vim.enable |
| vnstat | `vnstat` | ❌ 需添加 |
| wget | `wget` | ✅ 已在 home.packages |
| xclip | `xclip` | ❌ 需添加 |
| xdotool | `xdotool` | ❌ 需添加 |
| xpra | `xpra` | GUI，保留 apt |
| xrdp | `xrdp` | 系统服务，保留 apt |
| xsel | `xsel` | ❌ 需添加 |
| xvfb | `xvfb` | ❌ 需添加 |
| xz-utils | `xz` | ❌ 需添加 (注意包名不同) |
| zip | `zip` | ✅ 已在 home.packages |
| zlib | `zlib` | ❌ 需添加 |
| zsh | `zsh` | ✅ programs.zsh.enable |

### ❌ 无 nix 等价或保留 apt（系统/库/驱动/特殊包）

**系统核心**: base-files bash bsdutils coreutils debian-archive-keyring debian-keyring
**内核**: linux-generic linux-headers linux-image linux-tools
**库 (lib*)**: 约 150 个 lib 开发包，保留 apt
**CUDA/GPU**: cuda-toolkit cuda-compiler cudnn nvidia-utils nvidia-container-toolkit
**输入法**: sogoupinyin fcitx fcitx-pinyin（系统级，保留 apt）
**字体**: fonts-noto-cjk fonts-noto-color-emoji fonts-wqy-zenhei（保留 apt）
**桌面环境**: xfce4 xfce4-goodies terminator flameshot draw.io obsidian
**编译器多版本**: gcc-{9,11,14} g++-{9,11,14} clang-20（保留 apt，nix 管理主版本）
**PHP 5.6**: 整个 php5.6-* 套件（保留 apt）
**服务**: docker-ce postgresql redis mysql-client nginx apache2 samba pure-ftpd openssh-server nfs-kernel-server

---

## B. brew formula → nixpkgs

### ✅ 有 nix 等价

| brew 包名 | nix 包名 | 备注 |
|-----------|----------|------|
| agent-browser | `agent-browser` | |
| aliyun-cli | `aliyun-cli` | |
| asdf | `asdf` | |
| bat | `bat` | 已在 home.nix |
| cloudflared | `cloudflared` | 已在 home.packages |
| clisp | `clisp` | |
| d2 | `d2` | |
| deno | `deno` | 已在 programs.deno.enable |
| dolt | `dolt` | nix profile 已有 |
| dsq | `dsq` | |
| duf | `duf` | 已在 home.packages |
| dust | `dust` | 已在 home.packages |
| eza | `eza` | 已在 programs.eza.enable |
| fnm | `fnm` | |
| gradle | `gradle` | |
| gradle-completion | `gradle-completion` | |
| helm | `helm` | 已在 home.packages |
| help2man | `help2man` | |
| jadx | `jadx` | |
| jj | `jj` | |
| kubernetes-cli | `kubectl` | 已在 home.packages |
| lazydocker | `lazydocker` | 已在 home.packages |
| lazygit | `lazygit` | 已在 home.packages |
| lazysql | `lazysql` | 已在 home.packages |
| llama-cpp | `llama-cpp` | |
| llmfit | `llmfit` | |
| maven | `maven` | |
| merve | `merve` | |
| mise | `mise` | |
| oci-cli | `oci-cli` | |
| p7zip | `p7zip` | 已在 home.packages |
| procs | `procs` | 已在 home.packages |
| radare2 | `radare2` | |
| ripgrep | `ripgrep` | 已在 programs.ripgrep.enable |
| rtk | `rtk` | |
| shaderc | `shaderc` | |
| starship | `starship` | 已在 programs.starship.enable |
| tea | `tea` | |
| tesseract | `tesseract` | 已在 home.packages |
| usage | `usage` | |
| valgrind | `valgrind` | |
| webdav | `webdav` | |
| xonsh | `xonsh` | |
| yazi | `yazi` | 已在 home.packages |
| yt-dlp | `yt-dlp` | |
| z3 | `z3` | |
| zeroclaw | `zeroclaw` | |
| zimfw | `zimfw` | |

### ❌ 无 nix 等价（brew-only）

| brew 包名 | 备注 |
|-----------|------|
| archon | brew-only |
| bindgen | brew-only |
| cbindgen | brew-only |
| chrome-devtools-mcp | brew-only |
| frpc | brew-only |
| gastown | brew-only |
| git-flow-next | brew-only |
| hdrhistogram_c | brew-only |
| homeassistant-cli | brew-only |
| letta-code | brew-only |
| mano-cua | brew-only |
| mesheryctl | brew-only |
| mint | brew-only |
| multica | brew-only |
| ncmdump | brew-only |
| obsidian-cli | brew-only |
| pkgx | brew-only |
| regent | brew-only |

---

## C. nix profile → home.nix 声明式迁移

以下 37 个包当前通过 `nix profile install` 安装，应迁入 `home.nix` 声明式管理：

| 包名 | 建议 home.nix 位置 | 备注 |
|------|-------------------|------|
| atuin | programs.atuin.enable 或 home.packages | shell history |
| bfs | home.packages | find 替代 |
| certbot | home.packages | SSL 证书 |
| cfssl | home.packages | TLS 工具 |
| chromium | home.packages | 浏览器 |
| croc | home.packages | 文件传输 |
| dart | home.packages | Dart SDK |
| dolt | home.packages | 数据库 |
| eget | home.packages | 二进制下载器 |
| emacs | home.packages | 编辑器 |
| fd | programs.fd.enable（已有） | 重复，从 profile 移除 |
| fff | home.packages | 文件管理器 |
| flare | home.packages | Signal 客户端 |
| flow | home.packages | Meta 类型检查 |
| fq | home.packages | 二进制数据工具 |
| fresh-editor | home.packages | 编辑器 |
| glab | home.packages | GitLab CLI |
| harper | home.packages | 英语语法检查 |
| helix | home.packages | 编辑器 |
| hello | home.packages（可移除） | 测试包 |
| home-manager | home.packages | 管理器本身 |
| igrep | home.packages | 交互式 grep |
| jenkins | home.packages | CI/CD |
| lsd | home.packages | ls 替代 |
| mgrep | home.packages | grep 工具 |
| miktex | home.packages | LaTeX |
| notify | home.packages | 通知工具 |
| ntfy | home.packages | 通知服务 |
| nushell | home.packages | Shell |
| orca | home.packages | 屏幕阅读器 |
| paru | home.packages | AUR 助手 |
| rig | home.packages | R 版本管理 |
| rmux | home.packages | tmux 工具 |
| superfile | home.packages | 文件管理器 |
| xlsx2csv | home.packages | Excel 转 CSV |
| zellij | home.packages | 终端复用器 |
| zoxide | programs.zoxide.enable（已有） | 重复，从 profile 移除 |

---

## D. npm 全局包 → 策略

### 可 nix 化（~10 个通用工具）

| npm 包名 | nix 包名 | 备注 |
|----------|----------|------|
| eslint | `eslint` | 需通过 node 包 |
| prettier | `prettier` | 已在 home.nix |
| pyright | `pyright` | 已在 home.nix |
| biome | `biome` | |
| vite | `vite` | JS 生态 |

### 保留 npm（AI CLI / PI 生态，~70 个）

这些是 npm 独有的 AI 工具和 PI 生态，nixpkgs 无等价：

- `@anthropic-ai/claude-code` — Claude Code CLI
- `@openai/codex` — OpenAI Codex CLI
- `@google/gemini-cli` — Gemini CLI
- `@qwen-code/qwen-code` — Qwen Code CLI
- `oh-my-codex` — OMX 生态
- `ruflo` — 记忆系统
- `skillhub` — 技能市场
- `task-master-ai` — 任务管理
- 其他 PI/* 系列工具

**还原方式**: `npm install -g <pkg>@latest` 逐一安装

---

## E. pnpm / bun 全局包 → 策略

### 可 nix 化

| 包名 | nix 包名 | 来源 |
|------|----------|------|
| node-gyp | `node-gyp` | pnpm |
| wrangler | `wrangler` | pnpm (Cloudflare) |
| webpack | `webpack` | pnpm |
| pyright | `pyright` | bun (已在 home.nix) |

### 保留原生管理

大部分是 JS 生态工具（openclaw, pi, qmd, skills-lc 等），保留 pnpm/bun 管理。

---

## F. cargo 包 → 策略

| cargo 包名 | nix 等价 | 策略 |
|------------|----------|------|
| deepseek-tui | ❌ | 保留 cargo install |
| deepseek-tui-cli | ❌ | 保留 cargo install |
| dotslash | ✅ `dotslash` | 可迁移到 home.packages |
| himalaya | ✅ `himalaya` | 已在 home.packages |
| rmux | ✅ `rmux` | nix profile 已有 |
| search-sessions | ❌ | 保留 cargo install |
| sivtr | ❌ | 保留 cargo install |

---

## G. go 包 → 策略

| go 包名 | nix 等价 | 策略 |
|---------|----------|------|
| bd | ❌ | 保留 go install |
| gopls | ✅ `gopls` | 可迁移到 home.packages |
| gt | ✅ `gt` | 可迁移到 home.packages |

---

## H. snap 包 → 策略

| snap 包名 | nix 等价 | 策略 |
|-----------|----------|------|
| chromium | ✅ `chromium` | nix profile 已有 |
| cups | ✅ `cups` | 可迁移 |
| firefox | ✅ `firefox` | 可迁移 |
| ghidra | ✅ `ghidra` | 可迁移 |
| gopeed | ✅ `gopeed` | 可迁移 |
| lychee | ✅ `lychee` | 可迁移 |
| openjdk | ✅ `openjdk` | 可迁移 |
| bare/core*/gnome-*/mesa-*/snapd | ❌ | snap 运行时，无法 nix 化 |

---

## I. gem 包（抽样）

| gem 包名 | nix 等价 | 策略 |
|----------|----------|------|
| bundler | ✅ `bundler` | 可迁移 |
| rake | ✅ `rake` | 可迁移 |
| rubocop | ✅ `rubocop` | 可迁移 |
| solargraph | ✅ `solargraph` | 可迁移 |
| pry | ✅ `pry` | 可迁移 |
| rails | ❌ | 保留 gem install |
| rspec | ❌ | 保留 gem install |

---

## J. uv-tool → 保留 uv 管理（不迁移）

全部 30 个 uv 工具保留 `uv tool install` 管理。Python 工具生态不适合 nix 化。

---

## K. conda / mamba 环境 → 不迁移

140+ 个 conda 环境保留 `conda env create -f` 还原。每个环境有独立 YAML 在 `snapshots/conda/`。

---

## L. standalone-bin → 大部分不迁移

102 个 standalone 二进制大部分是：
- 私有/自编译工具（omo-*, claw*, codew*, etc.）
- AppImage（neovim.appimage, obsidian）
- Shell 脚本（*.sh）
- Python 脚本（*.py）

少数可 nix 化的：`duckdb` `micro` `zed`

---

## 还原优先级

1. **`home-manager switch`** — 还原所有声明式 nix 包（核心）
2. **apt install** — 系统服务 + GUI + CUDA + 库
3. **npm install -g** — AI CLI 工具
4. **pip/uv tool** — Python 工具
5. **conda env create** — conda 环境
6. **cargo install** — Rust 工具
7. **snap install** — snap 包

---

## 待添加到 home.nix 的包

以下是已确认有 nix 等价但尚未在 home.nix 中的包：

```nix
# home.packages 追加
pkgs.chrony
pkgs.clamav
pkgs.dash
pkgs.ethtool
pkgs.expect
pkgs.fakeroot
pkgs.file
pkgs.gawk
pkgs.gettext
pkgs.ghostty
pkgs.gocryptfs
pkgs.gnugrep       # 注意: 不是 grep
pkgs.gzip
pkgs.hostname
pkgs.hwinfo
pkgs.iftop
pkgs.inotify-tools
pkgs.ipmitool
pkgs.lftp
pkgs.less
pkgs.lsof
pkgs.maim
pkgs.mcrypt
pkgs.miniupnpc
pkgs.msmtp
pkgs.mtr
pkgs.musl
pkgs.ncurses
pkgs.patch
pkgs.php
pkgs.plocate
pkgs.psmisc
pkgs.qemu
pkgs.qrencode
pkgs.ruby
pkgs.silver-searcher  # 注意: 不是 silversearcher-ag
pkgs.smartmontools
pkgs.sqlite          # 注意: 不是 sqlite3
pkgs.sysstat
pkgs.gnutar          # 注意: 不是 tar
pkgs.tcsh
pkgs.tigervnc
pkgs.traceroute
pkgs.trash-cli
pkgs.tree
pkgs.tzdata
pkgs.vnstat
pkgs.xclip
pkgs.xdotool
pkgs.xsel
pkgs.xvfb
pkgs.xz             # 注意: 不是 xz-utils
pkgs.zlib

# brew-only 工具（需确认 nixpkgs 有）
pkgs.d2
pkgs.dsq
pkgs.fnm
pkgs.gradle
pkgs.jadx
pkgs.jj
pkgs.llama-cpp
pkgs.mise
pkgs.oci-cli
pkgs.radare2
pkgs.shaderc
pkgs.valgrind
pkgs.yt-dlp
pkgs.z3
```
