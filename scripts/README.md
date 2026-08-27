# Scripts

本目录用于维护外层仓库的辅助脚本，主要负责同步内层五个 Git 仓库以及安装对应的 Git Hook。

## 文件说明

- `nested-repos.conf`：内层仓库配置清单，格式为 `目录名|远程地址|分支`，以 `#` 开头的行为注释
- `pull-nested-repos.sh`：Linux / macOS 下同步内层仓库
- `pull-nested-repos.bat`：Windows 下同步内层仓库，并显示执行过程
- `install-git-hooks.sh`：在外层仓库安装 Git Hook
- `install-git-hooks.bat`：Windows 下安装 Git Hook

## 同步行为

同步脚本会按 `nested-repos.conf` 逐项处理：

- 目录缺失时自动 `git clone`
- 目录存在时校正 `origin` 远程地址
- 工作区干净时执行 `git pull --ff-only origin <branch>`
- 有未提交改动时跳过，避免覆盖本地修改

## 常用命令

Linux:

```bash
bash scripts/pull-nested-repos.sh
bash scripts/install-git-hooks.sh
```

Windows:

```bat
scripts\pull-nested-repos.bat
scripts\install-git-hooks.bat
```

## 自动执行

安装 Hook 后，外层仓库执行 `git pull` 或 `git merge` 完成后，会通过 `.githooks/post-merge` 自动触发内层仓库同步。
