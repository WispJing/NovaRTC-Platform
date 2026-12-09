# Scripts

本目录用于维护外层仓库的辅助脚本，主要负责同步内层五个 Git 仓库以及安装对应的 Git Hook。

## 文件说明

- `migrate-mongo-message-assets.js`：使用 mongosh 迁移 MongoDB 消息中的历史资源地址，默认只预览

- `nested-repos.conf`：内层仓库配置清单，格式为 `目录名|远程地址|分支`，以 `#` 开头的行为注释
- `pull-nested-repos.sh`：Linux / macOS 下同步内层仓库
- `pull-nested-repos.bat`：Windows 下同步内层仓库，并显示执行过程
- `install-git-hooks.sh`：在外层仓库安装 Git Hook
- `install-git-hooks.bat`：Windows 下安装 Git Hook

## MongoDB 历史消息资源迁移

脚本处理当前连接数据库的 `message` 集合，转换 `sender_avatar_url` 和 `content_json` 中的 `imageUrl`、`fileUrl`、`videoUrl`、`audioUrl`，保留对象路径并加上桶名前缀。默认桶为 `novartc`；已有前缀的数据不会重复添加。完整 URL 仅处理明确列入 `MONGO_ASSET_ORIGINS` 且路径属于目标桶的地址，其余地址、含查询参数的 URL 和无效 JSON 会跳过并输出。脚本不迁移 MySQL、MinIO 文件或其他集合。

先备份数据库，并确认服务已部署兼容带桶名前缀的消息地址。使用目标数据库的连接 URI 运行，先预览并检查跳过项，然后设置写入开关执行；重复运行是安全的。脚本对每条记录采用原值匹配，避免覆盖运行期间的并发修改；有冲突时重新运行。

PowerShell 示例：

```powershell
$env:MONGO_ASSET_BUCKET = 'novartc'
$env:MONGO_ASSET_ORIGINS = 'http://localhost:9002,http://192.168.24.177:9002'
mongosh 'mongodb://localhost:27017/novartc' --file scripts/migrate-mongo-message-assets.js
$env:MONGO_ASSET_APPLY = '1'
mongosh 'mongodb://localhost:27017/novartc' --file scripts/migrate-mongo-message-assets.js
Remove-Item Env:MONGO_ASSET_APPLY
```

`MONGO_ASSET_ORIGINS` 必须按实际历史地址设置；未设置时只处理相对对象路径，不转换完整 URL。执行前确认连接数据库和桶名正确。

## 同步行为

同步脚本会按 `nested-repos.conf` 逐项处理：

- 目录缺失时自动 `git clone`
- 目录存在但为空（例如未初始化的 submodule）时删除空目录后 `git clone`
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

安装 Hook 后，外层仓库执行 `git pull` 或 `git merge` 完成后，会通过 `.githooks/post-merge` 自动触发内层仓库同步；Windows 下 Hook 会调用 `pull-nested-repos.bat`，Linux / macOS 下调用 `pull-nested-repos.sh`。`git pull` 没产生新的合并结果（Already up to date）或已被快进（Fast-forward）时没有新提交需要合并，Hook 不会执行；`git pull --rebase` 也不经过 post-merge，此时请手动运行同步脚本，或用 `git pull --no-rebase`。
