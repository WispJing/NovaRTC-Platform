# NovaRTC 消息可靠性实施方案

来源：[NovaRTC 项目成熟度评估 · 消息可靠性](./NovaRTC项目成熟度评估.md#1-消息可靠性)。基线日期：2026-12-16。范围：NovaRTC 服务端、NovaRTCWeb（Web 与 Tauri）。

目标：允许网络重传和重复投递，但同一逻辑消息只入库一次、每端只展示一次。客户端异常退出后能恢复待发消息，服务端中断后能继续分发，离线设备上线后能补齐可见消息。服务端已保存不等于对方已收到。

## 1. 实施时必须更新进度

**每次按本方案实施时，必须在同一次变更中更新第 3 节对应条目，明确哪些部分已实现、哪些仍未完成，并记录代码位置和验证结果。** 不得仅在提交信息或对话中说明。实施前先对照当前代码核实基线，复用已有能力。

- 状态：`未实现` → `部分实现` → `已实现（待验收）` → `已验收`。代码完成和故障验收分开记录；未实际验证不得标为已验收。
- 只完成部分平台、消息类型或链路时，拆行或注明范围和剩余项。例如：`部分实现：Web 已落盘，Tauri 恢复待验证，跨标签页抢占未实现`。
- 每次记录日期、编号、变更范围、代码链接、验证命令或手工场景、结果与遗留问题。同步更新第 5 节验收表。发现回归时回退对应状态并记录原因。
- 下文接口、字段和重试参数均为建议设计，不代表已经上线。实际实现有调整时同步修订本文。

## 2. 已有能力与边界

以下为代码核对结果，不代表已完成故障验收。

| 能力 | 当前实现 | 边界 |
|---|---|---|
| 发送标识与有限重试 | [待发执行器](../NovaRTCWeb/src/im/messageOutbox.js) 使用 localId 作为 clientMessageId，持久化原帧与重试预算 | 超时不等于失败；查询异常时保留结果未知，不盲目重发 |
| 幂等入库 | [消息持久化](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/impl/MessagePersistenceServiceImpl.java#L73-L120) 使用认证发送者与客户端 ID 生成 MongoDB 文档 ID，校验请求指纹，生成 messageId 和 chatSeq | [能力协商](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/netty/UserAuthHandler.java#L96) 仅保证同一集合内的持久化去重；重试不能改变原始内容和时间戳 |
| 服务端确认与实时分发 | [消息处理](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/netty/MessageHandler.java#L100-L124) 首次入库后回显并抢占分发任务，重复请求只回显 | 分发前宕机依靠 MongoDB 任务恢复，不依赖发送者重试；交接成功不等于设备已送达 |
| 消息合并、已读与重连 | [聊天状态管理](../NovaRTCWeb/src/stores/chat.js) 已有历史合并、单聊已读回执、本人多端已读增量与重连补偿 | 仍需验证设备独立同步、乱序、异常恢复；已读不能代替设备送达确认 |

## 3. 分阶段实施清单（持续维护）

| 编号 | 优先级 | 工作项 | 实施状态 | 已实现部分 / 剩余工作及证据 |
|---|---|---|---|---|
| 1.1 | P0 | 客户端 Outbox 持久化 | 已实现（待验收） | [Web IndexedDB](../NovaRTCWeb/src/platform/web/outbox.js)、[桌面适配器](../NovaRTCWeb/src/platform/desktop/outbox.js) 与 [SQLite 事务](../NovaRTCWeb/src-tauri/src/message_store/outbox.rs)；按服务和账号隔离，原帧先落盘。待验 A01、A03 |
| 1.2 | P0 | 发送结果批量查询 | 已实现（待验收） | [接口](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/controller/ChatController.java#L69-L73)、[权限与状态映射](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/impl/ChatServiceImpl.java#L240-L262)；本人同一会话每批 1～100 条。待验 A02、A13 |
| 1.3 | P0 | 重启恢复与安全重试 | 已实现（待验收） | [发送与回显合并](../NovaRTCWeb/src/stores/chat.js)、[重启核对、租约与有限重试](../NovaRTCWeb/src/im/messageOutbox.js)；待验 A01～A03、A14 |
| 2.1 | P0 | MongoDB 内嵌分发任务 | 已实现（待验收） | [普通聊天消息与任务同文档插入](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/impl/MessagePersistenceServiceImpl.java#L85-L97)，到期时间部分索引。待验 A04、A15 |
| 2.2 | P0 | 可靠分发与失败补偿 | 已实现（待验收） | [租约与补偿](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/ReliableChatDispatch.java)、[消费重试](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/queue/rocketmq/RocketMQConsumerConfig.java)、[可见性复核](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/queue/common/ChatDeliveryGuard.java)、[前端窗口去重](../NovaRTCWeb/src/stores/chat.js)。待验 A04～A06、A11、A15～A17 |
| 3.1 | P1 | 服务端接收确认 | 已实现（待验收） | [已有持久化后回显](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/netty/MessageHandler.java#L100-L118)，第一版复用；待验证确认丢失和重复请求 |
| 3.2 | P1 | 单聊接收设备送达 ACK | 已实现（待验收） | [收件与补发](../NovaRTCWeb/src/im/messageInbox.js)、[接收者鉴权及推送](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/impl/ChatServiceImpl.java#L273-L306)、[首次确认持久化](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/repository/mongodb/impl/IMMessageRepositoryImpl.java#L171-L186)。收发及确认共用正文类型枚举集合。待验 A07、A09、A18～A20 |
| 3.3 | P1 | 单聊消息状态机与回执合并 | 已实现（待验收） | [实时与历史合并](../NovaRTCWeb/src/stores/chat.js)、[三态展示](../NovaRTCWeb/src/components/chat/MessageBubble.vue#L89-L98)、[增量缓存](../NovaRTCWeb/src/im/messageCache.js)。待验 A10、A19、A20 |
| 4.1 | P1 | 增量同步与断线补偿 | 已实现（待验收） | [正向分页与前缀计数](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/impl/ChatServiceImpl.java#L308)、[断点与迟到核对](../NovaRTCWeb/src/im/messageCache.js)、[Web](../NovaRTCWeb/src/platform/web/messageCache.js)、[Tauri](../NovaRTCWeb/src-tauri/src/message_store.rs)。采用可回退断点，非永久封闭水位。待验 A07、A08、A12、A21 |
| 4.2 | P1 | 多设备状态一致性 | 已实现（待验收） | [双端登录](../NovaRTCWeb/src/stores/user.js)、[设备收件](../NovaRTCWeb/src/platform/shared/inbox.js)、[按消息聚合](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/repository/mongodb/impl/IMMessageRepositoryImpl.java#L180)、[回执合并](../NovaRTCWeb/src/stores/chat.js)。待验 A09、A10、A18～A20、A22 |
| 5.1 | P0 | 七项可靠性指标 | 已实现（待验收） | [双端批量上报](../NovaRTCWeb/src/im/messageReliability.js)、[分钟桶和指标](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/monitor/ReliabilityMetrics.java)。待验 A23、A24 |
| 5.2 | P0 | novartc-job 异常巡检 | 已实现（待验收） | [巡检入口](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/task/MessageReliabilityTask.java)、[预置停用任务](../NovaRTC/novartc-flyway/src/main/resources/db/migration/V1.11.0__message_reliability_job.sql)。待迁移、启用与 A25 |
| 5.3 | P0 | 异常告警、去重和恢复 | 已实现（待验收） | [告警状态及通知](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/monitor/ReliabilityAlerts.java)。默认日志，外部通知需配置 HTTPS Webhook。待验 A05、A26、A27 |
| 5.4 | P1 | MongoDB 死信管理 | 部分实现 | 已有错误日志和超级管理员单条重放；管理列表待实现 |
| 5.5 | P1 | Broker 死信治理 | 未实现 | 不包含在 MongoDB 死信指标中 |
| 5.6 | P1 | 管理后台监控页面 | 未实现 | 本次仅提供 Micrometer 和巡检日志 |

## 4. 实现设计

### 阶段一：客户端 Outbox 与结果核对

通过现有平台适配层提供统一存储接口。Web 用 IndexedDB；Tauri 桌面主窗口用 SQLite，在 `messages.sqlite3` 中单独建 `message_outbox` 表，原始帧使用 BLOB，不随历史缓存淘汰。两端均按服务地址和用户分区，不保存 Token，不用 localStorage 存消息正文。

1. 点击发送时生成一次 clientMessageId。按账号保存 chatId、原始 Protobuf 消息帧或不可变请求、原始时间戳、状态、尝试次数、重试截止时间、下次尝试时间和错误类别。附件第一版从上传成功并组帧后开始保障，不承诺恢复上传中的文件。
2. 本地事务提交后再发送；落盘失败明确提示。发送前复核当前账号、会话和连接能力。多标签页通过事务租约保证只有一个执行者。退出账号停止旧任务，重新登录同一账号后才恢复。
3. 收到服务端回显后按发送者和 clientMessageId 合并临时气泡，保存正式 messageId 后清理待发记录。若中途退出，下次核对仍可幂等收敛。
4. 登录、重连或确认超时后，先核对已尝试发送的记录。确定未发送的记录可正常首发。仅在当前连接支持安全重试、未超次数和时间窗口时，用原 ID 和原帧重发。禁止重启重置预算或自动换 ID。

重试预算从首次尝试开始，沿用 15 秒确认超时、60 秒窗口、含首发最多 3 次。尝试次数先提交再写 Socket，极端情况下可能多记一次。过期记录只核对，不自动重发。未开始发送的记录无首次尝试时间，重启后可正常首发。当前连接和原尝试均须支持幂等重试。

已新增 `POST /api/chat/message/status`，请求和返回示例：

```json
{"chatId":"C1001","clientMessageIds":["abc-123","abc-124"]}
```

```json
{"code":0,"data":[{"clientMessageId":"abc-123","messageId":"193000000001","chatSeq":1024,"status":"SENT"},{"clientMessageId":"abc-124","status":"NOT_FOUND"}]}
```

服务端从认证上下文获取发送者，校验会话权限，按请求顺序返回。`SENT` 恢复正式消息；`RECALLED` 只恢复撤回占位；`NOT_FOUND` 仅表示查询时未找到，仍按幂等规则处理并发在途请求。查询失败保留 `UNKNOWN`，不因超时标记失败。第一阶段不返回 `DELIVERED` 或 `READ`。部署时先升级服务端；旧服务端不支持查询时，客户端不会自动重放已尝试的请求。

### 阶段二：服务端内嵌 Outbox

在 MongoDB 消息文档内增加 `dispatch`，与消息一次插入，避免数据库写入和提交分发任务之间的空档。新消息初始状态为 `PENDING`，记录 attempts、nextRetryAt、leaseUntil、leaseOwner、租约版本和 lastError，时间统一为 UTC。按状态和到期时间建立扫描索引。旧消息没有该字段时不得被全量重新投递。

```text
单聊或群聊校验 → 幂等入库（含 PENDING）→ 回显发送者
                                    → 立即唤醒分发器
后台扫描到期任务或过期租约 → 原子抢占 PROCESSING
                         → 交接成功 DISPATCHED
                         → 失败 RETRY → 超限 DEAD 并告警
```

- 即时分发和后台扫描共用抢占逻辑。用 `findAndModify` 获取租约，完成时校验租约版本，防止旧节点覆盖新结果。重复发送请求只回显，不创建第二个任务。
- 复用现有分发服务。经 RocketMQ 时，只有 Broker 确认接收才算交接成功；消费端必须有失败重试和异常处理。`DISPATCHED` 不等于 `DELIVERED`。离线接收方通过增量同步恢复，不因离线无限重发。
- 若交接成功后、更新任务前宕机，允许重复投递。消费端与客户端按 messageId 去重，未读数和通知也不能重复增加。重放前核对撤回状态和可见权限，撤回后不能恢复原文。
- 保障范围：新入库的普通单聊、群聊六类正文（文本、图片、图文、文件、视频、音频）。Hermes 独立生成流程、系统事件和撤回通知本身不创建该任务。撤回原子标记 `recalled` 并移除 `dispatch`。补偿时从[原始存储快照](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/DispatchMessageAssembler.java)恢复出站帧，不再复制正文，不重复触发 Hermes。
- 部署前核对 MongoDB `message_id` 无重复且可建索引。启动时确保 `idx_message_id` 唯一索引和 `idx_dispatch_due` 部分索引，索引冲突将导致启动失败。仅带 `dispatch.nextRetryAt` 的任务参与扫描，处理中此时间等于租约到期时间，终态移除该字段。首次入库留 3 秒即时路径优先窗口，不延迟正常发送。
- 每实例单线程 `scheduleWithFixedDelay`，空闲时每轮一次索引抢占；独立虚拟线程执行补偿，先获得并发许可再领取任务，不预占排队租约。`im.dispatch` 下默认 `scan-millis=1000`、`batch-size=64`、`recovery-concurrency=4`、`lease-seconds=60`。即时分发仍走原业务线程。多实例总并发按节点数增长；关注索引扫描量、最老任务年龄、MongoDB 延迟和 MQ 耗时，租约应长于正常最慢交接。补偿不保证到达顺序。
- `im.dispatch.retry-seconds=1,3,10,30,60,300,900`（逗号分隔，±20% 抖动），首次交接外最多再试 7 次，租约过期也计入预算。超限 `DEAD` 保留异常类型、输出错误日志。具备消息审计权限的超级管理员可调用 [POST /admin/chats/dispatch/{messageId}/replay](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/admin/controller/AdminChatController.java)，仅将未撤回死信原子重置为待重试，保留租约版本、记录操作人/时间/次数；返回是否入队而非是否送达。
- RocketMQ 正文生产检查 `SEND_OK`；聊天消费改为每实例独立 `CLUSTERING` 组（原组名前缀加实例标识的稳定哈希），保留本机与 fallback 标签，消费异常交由 Broker 重试。上线前确保 `POD_NAME` 或主机名跨重启稳定、各节点唯一，并检查新组权限；新组从最新偏移开始，不能继承旧组积压或更名前的重试。Broker 消费死信与 MongoDB 交接死信分开处理。
- 本机写入按连接缓存最近的消息 ID（`im.dispatch.recent-writes` 默认 256），整批共用等待预算（`im.dispatch.write-timeout-seconds` 默认 5 秒），两项均须为正整数；前端保留当前登录内最近淘汰 ID（默认 10000），重连快照或历史窗口替换也记入。超出窗口或重启后不承诺通知永久去重，不能代替后续设备 ACK 和增量同步。

### 阶段三：单聊区分已发送、已送达和已读

| 状态 | 判定依据 |
|---|---|
| PENDING / SENDING | 本地已保存等待发送 / 已发出等待确认 |
| SENT | 服务端已持久化，收到消息回显或查询确认 |
| DELIVERED | 对方至少一台设备已保存消息并确认，不以 Socket 写成功推断 |
| READ | 对方按现有阅读条件上报已读；可直接从 SENT 进入 READ |
| UNKNOWN / FAILED | 超时或断线导致结果未知 / 明确拒绝或确定未发出 |
| RECALLED | 已撤回，迟到的消息或回执不得恢复正文 |

复用原回显和已读事件，单聊六类普通正文按 `chatId + messageId` 确认，不以最大序号推断连续送达。先部署服务端，再升级客户端。双方在 AUTH 中声明 `delivery_ack_supported`；旧连接不接收新帧，客户端不向未声明支持的服务端提交确认。

1. 接收端将实时消息和在线历史页的入站正文或附件元数据与待确认标记同事务保存。Web 用 IndexedDB，Tauri 主窗口用 SQLite，按服务和账号分区。每个分区保留最近 500 条已确认正文，待确认记录不淘汰。撤回清除正文和待确认标记，保留防重入的空记录。离线预览不触发确认。
2. `POST /api/chat/delivery` 提交 `{chatId, messageIds, deviceId}`（4.2 前无设备字段），每批同一会话 1～100 条。返回 `data=true` 表示整批处理完毕，不披露单个 ID 是否存在。请求失败保留队列，按 1～60 秒指数退避，重连或同账号重启后继续。存储失败不得确认。
3. 服务端从认证上下文确定接收方及登录会话，检查单聊成员、收发方向、消息类型及撤回状态。MongoDB `delivery` 只记录首次确认的 UTC 时间、会话摘要与批次号，不保存令牌。登录会话并非跨登录的物理设备标识，不能代替阶段四的设备同步进度。
4. 服务端只向原发送方已协商的在线连接下发 `DELIVERY_ACK`（类型 13，`delivery_ack` 字段 26，含会话及消息 ID 列表），客户端不得上送该帧。通知丢失后，历史快照和增量页通过 `delivered` 恢复。已读优先于送达，迟到的回显和回执不覆盖已读、不恢复撤回正文。同步历史不自动标读。
5. 阶段四已接管双端后台补拉。历史存储不可用时，登录降级路径只尝试补未打开未读单聊的最近一页（最多 100 条），仍只确认实际保存的消息。

### 阶段四：增量补偿与多设备

4.1 复用 `POST /api/chat/history/sync`，不调用会标读的普通历史接口。先升级服务端，再升级 Web 和 Tauri。

1. 登录、重连取得完整会话列表后，所有会话都参加核对，不看未读数；WS 收发也会调度对应会话。每轮每会话一页，`afterChatSeq` 从字符串 `"0"` 或本地断点开始，`limit=100`，按序号升序；`knownMessageIds` 仅用于省略已缓存正文。服务端逐页检查会话访问权，群聊沿用现有有效成员历史权限，不新增入群时间过滤。普通浏览、定位、重连展示快照均不推进断点。
2. 断点为 `head`（已处理到的序号）和 `count`（从 0 起顺序处理条数，不是缓存行数）。Web 在 IndexedDB `novartc-history` 分区保存，Tauri 在 SQLite `chat_sync.head/processed` 保存。按服务、账号、会话隔离；同浏览器配置下多个标签共享。旧版 SQLite 升级仅首次归零旧首屏水位，保留消息。先幂等保存单聊收件及待 ACK 标记，再在同一历史事务校验旧 head/count、按 messageId 合并整页并推进两值；并发冲突重读，异常中断可重放。接口失败按 2～60 秒退避，历史存储不可用降级在线快照，修复后重新登录。
3. 序号不连续时以 `verifyPrefix=true` 请求正向尾页（允许空页）。服务端返回字符串 `prefixCount`，为 `0 < chatSeq <= 本页末序号（空页取 afterChatSeq）` 的实际文档数，含撤回占位。与本地累计处理条数一致时保留断点，有空洞的会话在线约每 60 秒复核；不一致时按旧断点条件归零并从头分页核对，不删缓存，不重复展示或通知。迟到提交发生在统计之后也可由下一轮发现。登录重连不依赖定时器。展示仍为有限窗口，不把全量记录装入内存。
4. 前提：同会话序号为不复用的正整数、消息不物理删除、撤回保留原序号。正向断点不是不可变的提交水位；计数不能检测等量替换或单独的状态变化，撤回与回执仍靠实时事件、展示窗口和历史页核对。序号重复（含跨页探测行）拒绝同步，应检查 Redis 计数器。启动确保 `idx_chat_seq(chat_id ASC, chat_seq DESC)`，上线前核对同名索引。首次全量同步及迟到重扫的开销与历史量相关，需关注本地配额、前缀计数耗时和 ACK 流量；旧服务端缺少核对结果时不能视为核对通过。

| 进度 | 维度 | 用途 |
|---|---|---|
| lastSyncSeq | 账号 + 设备 + 会话 | 4.1 实际使用本地 head + count 可回退断点，不能据此推断送达 |
| 设备送达 | 账号 + 设备 + 会话 + messageId | 逐条确认，不使用最大序号推断 lastDeliveredSeq |
| 账号已读 | 账号 + messageId | 本人所有设备共享的逐条已读记录，不假设连续 lastReadSeq |

当前 chatSeq 在插入前分配，可能跳号或晚提交。禁止把最大已见序号直接作为安全游标，也不能把每个缺号都当成丢消息。优先由服务端提供安全水位；采用重叠补拉时还需对超出窗口的迟到消息做完整性核对。无法证明连续覆盖时按 messageId 确认送达。其他设备已读或已送达不能代替本设备同步。

4.2 单聊多设备：

1. 浏览器 `WEB`、Tauri 主窗 `DESKTOP` 分开登录，仍按同类型互踢。升级前的桌面会话须重新登录。相同令牌的多个连接分别登记，关闭一个不移除其他连接，踢出令牌时关闭其全部本机连接。
2. `deviceId` 是服务和账号收件分区内持久化的随机 UUID v4，不是物理硬件标识或鉴权凭证。Web 同配置多标签共享 IndexedDB v2；桌面 SQLite 使用 `inbox_device`。清库后重新生成。升级只重排仍有正文的旧已确认收件（最多 500 条），不推断已淘汰消息的设备归属。读取设备与待确认队列同事务，出队再核对设备。
3. 服务端按认证账号、会话成员、收发方向、正文类型及未撤回条件过滤。MongoDB 更新管道在同一文档追加 `delivery_devices`（账号与设备标识的 SHA-256 摘要，保留最近加入的 64 个，超限淘汰不改变账号状态），并只在 `delivery` 为空时写首次确认。旧客户端省略设备仅更新账号。仅首次批次向发送方支持回执的各连接推送，重复 ACK、其他设备确认均不再通知，漏收靠历史核对。
4. 单聊正文与撤回覆盖双方的在线连接，发送端首次回显与可靠分发共用连接内去重；本人其他端收到正文不加未读。账号已读沿用 `selfRead` 和 `read` 逐 ID 合并，HTTP 与 WS 重复确认只处理一次，无法确定本地未读归属时合并请求复核列表。已读不替代设备收件，送达不产生已读。断线设备按自己的 4.1 断点补偿，不依赖另一个设备的未读数。
5. 先升级全部后端（MongoDB 须支持 4.2+ 更新管道），再发布 Web 和配套 Tauri 原生壳及资源；旧壳不能只热更网页。无 MySQL 迁移。升级 Web 时关闭持有旧收件库的标签页。

### 阶段五：运维与监控

**启用步骤**：通过 Flyway 应用 V1.11.0，全部 `novartc-server` 节点升级并使用相同 Redis 和告警配置后，在单实例 `novartc-job` 刷新任务（必要时重启调度平台），手工执行“消息可靠性巡检”再启用。预置 UTC 每分钟一次、禁止并发、默认停用，保留同名执行入口的已有配置。执行类 `io.github.xiaotang.novartc.server.task.MessageReliabilityTask`，方法 `execute`，参数 `[]`。首次运行创建 `idx_dispatch_active_time`、`idx_dispatch_dead` 两个部分索引，大集合请预留建索引时间并检查任务超时。巡检使用 Redisson 锁，不接管分发、不自动重放。异常任务重放仍需鉴权、审计和幂等。

**指标口径**：Micrometer 名称前缀 `im.reliability.`，阈值配置前缀 `im.reliability.`。达到阈值即异常，低于阈值恢复。各节点展示同一集群快照，不能相加。`timestamp` 为巡检快照 UTC 秒，超过 180 秒其他指标显示 NaN；调度依赖 RocketMQ，Broker 全面不可用时巡检也可能停摆，应在外部监控快照过期和任务失败。

| 指标后缀 | 统计口径 | 配置后缀及默认值 |
|---|---|---|
| backlog | MongoDB 保留下次领取时间的待发、处理中、重试任务总数 | backlog=100 |
| oldestSeconds | 上述任务最早服务端入库时间距今秒数，重放不重置年龄 | oldest-seconds=120 |
| dead | MongoDB 当前 DEAD 任务数 | dead=1 |
| retryRate | 非首次分发尝试 / 全部分发尝试，人工重放重置次数 | retry-rate=0.1 |
| ackMillis | 首次尝试至发送方获知入库的平均毫秒，含查询、历史和已撤回确认，单条截断至 0～60000，不是设备送达 | ack-millis=5000 |
| unknownRate | 停止自动核对仍未知 /（已确认 + 仍未知），不计中途断线和临时超时 | unknown-rate=0.05 |
| syncFailureRate | 增量页失败 /（成功 + 失败），含收件、存储与校验；空页成功，取消、竞争与前缀修复重新调度不计 | sync-failure-rate=0.1 |

后三项由 Web/Tauri 主窗口按登录会话聚合，发送结果按最近 4096 个 localId 取首次结果，跨窗口、重登不保证去重。首样本后 15 秒或任一组满 200 条静默 POST `/api/chat/reliability`，只传五个整数 `confirmed、unknown、ackMillis（总和）、syncOk、syncFailed`，每账号每分钟最多接受 30 批，失败不重传。客户端数据不可信，仅供观测。分发热路径仅计数，每 5 秒后台汇总。后四项按写入 Redis 的最近五个完整 UTC 分钟计算，桶保留十分钟；异常退出、离线或 Redis 故障可能丢样本。无分母为 NaN；各项分母不足 `im.reliability.min-samples`（默认 20）不触发、不恢复。

**通知**：Redis 保存活动指标和待通知队列，仅状态变化时记录日志。可用环境变量 `IM_RELIABILITY_WEBHOOK` 注入 HTTPS 地址，不跟随重定向，不记录 URL、令牌或消息正文。JSON 包含 `eventId、at、changes[]`，每项含 `metric、status（FIRING/RESOLVED）、value、threshold、samples`。接收端按 `Idempotency-Key`（即 eventId）幂等并返回 2xx。失败标记任务失败，下轮顺序补发，每轮最多三批，最多保留 128 批，超限淘汰最早批次并记录错误。关闭渠道期间仅记录新变化，已有队列保留。Redis 状态丢失后可能重复告警。

## 5. 故障验收表

逐项手工验证，记录平台、环境、日期及证据。仅构建成功不能视为故障验收通过。

| 编号 | 场景 | 通过标准 | 结果及证据 |
|---|---|---|---|
| A01 | 本地落盘后、发送前关闭客户端 | 同账号重新登录可恢复，Web 与 Tauri 分别验证 | 待验证：分别检查 IndexedDB、SQLite 记录及确认后清理 |
| A02 | 服务端保存成功但回显丢失 | 查询恢复原 messageId，数据库与界面均只有一条 | 待验证：单聊、群聊各核对正常与已撤回消息 |
| A03 | 发送时切换账号、同账号多标签页恢复 | 无串号、无重复气泡，重试预算不重置 | 待验证：两个标签页同时恢复，关闭持有租约的窗口再核对 |
| A04 | 入库后、分发前终止服务 | 重启后任务恢复，在线接收方无需手动刷新 | 待验证 |
| A05 | RocketMQ 不可用后恢复 | 任务保留并重试，超限可告警和安全重放 | 待验证：区分分发失败与调度通道也中断；后者检查快照过期，恢复巡检后核对存量死信告警 |
| A06 | 交接后未更新状态即宕机、重复消费 | 只展示一次，未读计数与通知不重复 | 待验证 |
| A07 | 接收方离线一天后上线 | 补齐全部可见消息，单聊未确认前不显示已送达 | 待验证：Web、Tauri 各准备未打开单聊及群聊超过 200 条，核对双端落盘、逐页 ACK、未读数及无额外通知 |
| A08 | 连续断网、分页中断、序号跳号和晚提交 | 最终顺序正确，无重复和遗漏 | 待验证：第 2 页中断重启，从上次提交点恢复；保留永久跳号，待末序号超过 300 后再提交 101，不改变末序号，核对前缀计数触发修复且不反复归零 |
| A09 | A、B 分别登录 Web 和 Tauri，B 桌面离线，Web 收件并阅读，随后桌面重连 | A 双端依次显示送达和已读；B 桌面补齐正文且无新增未读，独立确认 | 待验证：检查两份设备摘要、首次批次时间不变；再让两端并发确认，模拟 ACK 响应丢失重试，核对不重复通知 |
| A10 | 单聊已读早于送达、送达早于回显或重复到达 | 状态不倒退，重复确认无副作用 | 待验证：叠加迟到历史、撤回、发送结果核对 |
| A11 | 撤回后旧分发任务重放 | 不恢复原文或附件 | 待验证 |
| A12 | 群成员入退群后补拉 | 只返回允许查看的历史消息 | 待验证：分页中途退群，核对后续请求拒绝、列表刷新清理本地历史、旧响应不回写；重新入群对照普通历史权限 |
| A13 | 批量查询越权会话、他人客户端 ID、非法 ID 或 101 条记录 | 拒绝越权会话和非法请求，不能得到他人发送结果，不触发已读 | 待验证 |
| A14 | 阻断查询、禁用幂等协商或超出重试预算 | 结果未知，不盲目重发；在有效窗口内且明确未找到时才按原帧重试 | 待验证 |
| A15 | 两实例并发扫描，终止持租约节点并恢复旧节点 | 旧消息无任务不投递；到期后接管，旧版本不能覆盖新状态，核对索引及并发上限 | 待验证 |
| A16 | 普通管理员、超级管理员并发重放同一死信，重放前退群或撤回 | 仅超级管理员可入队一次，操作可审计，撤回或无权限时不投正文 | 待验证 |
| A17 | 消费失败后同实例重启、重连快照换页后重复投递 | Broker 可重试；连接及客户端去重窗口内不重复展示、累计未读或提醒 | 待验证 |
| A18 | 单聊接收端存储失败、落盘后断网或重启、切换账号 | 不提前确认，不串号；原账号重连可补发，重复请求不改首次确认时间 | 待验证：Web IndexedDB、Tauri SQLite 分别核对 |
| A19 | 伪造控制帧、非接收方确认、跨会话、已撤回、101 条及新旧版本混用 | 非法确认不写入、不泄露状态；旧连接不接收新帧 | 待验证：核对六类正文、100/101 条和标识长度 128/129 的边界、认证协商及 MongoDB 字段 |
| A20 | 多节点发送方同时在线，丢弃一个连接的送达通知 | 各端收到正文，漏收回执端重新拉取历史后恢复，未读数不受影响 | 待验证：本地直投与 RocketMQ 分别检查新会话对方身份、本人回显去重、跨节点撤回；交换 HTTP 与 WS 顺序，先到的已读不能误扣另一条未读 |
| A21 | 旧库升级、双标签并发、存储中断 | 旧首屏不跳过历史，过期响应不推进，失败页可恢复 | 待验证：旧 SQLite 连续启动两次；Web 两标签同时提交同页；分别阻断收件和历史写入，检查断点、撤回墓碑与重登恢复 |
| A22 | 收件库升级、同令牌双标签、换号与重启 | 同分区设备 ID 稳定、跨端跨账号隔离，旧记录仅首次重排，撤回不重放 | 待验证：双标签并发首登，关闭一端后另一端继续收件，踢出同令牌全部连接；新旧 ACK 混用、非法 UUID、清库再登录及断网重启分别核对 |
| A23 | 双端正常发送、丢回显、查询失败、同步页存储失败 | 确认只计一次，临时未知不计，成功与失败分母正确 | 待验证：检查 15 秒和 200 条批次、五个完整分钟桶、换号和上报 401 不影响新会话 |
| A24 | 无令牌、负值、超量、确认总耗时越界及高频上报 | 拒绝或返回 false，计数不变 | 待验证：每组 200/201、账号每分钟 30/31 批、跨节点限额 |
| A25 | 双节点并发巡检、积压、重试、死信与撤回 | 同时仅一个执行，计数与最老年龄正确，各端快照一致 | 待验证：检查索引、任务日志、Redis 中断和停调 180 秒后的过期行为，实时分发不依赖巡检 |
| A26 | 连续超阈值、无样本、恢复后再异常 | 首次异常仅发一次，样本不足不误报恢复，恢复和再次异常分别通知 | 待验证：逐项检查边界值和多节点重启后的去重 |
| A27 | HTTPS 通知超时、非 2xx、恢复、并发重入 | 失败可见、原 ID 顺序重试，接收端幂等，不泄露地址和正文 | 待验证：故障期间制造新变化，检查日志、队列上限与恢复顺序 |

## 6. 实施记录（每次变更追加）

| 日期 | 编号 | 已实现范围及代码链接 | 验证与结果 | 剩余工作 |
|---|---|---|---|---|
| 2026-12-16 | 基线 | 仅核对第 2 节已有代码并编制方案，未修改业务代码 | 静态核对，未做故障联调 | 见第 3、5 节 |
| 2026-12-16 | 1.1、1.3 | [双端待发队列与重试](../NovaRTCWeb/src/im/messageOutbox.js)、[Web 存储](../NovaRTCWeb/src/platform/web/outbox.js)、[桌面 SQLite](../NovaRTCWeb/src-tauri/src/message_store/outbox.rs) | `yarn.cmd build`、`yarn.cmd build:tauri`、`cargo check --locked --offline` 均通过；未创建测试文件 | A01～A03、A14 仍需实际故障联调 |
| 2026-12-16 | 1.2 | [批量核对服务](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/impl/ChatServiceImpl.java#L240-L262) 与 [客户端调用](../NovaRTCWeb/src/api/chat.js#L10-L13) | `mvn -o -pl novartc-server -am compile` 通过（指定本机 Maven 仓库） | A02、A13 待验证，编译不代表接口联调通过 |
| 2026-12-16 | 2.1、2.2 | [持久化分发与限流补偿](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/ReliableChatDispatch.java)、[MQ 交接](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/queue/rocketmq/RocketMQChatDispatchService.java)、[本地去重](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/netty/LocalSessionDispatcher.java)、[客户端去重](../NovaRTCWeb/src/stores/messageWindow.js) | `mvn -o -pl novartc-server -am compile`（指定本机 Maven 仓库）、`yarn.cmd build`、`yarn.cmd build:tauri` 通过；未新增测试文件 | A04～A06、A11、A15～A17 待故障联调；未实测压力和恢复吞吐量 |
| 2026-12-16 | 2.2 | [本机写入参数](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/netty/LocalSessionDispatcher.java)改为配置注入，默认值不变 | `mvn -o -pl novartc-server -am compile` 通过 | A17 待联调 |
| 2026-12-16 | 2.1、2.2 | [分发状态枚举](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/entity/mongodb/DispatchStatus.java)统一管理五种状态，[分发字段类](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/entity/mongodb/DispatchFields.java)集中定义 MongoDB 路径；保留原状态名和字段名 | `mvn -o -pl novartc-server -am compile` 通过，服务端未发现散落的分发状态字符串 | 既有任务恢复待 A04、A15 联调 |
| 2026-12-17 | 3.2、3.3 | 单聊[协议协商与回执](../NovaRTC/novartc-server/src/main/proto/ChatMessage.proto)、[Web 收件](../NovaRTCWeb/src/platform/web/inbox.js)、[Tauri 收件](../NovaRTCWeb/src-tauri/src/message_store/inbox.rs)、[状态合并](../NovaRTCWeb/src/stores/chat.js)；阶段五仅保留运维与监控 | `yarn proto` 已生成前端协议源码；静态核对，未编译、未测试或故障联调 | A07、A09、A10、A18～A20 待验，前两阶段故障验收仍未完成 |
| 2026-12-17 | 3.2 | 集中管理[消息字段与索引](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/entity/mongodb/MessageFields.java)、[控制帧前缀与正文类型](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/proto/ChatProtocol.java)、[送达请求限制](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/dto/ChatDeliveryRequest.java) | 静态对照原字段、协议值与校验边界，未编译或测试 | A19、A20 待联调 |
| 2026-12-18 | 4.1 | [前缀核对](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/repository/mongodb/impl/IMMessageRepositoryImpl.java#L68)、[双端分页执行器](../NovaRTCWeb/src/im/messageCache.js)、[收件提交](../NovaRTCWeb/src/im/messageInbox.js)、[登录重连](../NovaRTCWeb/src/stores/chat.js)、[IndexedDB](../NovaRTCWeb/src/platform/web/messageCache.js)、[SQLite](../NovaRTCWeb/src-tauri/src/message_store.rs) | 静态复核分页边界、计数、并发条件更新与账号隔离；未编译、未测试或故障联调 | A07、A08、A12、A21 待验；4.2 设备送达及多端聚合另行实施 |
| 2026-12-18 | 4.2 | [连接隔离](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/netty/LocalSessionDispatcher.java)、[设备与账号确认](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/repository/mongodb/impl/IMMessageRepositoryImpl.java#L180)、[Web](../NovaRTCWeb/src/platform/web/inbox.js)、[Tauri](../NovaRTCWeb/src-tauri/src/message_store/inbox.rs)、[多端回执](../NovaRTCWeb/src/stores/chat.js) | 静态审阅，未编译、未测试或故障联调 | A09、A10、A18～A20、A22 待验 |
| 2026-12-18 | 5.1～5.3 | [发送统计](../NovaRTCWeb/src/im/messageOutbox.js)、[同步统计](../NovaRTCWeb/src/im/messageCache.js)、[分发计数](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/service/ReliableChatDispatch.java)、[巡检](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/task/MessageReliabilityTask.java)、[通知](../NovaRTC/novartc-server/src/main/java/io/github/xiaotang/novartc/server/monitor/ReliabilityAlerts.java) | 静态审阅统计口径、权限、任务注册和状态迁移；未编译、测试、迁移或联调 | A05、A23～A27 待验，需启用任务并配置外部通知 |
