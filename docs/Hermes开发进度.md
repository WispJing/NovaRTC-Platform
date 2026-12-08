# Hermes 开发检查点（压缩记录）

## 当前状态
- 首期业务代码、默认关闭配置、部署文件和使用说明已保存。
- 未编译、未运行任何测试/linters、未执行Compose校验或构建、未启动服务/容器。
- 用户要求不写测试方法：本轮新增的10个测试文件已移除；现有两处测试仅兼容新增构造参数，未新增方法。

## 已完成功能
1. **模型与搜索**：router/reply/escalate独立档案，联合参与/搜索/难度/澄清决策，严格JSON，有界HTTP/deadline，Tavily真实证据编号及引用、缓存、失败诚实降级。
2. **授权与控制**：配置群白名单、真实成员校验、平台管理员/明确委托经理，Mongo持久开关与隐私，HTTP暂停/被动开启/本人记忆/禁记忆/删除/清空。
3. **状态与可靠性**：Redis原子预算、直接/被动配额、去重、owner执行锁；共享群窗口带generation与最长等待；语义续问轮数、冷却、受限情绪。
4. **Mem0**：Docker私有服务+Qdrant，LLM和Embedding完整配置、来源/说话者隔离、写入幂等、代际/撤回屏蔽、异步物理清理，Java端口已接入。
5. **IM集成**：落库后异步调度、撤回事件；稳定Hermes消息ID/Mongo主键；发送前后核对来源（包括旧记忆）、群权限、generation、deadline和owner。
6. **部署整合**：Mem0/Qdrant已并入NovaRTC/docker/docker-compose.yml并默认启用（无profile）；移除独立compose；数据绑定docker/hermes/data，数据与私有.env忽略，示例/配置保留。
7. **env_file自动加载**：hermes-qdrant与hermes-memory改用`env_file: ./hermes/.env`，密钥/供应商配置不再走`${VAR:-}`插值（避免空值覆盖），启动无需`--env-file`；`.env`须含`QDRANT__SERVICE__API_KEY`且与`QDRANT_API_KEY`一致。Java `memory.base-url`默认修正为sidecar端口8088（客户端自动拼`/v1/...`）。
8. **配置以.env为准**：`application-hermes.yml` 移除全部明文密钥与型号默认值，改经 `spring.config.import: optional:file:.../docker/hermes/.env[.properties]` 与 Compose `env_file` 同源读取；三档LLM回落 `LLM_BASE_URL/LLM_API_KEY/LLM_MODEL`（endpoint自动补 `/chat/completions`），记忆Bearer回落 `MEMORY_API_KEY`、端口回落 `MEMORY_PORT`，机器人过滤名单回落 `BOT_SPEAKER_IDS`；`HERMES_*` 仍可分档覆盖，优先级为环境变量/`-D` > `.env` > 默认值。
9. **文档校准**：设计文档§13子包表与§14配置契约改为“实际落地类/真实yml键”；跨类调用签名（send/persistHermes/control锁/generation/escalationThreshold/WakeMode）静态核对一致。

## 静态评审修复
- 接续仅相关参与者+语义判断，不对全群窗口必回。
- 窗口绑定入队generation，停用再启用不能复活旧任务。
- 记忆来源发送前重新验证，避免旧来源在生成中撤回仍被引用。
- 隐私/清空采用独立控制锁、持久拒绝和operation token CAS，旧回调不能解除新屏蔽。
- 查询权限/来源校验失败时丢弃已部分加载的记忆；模型格式失败不发原JSON。
- 出站持久化后fence失败则标记撤回并清除未投递文本；不声称跨存储事务或端到端exactly-once。

## 已知首期边界
- 入站内存任务可在进程崩溃时丢失，未实现持久outbox或可靠投递确认。
- 调用额度是保守权重，不是供应商真实货币结算；需运维评审具体模型、费用和数据处理。
- Mem0单实例/单worker，按source/run隔离，不跨消息自动合并/更正；删除逻辑立即、物理异步，备份独立保留。
- 暂无管理页面/结构化@/流式/语音图片，前端兼容和真实运行验收尚未执行。
- 具体启用操作见NovaRTC/docs/Hermes使用说明.md；部署边界见NovaRTC/docker/hermes/README.md。

## 收尾
只进行源码和差异静态审阅，不引入测试方法，不启动任何验证进程。启用前操作者需填真实供应商、群白名单及密钥，完成隐私告知和隔离环境运行验收。
