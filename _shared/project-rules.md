# Project Rules - nix-config

本文件保存稳定约束；临时任务状态写回对应产物，不写在入口。

## Boundaries

- 面向单台 Ubuntu `x86_64-linux` 服务器，不是 NixOS 系统配置，也不是多机配置框架。
- `flake.nix` 与 `home.nix` 是声明式层；`snapshots/` 是运行态层。不得用快照反向覆盖声明式配置。
- `package-mapping.md` 是 2026-07-27 的参考快照。迁移前必须核对当前 `home.nix` 与对应包管理器，不能直接执行“待添加”清单。
- `restore.sh` 会安装软件并可能调用 `sudo`；`verify.sh` 只读取环境；刷新脚本会覆盖已有快照。
- 不提交、不推送、不删除、不重排快照，除非任务明确授权。保留已有未提交改动。

## Paths and commands

- 所有命令从仓库根运行：`bash restore.sh`、`bash verify.sh`、`bash snapshots/refresh-snapshots.sh`。
- `restore.sh` 与 `verify.sh` 自行 `cd` 到脚本目录，可从任意工作目录调用。
- `refresh-snapshots.sh` 自行 `cd` 到 `snapshots/`，因此相对输出落在快照目录。
- 新增运行文件时优先放现有逻辑归属目录，不为目录编号改动路径。
- Repowise 自动管理段位于 `AGENTS.md` 的 `REPOWISE_AGENTS` 标记之间，只读；Claude 入口 `.claude/CLAUDE.md` 只保留 `@AGENTS.md`。

## Snapshot conventions

- `snapshots/conda/*.yaml` 一份对应一个环境，文件名是还原时的环境名。
- Conda YAML 只保存可迁移元数据：`name` 与文件 basename 一致，不保存源机器的绝对 `prefix`。导出先写临时文件，成功且非空才替换。
- `snapshots/docker-compose/*.yml` 保留源文件内容，供审计与手工恢复；compose 内相对挂载路径仍相对原始 compose 文件，不能假定在快照目录直接运行。单文件项目为 `<project>.yml`，多文件为 `<project>__NN-<原basename>.yml`，`MANIFEST.tsv` 记录项目、源路径和备份顺序。
- `*.txt` 是包管理器原始输出或简单派生列表，不统一转换成新 schema。
- `home.nix` 内的大段注释是历史清单，不是生效包集合；判断安装状态看生效表达式与当前快照。

## Verification semantics

- `restore.sh` 统一 14 段编号；环境变量第 1 阶段失败即停止，后续安装失败会累计并继续独立阶段，最终有失败返回 1，全部成功或跳过返回 0，参数错误返回 2。
- `verify.sh` 通过 `_tools/verify_env.py` 做内容级对账。缺失或版本不一致返回 1；额外项和人工核对项返回 0，但会明确标注。
- `verify.sh` 先用 `_tools/env_restore.py --check` 校验 age 快照；损坏、缺密钥或允许列表漂移直接失败，不打印值。
- 环境变量备份按 `secrets/environment.allowlist` 采集；明文、私钥和解密加载文件永不入库，只允许公钥、允许列表和 `.age` 密文提交。
- 采集器不执行 shell；只解析静态赋值和受限 `$VAR` 展开。命令替换、条件分支和注释中的值不会猜取。
- pip editable、Go 包名与二进制名映射属于人工核对项；`conda-envs.txt` 当前混有名称、路径和重复 `base`，需重新采集后才能自动对账。
- 对账结果不是环境完全一致的证明；私有仓库、系统服务和文件内容不在自动比较范围内。

## Known issues

- `restore.sh` 的 `--only`/`--skip` 只匹配对应段落，不表示任意组合都完整。
- `refresh-snapshots.sh` 按 basename 从环境路径生成 YAML，不同 root 下同名环境仍可能互相覆盖。
- `conda-envs.txt` 当前混有名称、绝对路径和重复 `base`，`mamba-envs.txt` 也可能只含路径；混合格式会标为 `manual`，需重新采集后再自动对账。
- 快照可能包含私有仓库地址、服务配置与路径。对外发布或分享前需人工检查敏感信息。

## Verification

- `bash -n restore.sh verify.sh snapshots/refresh-snapshots.sh` 检查 Shell 语法。
- `python3 -I _tools/test_verify_env.py` 运行对账离线测试。
- `python3 -I _tools/test_env.py` 运行环境变量离线测试。
- `python3 -I _tools/env_restore.py --check` 校验正式密文，不写文件、不打印值。
- `python3 -I _tools/check_links.py` 检查新增契约的链接与输入路径。
- `bash _tools/backup-compose.sh <projects.tsv> <output-dir>` 可单独测试 compose 备份。
- 环境验证命令具有只读性，但可能调用本机包管理器；不要为整理任务运行真实刷新或还原。
