# 加密环境变量备份

本目录保存可迁移的环境变量快照。仓库只包含 age 公钥、允许列表和密文；**age 私钥不进入 Git**。

## 当前快照

- 允许列表：118 个稳定变量名。
- 已加密：112 个变量。
- 采集时缺失：`ALL_PROXY`、`MARKET_CLIENT_SECRET`、`all_proxy`、`github_token`、`http_proxy`、`https_proxy`。
- 缺失项来自注释、条件分支或命令替换；采集器不会执行 shell，也不会猜测其值。
- 采集优先级：当前进程环境、shell/env 文件的静态赋值与受限 `$VAR` 展开、systemd user 环境、systemd unit 静态 `Environment=`。

## 文件

| 文件 | 是否入库 | 用途 |
|---|---|---|
| `age-recipient.txt` | 是 | age 公钥 |
| `environment.allowlist` | 是 | 只包含变量名，定义备份范围 |
| `environment.json.age` | 是 | 加密 JSON 快照 |
| `~/.config/age/key.txt` | 否 | 私钥，权限 `0600`，目录 `0700` |

`.gitignore` 排除 `.env`、明文 JSON/env、私钥、Python 缓存和临时文件。不要把解密后的加载文件复制回仓库。

## 更新快照

在仓库根运行：

```bash
python3 -I _tools/env_backup.py --allow-missing --verify
```

- `--allow-missing` 将缺失变量名写入密文并继续；不加时缺任何变量都会失败。
- `--verify` 在正式写入前做一次 age 加密/解密往返，并逐值比较。
- 明文只存在于内存和管道中，不写明文临时文件。
- 如果机器没有 age，工具会尝试 `nix shell nixpkgs#age --command ...`；也可用 `--age /path/to/age` 指定可执行文件。

## 校验与预览还原

```bash
python3 -I _tools/env_restore.py --check
python3 -I _tools/env_restore.py --output-dir /tmp/nix-config-env-preview
bash -n /tmp/nix-config-env-preview/environment.env
```

`--check` 只解密并校验，不打印值、不写文件。`--output-dir` 生成权限为 `0600` 的 shell/systemd 加载文件，供迁移前检查。

## 正式还原

新机器需先具备 Python 3，以及 age 或 Nix（工具可用 `nix shell nixpkgs#age` 临时获取 age）。若只需迁移软件、暂不加载环境变量，可显式使用 `--skip env`。

```bash
bash restore.sh --only env
# 或全量还原时，env 是第 1/14 阶段，先于软件安装
bash restore.sh --only env --dry-run
```

`env_restore.py --install` 会写入：

- `~/.config/nix-config/environment.env`：shell 加载文件，权限 `0600`。
- `~/.config/environment.d/90-nix-config.conf`：systemd user 环境文件，权限 `0600`。
- `~/.zshenv`：仅添加 `# >>> nix-config environment >>>` 到 `# <<< nix-config environment <<<` 的托管块；重复执行保持一块。
- 首次修改已有 `.zshenv` 前，备份到 `~/.config/nix-config/zshenv.before-env`。

还原脚本随后在当前进程中加载该环境文件，使后续安装命令能使用代理和凭据。工具不会自动重启 systemd user 服务；需要新环境的已有服务必须另行确认并重启。

## 迁移到新机器

1. 克隆仓库。
2. 把旧机器的 `~/.config/age/key.txt` 安全复制到新机器同一路径，设置目录 `0700`、文件 `0600`。
3. 运行 `python3 -I _tools/env_restore.py --check`。
4. 运行 `bash restore.sh --only env` 或全量还原。
5. 对需要新环境的服务单独执行 `systemctl --user daemon-reload` 并重启对应服务。

如果私钥丢失，现有密文无法解密；必须从旧机器或离线备份恢复私钥。**密文入库不等于私钥安全，也不替代离线备份。**

## 故障排查

- `age private key not found`：私钥不在仓库中，按迁移步骤恢复。
- `age failed`：检查 age 是否可用、密文是否损坏、私钥是否匹配公钥。
- `allowlist/snapshot drift`：允许列表与密文覆盖范围不一致；重新采集或恢复匹配版本。
- 缺失变量：查看快照的 `missing` 列表；确认来源后更新允许列表并重新采集。
- 敏感值不要粘贴到日志、issue 或聊天中。
