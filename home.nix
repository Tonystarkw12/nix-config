# Nix Home Manager 配置 — 全量服务器软件状态快照
#
# 生成日期: 2026-06-17
# 系统: Ubuntu 22.04/24.04 (非 NixOS, standalone home-manager)
# 架构: x86_64-linux
# 快照范围:
#   - apt 手动安装:   523 包
#   - linuxbrew:      278 formula + 3 cask
#   - pip (global):   333 包
#   - pipx:           10 包
#   - npm -g:         54 包
#   - cargo install:  4 包
#   - conda 环境:     120+ 个
#
# 使用方法:
#   1. 安装 Nix: https://nixos.org/download/
#   2. 安装 home-manager: https://nix-community.github.io/home-manager/
#   3. home-manager switch --flake .#tony
#
# 结构说明:
#   § A  - 用户 / 系统基础 (home.stateVersion, username, ...)
#   § B  - 已 Nix 化 的 programs (git, zsh, tmux, starship, bat, ...)
#   § C  - home.packages 中直接可用的 Nix 包 (对应 apt/brew 的 CLI 工具)
#   § D  - 注释块: APT 手动安装完整清单 (可搜索迁移候选)
#   § E  - 注释块: Linuxbrew formula + cask 完整清单
#   § F  - 注释块: pip 全局包清单
#   § G  - 注释块: pipx 包清单
#   § H  - 注释块: npm 全局包清单
#   § I  - 注释块: cargo install 包清单
#   § J  - 注释块: conda/mamba 环境清单
#
# 迁移原则:
#   - CLI 工具 → 用 Nix 直接装 (home.packages / programs.xxx.enable)
#   - GUI 桌面应用 (Chrome/Obsidian/微信等) → 保留 apt/flatpak, 注释记录
#   - 服务 (docker/postgresql/redis/nginx) → 用 Nix 管理或保留 systemd
#   - Python/Rust/Node 工具链 → Nix 管理运行时, 包用 pip/cargo/npm
#   - CUDA / NVIDIA 驱动 → 系统层, 不在 home-manager 管理

{
  config,
  pkgs,
  lib,
  ...
}:

let
  # 稳定通道 + unstable 叠加, 兼顾稳定性和最新工具
  unstable = import (fetchTarball "https://ghproxy.201014.xyz/https://github.com/NixOS/nixpkgs/archive/nixpkgs-unstable.tar.gz") {
    config = { allowUnfree = true; };
  };
in
{
  # ============================================================
  # § A. 用户 / 系统基础
  # ============================================================
  home.username = "tony";
  home.homeDirectory = "/home/tony";
  home.stateVersion = "25.11";
  programs.home-manager.enable = true;
  nixpkgs.config.allowUnfree = true;

  # 国内镜像：清华 TUNA 优先；缺少对应镜像时使用稳定国内服务。
  nix.settings = {
    substituters = [
      "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store"
      "https://cache.nixos.org"
    ];
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypb0bMMS9s8rVgM49trNQq0="
    ];
  };

  home.sessionVariables = {
    HOMEBREW_API_DOMAIN = "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api";
    HOMEBREW_BOTTLE_DOMAIN = "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles";
    HOMEBREW_BREW_GIT_REMOTE = "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git";
    HOMEBREW_CORE_GIT_REMOTE = "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git";
    PIP_INDEX_URL = "https://pypi.tuna.tsinghua.edu.cn/simple";
    UV_DEFAULT_INDEX = "https://pypi.tuna.tsinghua.edu.cn/simple";
    npm_config_registry = "https://registry.npmmirror.com";
    YARN_NPM_REGISTRY_SERVER = "https://registry.npmmirror.com";
    BUN_CONFIG_REGISTRY = "https://registry.npmmirror.com";
    RUSTUP_DIST_SERVER = "https://rsproxy.cn";
    RUSTUP_UPDATE_ROOT = "https://rsproxy.cn/rustup";
    GOPROXY = "https://goproxy.cn,direct";
  };

  xdg.configFile."pip/pip.conf".text = ''
    [global]
    index-url = https://pypi.tuna.tsinghua.edu.cn/simple
  '';

  xdg.configFile."uv/uv.toml".text = ''
    default-index = "https://pypi.tuna.tsinghua.edu.cn/simple"
  '';

  xdg.configFile."cargo/config.toml".text = ''
    [source.crates-io]
    replace-with = "rsproxy-sparse"

    [source.rsproxy-sparse]
    registry = "sparse+https://rsproxy.cn/index/"
  '';

  xdg.configFile."conda/condarc".text = ''
    channels:
      - defaults
    show_channel_urls: true
    default_channels:
      - https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/main
      - https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/r
      - https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/msys2
    custom_channels:
      conda-forge: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
      pytorch: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
      nvidia: https://mirrors.sustech.edu.cn/anaconda-extra/cloud
  '';

  # ============================================================
  # § B. 已 Nix 化的 programs (home-manager 原生支持)
  # ============================================================

  # -- Shell & 终端 --
  programs.zsh = {
    enable = true;
    # oh-my-zsh = { enable = true; theme = "robbyrussell"; };
  };
  programs.tmux = { enable = true; };
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
  };
  programs.bat.enable = true;
  programs.eza.enable = true;
  programs.fzf.enable = true;
  programs.jq.enable = true;
  programs.ripgrep.enable = true;
  programs.fd.enable = true;
  programs.btop.enable = true;
  programs.zoxide.enable = true;     # 智能 cd
  programs.htop.enable = true;       # 保留 htop 备选

  # -- 版本控制 --
  programs.git = {
    enable = true;
    lfs.enable = true;
    extraConfig.url = {
      "https://ghproxy.201014.xyz/https://github.com/".insteadOf = [
        "https://github.com/"
        "http://github.com/"
        "git://github.com/"
      ];
      "https://ghproxy.201014.xyz/https://raw.githubusercontent.com/".insteadOf = "https://raw.githubusercontent.com/";
      "https://ghproxy.201014.xyz/https://codeload.github.com/".insteadOf = "https://codeload.github.com/";
    };
    # userName = "tony";
    # userEmail = "...";
  };
  programs.gh.enable = true;         # GitHub CLI

  # -- 编辑器 --
  programs.vim.enable = true;
  programs.neovim = {
    enable = true;
    package = unstable.neovim-unwrapped;
  };

  # -- 编程语言运行时 (Nix 管理版本) --
  programs.nodejs = {
    enable = true;
    package = pkgs.nodejs_22;
  };
  programs.go = {
    enable = true;
    package = pkgs.go_1_26;
  };
  programs.rustup.enable = true;
  programs.python3 = {
    enable = true;
    package = pkgs.python312;
  };

  # ============================================================
  # § C. home.packages — CLI 工具 / 开发工具 / 系统工具
  # ============================================================
  home.packages = with pkgs; [

    deno

    # ---------- 容器 & 编排 ----------
    docker
    docker-compose
    kubectl
    kubernetes-helm
    cloudflared

    # ---------- 构建 / 编译工具链 ----------
    cmake
    binutils
    gcc
    gnumake
    clang
    llvm
    pkg-config
    autoconf
    automake
    libtool
    bison
    flex
    m4
    gperf
    swig

    # ---------- 开发辅助 (lazy* 系列) ----------
    lazygit
    lazydocker
    lazysql
    yazi                # 终端文件管理器 (替代 ranger)
    ranger              # ranger-fm 也装了, 保留
    direnv
    tldr

    # ---------- 磁盘 / 文件 / 系统 ----------
    duf
    dust
    ncdu
    procs               # 现代 ps
    bottom              # 另一 btm 系监控
    nvitop              # GPU 监控
    htop
    btop
    lm_sensors
    pciutils
    usbutils
    file                # 文件类型检测
    tree                # 目录树
    lsof                # 打开文件列表
    plocate             # 快速 locate
    psmisc              # pstree/killall/fuser
    hwinfo              # 硬件信息
    smartmontools       # 硬盘 SMART
    sysstat             # iostat/sar
    vnstat              # 网络流量统计
    ethtool             # 网卡工具
    inotify-tools       # 文件系统事件
    mtr                 # 网络诊断 (traceroute+ping)
    traceroute
    gocryptfs           # 加密文件系统
    fuse3               # FUSE 支持

    # ---------- 网络 ----------
    curl
    wget
    aria2
    nmap
    tcpdump
    mosh
    socat
    iperf3
    rsync
    rclone
    lftp
    miniupnpc           # UPnP
    ipmitool            # IPMI 远程管理
    chrony              # NTP 时间同步

    # ---------- 压缩 ----------
    zip
    unzip
    p7zip
    zstd
    lz4
    xz

    # ---------- 文本 / 文档 ----------
    jq
    yq
    sd                  # sed 替代
    dos2unix
    poppler             # pdftotext 等
    pandoc
    tesseract
    gnuplot
    imagemagick
    ffmpeg

    # ---------- 数据库客户端 ----------
    postgresql          # psql
    mysql-client
    redis
    sqlite

    # ---------- 安全 / 加密 ----------
    openssl
    gnupg
    pass
    age
    sshpass
    clamav              # 杀毒扫描

    # ---------- Shell / 系统工具 (从 apt 迁移) ----------
    gnugrep             # 注意: 不是 grep
    gnutar              # 注意: 不是 tar
    gawk
    gzip
    less
    dash                # POSIX shell
    tcsh
    hostname
    tzdata
    ncurses
    patch
    fakeroot
    expect              # 自动化交互
    maim                # 截图
    xclip               # 剪贴板
    xsel
    xdotool             # X 自动化
    xvfb                # 虚拟帧缓冲
    mcrypt
    musl
    zlib

    # ---------- 编程语言 / 开发工具 ----------
    ruby                # Ruby 运行时
    php                 # PHP 运行时
    sqlite              # sqlite3 CLI
    qemu                # 虚拟化
    qrencode            # 二维码生成
    silver-searcher     # ag (the silver searcher)
    tigervnc            # VNC
    msmtp               # 邮件发送

    # ---------- brew-only 工具 (迁移到 nix) ----------
    d2                  # 图表 DSL
    dsq                 # 数据集 SQL
    fnm                 # Node 版本管理
    gradle              # Java 构建
    jadx                # Java 反编译
    jj                  # VCS (Jujutsu)
    llama-cpp           # LLM 推理
    mise                # 多语言版本管理
    oci-cli             # Oracle Cloud CLI
    radare2             # 逆向工程
    shaderc             # Shader 编译器
    valgrind            # 内存分析
    yt-dlp              # 视频下载
    z3                  # SMT 求解器

    # ---------- nix profile → home.nix 声明式迁移 ----------
    atuin               # shell history
    bfs                 # 广度优先 find
    certbot             # SSL 证书
    cfssl               # TLS 工具
    chromium            # 浏览器
    croc                # 文件传输
    dart                # Dart SDK
    dolt                # 数据库
    eget                # 二进制下载器
    emacs               # 编辑器
    fff                 # 文件管理器
    flare               # Signal 客户端
    flow                # Meta 类型检查
    fq                  # 二进制数据工具
    fresh-editor        # 编辑器
    glab                # GitLab CLI
    harper              # 英语语法检查
    helix               # 编辑器
    igrep               # 交互式 grep
    jenkins             # CI/CD
    lsd                 # ls 替代
    mgrep               # grep 工具
    miktex              # LaTeX
    notify              # 通知工具
    ntfy                # 通知服务
    nushell             # Shell
    paru                # AUR 助手
    rig                 # R 版本管理
    rmux                # tmux 工具
    superfile           # 文件管理器
    xlsx2csv            # Excel 转 CSV
    zellij              # 终端复用器

    # ---------- 其他 brew 中有、apt 中有, 直接 Nix 化 ----------
    fd
    ripgrep
    bat
    eza
    fzf
    jq
    btop
    starship
    glow                # markdown 预览
    chafa               # 终端图片
    timg
    neofetch
    cmatrix
    sl                  # steam-locomotive 小玩具
    figlet
    cowsay
    hexyl               # hex 查看器
    tokei               # 代码统计
    hyperfine           # 命令 benchmark
    watchexec
    just                # 现代 make

    # ---------- Python 工具 (pipx 装的, Nix 化) ----------
    poetry              # pipx: poetry
    (python312Packages.ipython)

    # ---------- Rust 工具 (cargo install 装的, Nix 化) ----------
    himalaya            # cargo: himalaya 邮件客户端
  ];

  # ============================================================
  # § D. Shell 别名
  # ============================================================
  programs.zsh.shellAliases = {
    ll   = "eza -l --icons";
    la   = "eza -la --icons";
    lt   = "eza -T --icons";
    cat  = "bat";
    df   = "duf";
    du   = "dust";
    htop = "btop";
    ps   = "procs";
  };

  # ============================================================
  # § E. 服务 / GUI / 驱动 / 系统层 — 不通过 home-manager 管理
  #    在新机器上需要手动 apt/flatpak 安装, 清单如下便于还原
  # ============================================================
  #
  # ── E.1 GUI 桌面应用 (apt/flatpak) ──
  #   google-chrome-stable   chromium-browser   chromium-chromedriver
  #   firefox                mpv                flameshot
  #   obsidian               draw.io            stacer
  #   terminator             xpra               xrdp
  #   sogoupinyin            fcitx              fcitx-pinyin
  #   cherrystudio           clawx              dockey
  #   picgo                  karing             utools
  #   notion-cli             nomachine          open-akita-desktop
  #   spark-store            linglong-installer linglong-bin
  #   1password-cli          ngrok              pass
  #
  # ── E.2 服务 (systemd) ──
  #   docker-ce  docker-compose  nginx-extras  apache2
  #   postgresql (15/17+postgis/18+postgis)  redis  mysql-client
  #   samba  pure-ftpd  openssh-server  nfs-kernel-server
  #   cockpit  supervisor  targetcli-fb  x2goserver  mosh
  #
  # ── E.3 GPU / CUDA (系统级, apt 装) ──
  #   cuda-toolkit-13-0  cuda-compiler-12-1  cuda-nvprof-12-1
  #   cudnn (8.9.7 for 22.04 / 9.21 for 24.04)
  #   nvidia-utils-580-server  nvidia-container-toolkit
  #   nvidia-cuda-toolkit
  #
  # ── E.4 编译工具链 (系统级多版本) ──
  #   gcc-{9,11,14}  g++-{9,11,14}  gfortran-{9,14}
  #   clang-20  clangd-20  lld-20  lldb-20
  #   openjdk-{17,21}  php  php5.6-*  ruby
  #   openmpi-bin  texlive  texlive-latex-base/recommended
  #
  # ── E.5 其他 apt 手动包 (分类摘录) ──
  #   虚拟化:  qemu-system-x86  libvirt-daemon-system  virt-manager
  #            apptainer  flatpak  udevil
  #   输入法:  sogoupinyin  fcitx  fcitx-pinyin
  #   字体:    fonts-noto-cjk  fonts-noto-color-emoji  font-fira-code-nerd-font
  #            fonts-ipafont-gothic  fonts-wqy-zenhei  windows10-icons
  #   网络诊断: wireshark-common  tcpdump  mtr  iftop  iptraf-ng  arp-scan  bmon
  #   文件/存储: mergerfs  btrfs-progs  xfsprogs  gocryptfs  davfs2  cifs-utils
  #   安全:    clamav  clamav-daemon  fail2ban  ipset  iptables  pass
  #   远程:    x2goserver  xpra  xrdp  freerdp3-x11  nomachine  tigervnc
  #   IPMI:    freeipmi  ipmitool  msr-tools
  #   其它 CLI: bc  tree  file  lsof  plocate  ncdu  expect  timg  maim  glow

  # ============================================================
  # § F. Linuxbrew 完整清单 (278 formula + 3 cask)
  #    Nix 已覆盖大部分; 剩余 brew-only 工具按需追加到 home.packages
  # ============================================================
  #
  # formula (已选 Nix 覆盖不到的、值得 Nix 化的):
  #   agent-browser   aliyun-cli   archon    asdf       bindgen
  #   cbindgen        chrome-devtools-mcp  clisp     d2         dsq
  #   fnm             frpc         ggml      git-flow-next
  #   gradle          gradle-completion   hdrhistogram_c  helm
  #   help2man        homeassistant-cli   jadx        jj
  #   letta-code      llama.cpp    llmfit    mano-cua   maven
  #   merve           mesheryctl   mint      mise       multica
  #   ncmdump         obsidian-cli oci-cli   pkgx       procs
  #   radare2         rtk          shaderc   tea        usage
  #   valgrind        webdav       x-cli     xonsh      yazi
  #   yt-dlp          z3           zeroclaw  zimfw
  #
  # cask:
  #   1password-cli   font-fira-code-nerd-font   ngrok

  # ============================================================
  # § G. pip 全局包清单 (333 个, base python 3.x)
  #    Python 包不建议 Nix 化, 用 pipx / conda 管理。
  #    此处列出核心包, 完整清单见 nix-config/snapshots/pip-freeze.txt
  # ============================================================
  #
  # ── AI / LLM ──
  #   anthropic==0.86.0  openai==2.28.0  transformers==5.12.0
  #   torch==2.11.0       langchain-core==1.2.20  langchain-openai==1.1.11
  #
  # ── 科学计算 ──
  #   numpy==2.2.6   pandas==2.3.3   scipy==1.15.3   matplotlib==3.10.9
  #   biopython==1.86
  #
  # ── NMR 专业 ──
  #   nmrglue==0.11  bruker-lark==0.2.0 (editable /home/tony/pp2ast)
  #   bruker-nmr-api==2.1.0  topspincli==0.1.0 (editable /home/tony/topspincli)
  #   AmberUtils==21.0
  #
  # ── Web / 爬虫 / 工具 ──
  #   aiohttp  beautifulsoup4  requests  pydantic  cryptography  bcrypt
  #   ast-grep-cli==0.42.3
  #
  # 完整 freeze:  /home/tony/nix-config/snapshots/pip-freeze.txt
  # (bun 脚本 dump, 333 行)

  # ============================================================
  # § H. pipx 包清单 (10 个, 用 pipx 独立环境)
  # ============================================================
  #
  #   code-review-graph==2.3.2    crewai==1.9.3           dataclaw==0.3.2
  #   magika==1.0.2               mcp2cli==1.6.0          poetry==2.3.2
  #   ranger-fm==1.9.4            sglang==0.5.8.post1
  #   sherlock-project==0.16.0    zotero-cli==0.3.0
  #
  # 还原命令:
  #   pipx install code-review-graph==2.3.2
  #   pipx install crewai==1.9.3
  #   pipx install dataclaw==0.3.2
  #   pipx install magika==1.0.2
  #   pipx install mcp2cli==1.6.0
  #   pipx install poetry==2.3.2
  #   pipx install ranger-fm==1.9.4
  #   pipx install sglang==0.5.8.post1
  #   pipx install sherlock-project==0.16.0
  #   pipx install zotero-cli==0.3.0

  # ============================================================
  # § I. npm 全局包清单 (54 个, 安装于 /home/tony/.openagents/nodejs)
  # ============================================================
  #
  # ── 核心 AI CLI ──
  #   @anthropic-ai/claude-code   @qwen-code/qwen-code
  #   @google/gemini-cli          @openai/codex
  #   @colbymchenry/codegraph     @agentmemory/agentmemory
  #   @getpaseo/cli               @geminilight/mindos
  #
  # ── PAI / PI 生态 ──
  #   @devkade/pi-plan            @juanibiapina/pi-extension-settings
  #   @juanibiapina/pi-powerbar   @plannotator/pi-extension
  #   @tmustier/pi-ralph-wiggum   @tmustier/pi-raw-paste
  #   @tmustier/pi-usage-extension  @victor-software-house/pi-curated-themes
  #   pi-add-dir  pi-ask-user  pi-btw  pi-claude-cli  pi-interactive-shell
  #   pi-mcp-adapter  pi-prompt-template-model  pi-simplify  pi-slopchop
  #   pi-subagents  pi-terminal-theme  pi-themes  pi-web-access
  #
  # ── 其他 ──
  #   @actalk/inkos  @open-dy/cloud-cli  @opengame/opengame  @rpamis/comet
  #   @shareai-lab/kode  @wenyan-md/cli  9router  ai-cli  bailian-cli
  #   cc-connect  claude-md-viewer  ecc-universal  eff-u-code  gnhf
  #   infsh  llm-wiki  oh-my-codex  ruflo  skillhub  task-master-ai
  #   uipro-cli  weather-ct
  #
  # 还原命令:
  #   npm install -g <pkg>@latest   (逐一)
  #   或直接同步 /home/tony/.openagents/nodejs 目录

  # ============================================================
  # § J. cargo install 包清单 (4 个)
  # ============================================================
  #
  #   deepseek-tui          # deepseek TUI 主程序
  #   deepseek-tui-cli      # deepseek TUI CLI
  #   himalaya              # 终端邮件客户端 (已 Nix 化到 home.packages)
  #   sivtr                 # ?
  #
  # 还原命令 (himalaya 除外, Nix 已装):
  #   cargo install deepseek-tui deepseek-tui-cli sivtr

  # ============================================================
  # § K. conda / mamba 环境清单 (120+ 个)
  #    conda 环境不建议 Nix 化。保留环境名清单便于在新机器用 conda env export 还原。
  #    每个环境的 environment.yaml 建议单独导出到 nix-config/snapshots/conda/<env>.yaml
  # ============================================================
  #
  # ── anaconda3/envs (17) ──
  #   base  crewai  evalscope  fastcode  jsonparser  langchain  langextract
  #   matlab  nmrsim  pdfplumber  pdfskill  postgrel  sglang  spinsim
  #   vllm  wolfram  modelscope  paddleocr
  #
  # ── .conda/envs (2) ──
  #   modelscope  paddleocr
  #
  # ── .local/share/mamba/envs (100+) ──
  #   agency-swarm  agentreach  ai_scientist  aipy  airllm  aisuite  amber
  #   ansible  antlr  argilla  asievolver  axolotl  bilibilirag  biomni_e1
  #   boltz2  browser  bruker  chai_env  claw  clawwork  cocoindex  comfyui
  #   composio  copaw  crawl4ai  cua  dataclaw  deepagents  deeptutor
  #   distilabel  docling  gamma  graphify  hack  headroom  heretic  hindsight
  #   labclaw  labelstudio  langfuse  lark  latex  lean  litellm  liteparse
  #   llamafactory  lmstudio  magpie  maigret  markitdown  masfactory
  #   mempalace  mineru  nmragent  nodejs  ocr  odysseus  office  ollm  onyx
  #   openakita  openbb  opendatapdf  openmed  openspace  openterminal
  #   openviking  openwebui  optillm  pageindex  paperclaw  pdb  pdblib
  #   pdf2zh  personalive  pstp  pulse  pyjava  pymol  pyor  pypulseq  pytest
  #   quant_env  qutip  qwen-tts  r  raganything  rembg  research  scimage
  #   scrapegraphai  scrapling  sia  skills  sleepy  storyline  supervision
  #   tradingagents  treesitter  trl  turboquant  unimol  vibetrading  vina
  #   vnpy  voxcpm  vscodeextension  weknora  weknoraopenai  xiaohongshu
  #   xonsh  yolo  zotero
  #
  # 还原脚本:
  #   for env in <name>; do
  #     conda env create -n $env -f snapshots/conda/$env.yaml
  #   done
}
