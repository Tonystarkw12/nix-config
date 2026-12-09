# nix-config - 采集、还原与对账

本仓不是知识流水线，而是软件环境备份：实时系统是输入，快照是产品，`restore.sh` 重放，`verify.sh` 对账。编号仅表示依赖顺序，不要求搬动现有文件。

| Step | Job | Contract |
|---|---|---|
| 01 capture | 采集当前系统状态，覆盖声明式层以外的包管理器与服务 | `snapshots/refresh-snapshots.sh` 文件头与 `_shared/project-rules.md` |
| 02 restore | 从快照重放环境；按 `--only` / `--skip` 选择层 | `restore.sh` 参数、`_shared/project-rules.md` |
| 03 verify | 比较当前环境与快照 | `verify.sh` 文件头与下方限制 |

## Inputs

- Working (capture): 当前 Linux 主机的软件环境、用户目录、包管理器、Docker 与 systemd 状态。
- Reference (every run): `_shared/project-rules.md`。
- Working (restore): `snapshots/` 下已有快照，以及 `secrets/environment.json.age`（环境阶段需要仓库外私钥）。
- Working (verify): `snapshots/`、`secrets/environment.json.age` 与当前已安装环境。

Do NOT load: `_shared/` 以外未指定的历史运行数据、其他机器的私有配置、完整 conda 环境目录。仅在定位具体问题时读取单个快照。

## Process

1. 先读 `_shared/project-rules.md`；缺输入、权限不足或目标机器身份不明时停止。
2. 从仓库根执行 `bash snapshots/refresh-snapshots.sh`；仅显式要求时加 `--conda-yaml`。
3. 真实还原前执行 `bash restore.sh --dry-run` 检查命令，再按授权范围运行 `bash restore.sh`；env 阶段最先执行，失败即停止后续安装。
4. 还原或采集后执行 `bash verify.sh`，结合 `git diff -- snapshots/` 检查快照变化。
5. 环境变量变更执行 `python3 -I _tools/env_backup.py --allow-missing --verify`；不得把明文或私钥写入仓库。
6. 文档或契约改动后执行 `python3 -I _tools/check_links.py`。

## Outputs

- 采集：`snapshots/*.txt`、`snapshots/conda/*.yaml`、`snapshots/docker-compose/*.yml`。
- 环境变量采集：`secrets/environment.json.age` 密文；只允许公钥、允许列表和密文入库。
- 还原：目标机器上的软件环境变化；本仓不保证生成独立产物。
- 对账：终端中的成员与版本差异报告，区分缺失、额外、版本变化和人工核对项。

## Check

- 采集：人检查 `git diff -- snapshots/`，确认变化属于预期，且没有意外删除环境或 compose 文件。
- 还原：`bash verify.sh` 无意外缺失或版本变化；额外项与人工核对项单独报告，不构成完全一致证明。
- 环境变量：`python3 -I _tools/env_restore.py --check` 通过；私钥与明文不在 Git 差异中。
- 文档：`python3 -I _tools/check_links.py` 退出码为 0。
- 声明式配置：根据任务运行 `nix flake check`；真实 `home-manager switch` 需单独授权。
