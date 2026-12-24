# 寻梦环游｜个人回响、Live 与记忆：六阶段修复落地复审

2026-12-24 · 分支 `fix/echo-memory-phase1` · [第六阶段非真机记录](2026-12-24-echo-live-phase6-non-device-results.md)

对照材料：本地 `2026-12-23-echo-live-memory-repair-solution.md` 和 `2026-12-23-echo-live-memory-review-and-implementation-plan.md` 第 6 节，未随本次提交。跨仓源码链接按三个仓库位于同一父目录编写。

**复审结论：上轮 3 类 P0（R1/R4、R2、R3）与本轮 2 项 P1（R5、R6）、1 项 P2（R7）的对应反例均已在本地通过。** 本轮复审追加修复了快照版本缺口、万场汇总超时和直接修订未计入保存后分组。未发现这三项范围内新的阻断问题。未验证线上定时任务、实际 SDK 停说事件或真机听感；不代表六阶段全部 23 项 P0 或发布条件已通过。

范围：本人文字回响及走 `/echo/answers` 的个人 Live，包含采集、审核、正式记忆、回答核验和近期上下文。未改家人、访客、腾讯数字人或音频路由。

## 1. 修复后复审

| 优先级与原问题 | 修复前 | 本轮验收结论 |
|---|---|---|
| P0 · R1/R4（P0-3、P0-5） | 上一句取消或迟到时排错对象；旧请求能顶替改问的新问题。 | **原反例通过**。按用户输入顺序定位；取消、丢回执、写入失败、首发乱序均有对照。 |
| P0 · R2（P0-23、P0-2） | 把同桌的 2018 年毕业算给 2015 年毕业的本人；长对话压缩也丢主体。 | **原反例通过**。模型正确、错误、超时三种情况下均返回本人 2015 年，保留一条引用。 |
| P0 · R3（P0-21） | 遇到“出生在”或一条内两个互斥地点时，回答会选择其中之一。 | **原反例通过**。两种说法、单条及多条、顺序交换均先请本人核对，零模型调用、零引用。 |
| P1 · R5（P1-3） | 后台将未收全误报为无新增。 | **非真机通过**。缺口、待补传、收全和旧版晚到分别核对。 |
| P1 · R6（P1-10） | 回合正文清理依赖业务请求。 | **非真机通过**。无流量也能清正文，到期才删除去重行。 |
| P2 · R7（P2-1） | 计时起点混淆，文字无分组。 | **非真机通过**。两种等待分列，缺失不补零；未验证真实停说事件覆盖率。 |

### R1 / R4：指令只影响目标回合（场景 1、5、6）

[文字提交](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L14712)和 [Live 提交](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L15040)共用[同场顺序](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L764)。首次提交带 `clientTurnSequence`，非首轮再带 `previousTurnId`。同次重试沿用编号和顺序，补查、交付不另起一轮。已确认语音的[回答](../../../DreamJourney/Sources/Services/DialogEngineManager.swift#L1705)和[待补传记录](../../../DreamJourney/Sources/Domain/OwnerTruth/OwnerTruthContracts.swift#L16361)从同一引擎内的原始回合标识生成同一个编号，不将原始标识发给回答服务。

[后端受理](../../../../DreamJourneyBackend/app/services/echo_answer_turns.py#L214)时核对顺序、前一轮和重试内容；取消回答保留顺序。指令受理时即按[目标编号排除](../../../../DreamJourneyBackend/app/services/owner_truth_echo_conversation_context.py#L316)，不删除原始记录。第一轮没有上一句时提示确认，普通补充缺少原问题时不拼接无关内容。

固定 A「我喜欢游泳」、B「我上周去了南昌」、C「上一句别记」，随后继续问。以下是[下一轮实际送入模拟模型的用户句](../../../../DreamJourneyBackend/tests/test_echo_answer_turns.py#L362)，对照采集过滤保留的用户句，非屏幕文案推断。

| 条件 | 复审结果 |
|---|---|
| B 正常展示、未收到展示回执、取消回答 | 均仅保留 A。 |
| B 查状态返回 404，C 先到，B 首发迟到（文字、Live） | 仅保留 A，B 返回 409，不再调用模型。 |
| B 已展示但写上下文失败 | 仅保留 A。复审时发现先前会清空全场，已补回归。 |
| C 被取消或回执丢失 | 不撤回已受理的指令，不重复排除；[隔离库跨事务验证](../../../../DreamJourneyBackend/tests/test_echo_context_read_postgres.py#L298)。 |
| 改问 D 而非 C，再到达 B | [D 可正常交付](../../../../DreamJourneyBackend/tests/test_echo_answer_turns.py#L421)，B 不能取代 D。 |
| B 在途，Live 改说“换个话题” | [停止指令生效](../../../../DreamJourneyBackend/tests/test_echo_answer_turns.py#L404)，下一轮不带旧话题。 |

iOS 另验[首次未查到后重试或排除](../../../DreamJourneyTests/OwnerTruthContractsTests.swift#L416)、[补查不重播](../../../DreamJourneyTests/OwnerTruthContractsTests.swift#L603)、[同场重连与新场重置](../../../DreamJourneyTests/OwnerTruthContractsTests.swift#L709)、[语音最终确认、落盘与重读编号一致](../../../DreamJourneyTests/OwnerTruthContractsTests.swift#L1629)。

**边界：** 老客户端未传顺序时，后端无法推断一个从未到达的前序请求。新协议也不能让尚未送达的指令提前生效。上述测试分层验证了客户端、接口、采集过滤与数据库，不等于实际断网、进程重启和候选生成的端到端联测。

### R2：年份更正按人、事件和阶段核对（场景 27、10）

[全文更正](../../../../DreamJourneyBackend/app/domain/owner_truth/fact_scope.py#L191)先判断主体、事件及学历阶段，保留原文片段位置；[回答核验](../../../../DreamJourneyBackend/app/services/echo_formal_evidence.py#L59)和[长对话压缩](../../../../DreamJourneyBackend/app/services/owner_truth_echo_conversation_context.py#L132)按相同边界取证。不能安全压缩时要求核对，不把另一人的年份当成本人更正。

- [接口回归](../../../../DreamJourneyBackend/tests/test_owner_truth_context_authority_api.py#L605)：本人 2015 年毕业、我的同桌实际在 2018 年毕业。检查生成输入、回答、引用，包含模型答错和超时。
- [人物归纳与人生记录](../../../../DreamJourneyBackend/tests/test_owner_truth_person_memory_model.py#L121)：覆盖口语省略“的”、年份前置、亲属、姓名、本硕分开及本人确实更正。[分句回归](../../../../DreamJourneyBackend/tests/test_echo_reference_grounding.py#L87)交换两人顺序，核对答案不会带出另一人年份。
- [超过 500 字](../../../../DreamJourneyBackend/tests/test_echo_answer_turns.py#L442)：检查下一轮模型输入仍能区分两个人和各自的年份。以上是有边界的文本规则，不能外推到任意隐含称谓或复杂转述。

### R3：同条和跨条的出生地冲突一并核对（场景 31）

[提取出生地](../../../../DreamJourneyBackend/app/domain/owner_truth/fact_scope.py#L94)在摘要截断前完成，包含结构化字段及原文分句。[审核](../../../../DreamJourneyBackend/app/domain/owner_truth/memory_changeset.py#L1255)和[人物归纳](../../../../DreamJourneyBackend/app/domain/owner_truth/person_memory_model.py#L648)分别核对全部有效值。只有[可见、可用且与提问有关](../../../../DreamJourneyBackend/app/services/owner_truth_context_materialization.py#L186)的记录才可提示冲突；只有一个可见版本时，该版本自身必须包含[提问人物的互斥说法](../../../../DreamJourneyBackend/app/services/echo_formal_evidence.py#L142)。

[接口矩阵](../../../../DreamJourneyBackend/tests/test_owner_truth_context_authority_api.py#L566)覆盖江苏、浙江正反序，“出生于”和“出生在”，正常和模拟超时；均返回 `ownerReviewRequired`。另验[结构化标签与后文不一致](../../../../DreamJourneyBackend/tests/test_owner_truth_memory_changeset.py#L185)、[截断位置以外的冲突及不同人物、省市层级对照](../../../../DreamJourneyBackend/tests/test_owner_truth_person_memory_model.py#L103)、[本人更正后按现行版本重建](../../../../DreamJourneyBackend/tests/test_owner_truth_context_authority_api.py#L622)。只依文字可证实的行政区关系判断，未引入地名库。

### P1 · R5：区分未收全、待核对和无新增（场景 9、13）

**原因。** `noChange` 只说明没有新增候选。缺第 2 条时，发布也可能是 `noChange`，且没有发布清单。旧汇总直接计为无新增。

**修复与复审。** [业务读口](../../../../DreamJourneyBackend/app/services/owner_truth_live_recovery.py#L388)和[只读视图](../../../../DreamJourneyBackend/deploy/admin-observer-v1.sql#L21)核对当前消息序号、结束位置、补传状态及快照版本；不输出原话。[来源和会话](../../../../DreamJourneyAdmin/server/projection.py#L41)统一判断，会话取最新版本；失败和处理中仍单列。[App 展示](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L16924)本来就区分缺口，本次未改 App 提示。

| 输入及发布状态 | 后台预期和实测 |
|---|---|
| 确定应收 2 条、只收到第 1 条，无新增候选 | 未收全，不计作部分生成成功或无新增。 |
| 第 2 条补到、仍在等新快照；结束位置未知；版本引用缺失 | 完整性待核对。 |
| 最新版本收全且无新增，旧版随后失败 | 无新增，不被旧版失败覆盖。 |

[隔离业务库](../../../../DreamJourneyBackend/tests/test_live_recovery_run_terminal_postgres.py#L252)核对无清单的缺口；[管理端集成测试](../../../../DreamJourneyAdmin/tests/test_integration.py#L75)核对来源、场次、筛选、概览和账号隔离。复审复现了万场汇总超时，改成[批量关联](../../../../DreamJourneyBackend/deploy/admin-observer-v1.sql#L70)。[一万场合成回归](../../../../DreamJourneyAdmin/tests/test_integration.py#L132)通过；同批每场 2 条消息、1 个来源、1 个快照，本机查询从触发 2 秒超时到约 230 毫秒，不是生产容量结论。

### P1 · R6：无请求也能分批清理回合（场景 11）

**原因。** 旧定时任务只清近期上下文；[回合表](../../../../DreamJourneyBackend/db/migrations/0132_owner_truth_echo_answer_turns.sql#L4)的问题与回答正文依赖后续请求清理。

**修复与复审。** 沿用[每五分钟任务](../../../../DreamJourneyBackend/deploy/systemd/dreamjourney-echo-context-expiry.timer#L5)和[同一事务](../../../../DreamJourneyBackend/app/services/owner_truth_echo_conversation_context.py#L535)。[清理逻辑](../../../../DreamJourneyBackend/app/services/echo_answer_turns.py#L54)在 24 小时到期后清空正文，保留去重摘要，到第 7 天才删行。定时每类最多 200 条，访问时每类最多 64 条；跳过被锁记录，后续批次补清。到期读取仍拒绝，物理清理可能受调度和积压影响。

[隔离库回归](../../../../DreamJourneyBackend/tests/test_live_recovery_run_terminal_postgres.py#L199)覆盖无流量、未到期、跨批、锁释放、回滚和重跑。另用[命令入口](../../../../DreamJourneyBackend/scripts/expire_echo_contexts.py#L15)验证：预览 2 条待清正文，执行清空 2 条、删除 0 行，再跑均为 0；暂停开关有效。仅返回数量和积压时长，未核实线上定时器状态。

### P2 · R7：分开计时、入口与时间窗（P2-1）

- [Live](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L19129)从最终识别结果到达计至[播放器首次起播](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L669)。仅当 SDK 提供[同一引擎、本轮标识一致的停说事件](../../../DreamJourney/Sources/Services/DialogEngineManager.swift#L1559)时另算停说事件至起播。再次开口清除旧时间。字段可缺，不能用识别完成、音量或合成完成来冒充停说。
- [文字和开麦分组](../../../DreamJourney/Sources/Services/DreamJourneyBackendClient.swift#L6953)分别记同一账号会话的首次、保存后 60 秒内首次和再次进入。只认正式修订、候选或 Live 主题确认的新变更回执，非保存草稿。补查不重分组；原问题重试沿用分组；无分组的旧文字记录单列。
- [回执校验](../../../../DreamJourneyBackend/app/services/echo_answer_turns.py#L335)不允许重试覆盖首个时间点。[后台概览](../../../../DreamJourneyAdmin/web/src/main.tsx#L21)按权限展示近 24 小时的样本数、中位数和 P95；整理结果另按选择的天数统计。缺样本显示未知，真实 0 毫秒保留。只新增分类和耗时，不上传录音或原话作为指标。
- [模拟器](../../../DreamJourneyTests/OwnerTruthContractsTests.swift#L296)注入 500 毫秒识别等待，分别得到 250 和 750 毫秒；[本地 HTTP 与只读视图](../../../../DreamJourneyBackend/scripts/backend-live-recovery-run-terminal-smoke.py#L186)核对 123 和 523 毫秒。[管理端](../../../../DreamJourneyAdmin/tests/test_integration.py#L159)覆盖缺回执、旧分组、账号与权限过滤。**真实 SDK 是否持续返回可绑定的停说事件、用户实际听见的时间，仍需真机验证。** 正确性仍以标注样本为准。

## 2. 逐项核对

18 个实施单元映射 53 个唯一问题（P0 23、P1 29、P2 1，原 P1-23 升为 P0-23）。下表的“已接”只代表有实现。R1 至 R7 是复审编号，不增加原问题总数。

[第六阶段场景表](2026-12-24-echo-live-phase6-non-device-results.md)的 33 个场景中，6 个标注“通过”（11、18、20、25、28、32），另 27 个由多项测试组合佐证。组合佐证既不是完整链路通过，也不等于失败。

| 单元 | 原问题 | 场景 | 落地与剩余验证 |
|---|---|---|---|
| 1A① | P0-19、P0-20、P0-21 | 21、30、31 | [主体、时期和单值比较](../../../../DreamJourneyBackend/app/domain/owner_truth/person_memory_model.py#L415)已有本硕和偏好对照；出生地漏判已补回归，见 R3。 |
| 1A② | P0-23 | 27 | [全文先更正再生成摘要](../../../../DreamJourneyBackend/app/domain/owner_truth/fact_scope.py#L191)已实现；跨人物串年已补回归，仍需受控重建旧投影，见 R2。 |
| 1B① | P0-3、P0-18、P0-7 | 1、23、7 | 已做[排除与失效过滤](../../../../DreamJourneyBackend/app/services/owner_truth_echo_conversation_context.py#L316)、[任务收尾](../../../../DreamJourneyBackend/app/async_effects/owner_truth_candidate_extraction_worker.py#L3680)和[读盘异常分离](../../../DreamJourney/Sources/Domain/OwnerTruth/OwnerTruthContracts.swift#L17678)；上一句定位见 R1/R4。 |
| 1B② | P1-13、P0-22、P0-12 | 14、12 | [建场补查](../../../../DreamJourneyBackend/app/main.py#L5509)、[按原回执绑定](../../../DreamJourney/Sources/Domain/OwnerTruth/OwnerTruthContracts.swift#L15813)和[队首核对](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L3870)已接；缺连续断网和跨进程长场联测。 |
| 1C① | P0-16、P1-18、P0-10、P1-11 | 8、19 | [原操作补查](../../../../DreamJourneyBackend/app/services/owner_truth_candidate_review.py#L2650)与[按依赖保留待审项](../../../DreamJourney/Sources/Domain/OwnerTruth/OwnerTruthContracts.swift#L19769)已接；待双端并发与大列表传输量对照。 |
| 1C② | P0-17、P1-9、P1-14 | 16 | [改稿废弃预览](../../../DreamJourney/Sources/Modules/Archive/MemoryArchiveViewController.swift#L9296)、[草稿保护](../../../DreamJourney/Sources/Domain/OwnerTruth/OwnerTruthContracts.swift#L26966)已接；待实测输入中切后台和设备文件保护。 |
| 1C③ | P0-14、P0-13、P0-15 | 15、19 | [按字段更正](../../../../DreamJourneyBackend/app/domain/owner_truth/ontology.py#L912)、[正式修订](../../../../DreamJourneyBackend/app/services/owner_truth_formal_memory.py#L1037)和[发送前保存原命令](../../../DreamJourney/Sources/Modules/Archive/OwnerTruthFormalMemoryViewControllers.swift#L1958)已接；待丢回执后另一端再修订的完整重放。 |
| 2A | P0-4、P0-5、P0-8、P0-6 | 3、4、6 | [同键去重](../../../../DreamJourneyBackend/app/services/echo_answer_turns.py#L214)、[状态查询](../../../DreamJourney/Sources/Services/DreamJourneyBackendClient.swift#L9036)、[起播与完成分开](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L669)已接。无可靠字偏移时只认全句完成；见 R1、R4、R6。 |
| 2B | P1-22 | 24 | [按消息边界分段](../../../../DreamJourneyBackend/app/services/owner_truth_live_recovery.py#L55)、[校验后回读](../../../../DreamJourneyBackend/app/services/owner_truth_live_recovery.py#L119)和[任务重试](../../../../DreamJourneyBackend/app/async_effects/owner_truth_candidate_extraction_worker.py#L688)有实现；待逐段故障、重启及另一正常场次并发验证。 |
| 2C | P0-1、P0-9、P0-11、P1-17 | 2、5、20 | [先识别指令](../../../../DreamJourneyBackend/app/main.py#L18302)、[按原话核候选](../../../../DreamJourneyBackend/app/services/owner_truth_live_memory_support.py#L170)已接；取消指令答复已测，前序取消和迟到见 R1/R4。 |
| 3A | P1-29、P1-28、P0-2、P1-6 | 10、32 | [证据预算](../../../../DreamJourneyBackend/app/services/owner_truth_context_materialization.py#L683)与[引用计数](../../../DreamJourney/Sources/Modules/Echo/EchoViewModel.swift#L1817)已接；R2、R3 已补核验，引用数量仍不代表正确率。 |
| 3B | P1-20、P1-27、P1-21 | 25、29、26 | [导出版本重核](../../../../DreamJourneyBackend/app/services/formal_memory_markdown_export.py#L152)、[下载校验](../../../../DreamJourneyBackend/app/main.py#L9186)、[缓存指纹](../../../../DreamJourneyBackend/app/services/owner_truth_person_memory_profile.py#L410)已接；待多进程旧缓存回填与降级页切账号。 |
| 3C | P1-24、P1-25 | 28 | [章节排序](../../../../DreamJourneyBackend/app/domain/owner_truth/person_memory_model.py#L982)、[润色核验](../../../../DreamJourneyBackend/app/domain/owner_truth/person_biography.py#L289)已有对照；上游若先改错年份，润色核验不能纠正，见 R2。 |
| 4A | P1-12、P1-15、P1-16、P1-3、P1-30 | 13、17、18、9、33 | [收尾完整性](../../../../DreamJourneyBackend/app/services/owner_truth_live_recovery.py#L388)、[积压采样](../../../DreamJourney/Sources/Domain/OwnerTruth/OwnerTruthContracts.swift#L27446)、[分路读取](../../../DreamJourney/Sources/Modules/Archive/MemoryArchiveViewController.swift#L7521)和[后台发现](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L16736)已接；已核对后台缺口和补齐，见 R5。 |
| 4B | P1-19、P1-26 | 22、27 | [本人核对入口](../../../DreamJourney/Sources/Modules/Archive/OwnerTruthFormalMemoryViewControllers.swift#L168)、[历史版详情](../../../DreamJourney/Sources/Modules/Archive/OwnerTruthFormalMemoryViewControllers.swift#L1534)与[正式列表](../../../../DreamJourneyBackend/app/services/owner_truth_formal_memory.py#L611)已接；待双存储同数据逐页核对。 |
| 5A | P1-1、P1-10、P1-2 | 11、6 | [补写交付上下文](../../../../DreamJourneyBackend/app/services/echo_answer_turns.py#L194)、[接话策略](../../../../DreamJourneyBackend/app/services/owner_truth_memory_dialogue.py#L82)和[过期任务](../../../../DreamJourneyBackend/scripts/expire_echo_contexts.py#L30)已接；两类临时数据均有无流量清理，见 R6。 |
| 5B | P1-4、P1-5、P1-7、P1-8 | 3、4、6、33 | [增量会话显示](../../../DreamJourney/Sources/Modules/Echo/EchoViewController.swift#L16669)、[长语句处理](../../../DreamJourney/Sources/Services/DialogEngineManager.swift#L1460)与[模型等待时释放外层连接](../../../../DreamJourneyBackend/app/main.py#L7912)已做；待实机交互与跨回合乱序联测，见 R1/R4。 |
| 6 | P2-1 | 1～33 | [只读视图](../../../../DreamJourneyBackend/deploy/admin-observer-v1.sql#L107)、[采集](../../../../DreamJourneyAdmin/server/collector.py#L11)与[权限内统计](../../../../DreamJourneyAdmin/server/projection.py#L7)已接；R5、R7 已做非真机对照，仍待真机与发布验收。 |

## 3. 证据和交付边界

**复审修复提交（R1 至 R7）：** [DreamJourney_dev `04e7c1aa`](https://github.com/binxiao9157/DreamJourney_dev/commit/04e7c1aa1225ae878e716c0e6f2fb7c8bceb3d90)、[DreamJourneyBackend `c4774d3a`](https://github.com/binxiao9157/DreamJourneyBackend/commit/c4774d3a18ff1060a5ee0682c2db71919445c99c)、[DreamJourneyAdmin `4db415d4`](https://github.com/binxiao9157/DreamJourneyAdmin/commit/4db415d45128ced3b4c28bdb2496cb9b2db2d70a)。下表仅列此前的六阶段基线。

| 仓库 | 方案基线 | 按第 1 至第 6 阶段排列的提交 | 仅六阶段提交涉及文件 |
|---|---|---|---:|
| DreamJourney_dev | `c8bfbdba` | `aa716380` → `bf70c42a` → `fcb7dcca` → `cb3b245a` → `f8c966a2` → `4aec1421` | 13 |
| DreamJourneyBackend | `b9ecb40` | `399d91b` → `3d5ae01` → `ab2e452` → `e91dee3` → `59936bd` → `b33deb1` | 81 |
| DreamJourneyAdmin | `dfffc6c` | 仅第 6 阶段：`7465004` | 7 |


**本轮重跑（本地、合成数据，不累计中途重复运行）。**

| 范围 | 结果 | 能证明什么 |
|---|---|---|
| 后端 Python 3.12 | 32 个相关测试模块，528 项通过 | 回合受理、指令、补查、故障注入、候选审核、人物归纳、正式记忆、回答、Context、投影及维护等。 |
| 隔离 PostgreSQL 16 + pgvector | 12 项通过 | [专用测试](../../../../DreamJourneyBackend/tests/test_echo_context_read_postgres.py#L35)覆盖重放、取消、过期、旧派生版本失效与重建。macOS 仅在内存中将固定套接字目录换为临时目录，保留专用测试库及角色检查。 |
| 业务 PostgreSQL + 本地 HTTP | 17 个场景通过，另 12 项数据库测试通过 | 模拟模型，实际迁移、慢回答、回合回执、快照、清理与只读视图；非生产数据。 |
| iOS 26.5 模拟器及通用构建 | Debug 58 项通过，0 失败、0 跳过；通用 iPhoneOS arm64 无签名构建通过 | 独立测试标识，含[直接修订与重复回执](../../../DreamJourneyTests/OwnerTruthContractsTests.swift#L248)、文字、Live、录音状态、补传、顺序及计时。未连接手机。 |
| 管理后台 | 29 项通过，TypeScript 和生产构建通过 | 隔离 PostgreSQL、只读权限、筛选和时间窗；桌面 1440、窄屏 390 像素用模拟数据检查概览、空值、零值和点击筛选。 |
| 工作区 | 三仓库 `git diff --check` 通过 | 两份只读 SQL 一致，隔离库已验证旧版升级与重复执行。 |

**上轮 P0 复审。** 首次通过后追加修复：上下文写入失败误清前文、Live 旧请求阻止换话题、最终语音与落盘编号不一致、口语省略和年份前置、同句不同人物、出生地首个标签相同但后文冲突。中途一次消息铃铛用例失败，单独复跑及后续组合均通过，未定位到稳定复现的原因。本轮组合复跑通过。

**既往记录，不与本轮累加。** 上轮修复后另有独立 PostgreSQL 16 + pgvector 11 项通过（macOS 临时副本只替换套接字路径）。更早的[第六阶段记录](2026-12-24-echo-live-phase6-non-device-results.md#L9)包含后端 992 项、隔离 HTTP 17 组、Echo 读库 10 项、后台 26 项及模拟器全量 1,045 通过、4 跳过。独立 `swift test` 当时因目标依赖和并发检查未通过，不等同于 Xcode 模拟器失败。[性能结果](2026-12-24-echo-live-phase6-non-device-results.md#L29)仅为本机基线，不能推断真实听感或线上容量。

## 4. 下一步与发布条件

1. **先后端和只读视图，再 iOS 与后台。** 在受控环境核对迁移 0132/0133 和读写版本，显式应用[只读 SQL](../../../../DreamJourneyBackend/deploy/admin-observer-v1.sql#L21)，不授予业务表权限；等采集器完成新快照后复核分组和完整性。联测同场文字转 Live、请求首发延迟、取消、改问和掉线重启；对照回答上下文、原始会话、补传及候选。旧客户端无顺序字段，不承诺相同的乱序保护。
2. **验证历史派生数据。** [归纳版本](../../../../DreamJourneyBackend/app/domain/owner_truth/person_memory_model.py#L41)现为 v5。[隔离库验证](../../../../DreamJourneyBackend/tests/test_echo_context_read_postgres.py#L324)显示 v4 不可直接读为当前结果；只更新人物归纳而搜索版本未更新时仍应列为待重建。用[维护脚本](../../../../DreamJourneyBackend/scripts/rebuild-owner-truth-derived-projections.py#L115)默认只读预检，抽样对照后分批重建，复核 `eligibleCount=0`，抽查回答、引用、人生记录与搜索；不改原文。**本轮未重建线上数据。**
3. **先查调度和观测。** 核对 `dreamjourney-echo-context-expiry.timer` 是否启用、实际脚本版本和暂停状态，先只读预览 `turns.redactionBacklog` / `forgetBacklog`，核对调度后余量及最老积压；旧客户端或 SDK 不提供可信停说事件时保持未知。补齐 `DJ_CAP15_BIDIRECTIONAL_CONFIG`、配套短场回执及 `/private/tmp/dj-recovery-four-config.json` 后才能核对历史跳过项，另行处理 Swift Package 构建。
4. **保留发布门槛。** 按原方案对 23 项 P0 分别留验收结果，真机另验首字、起播、打断、恢复收音、弱网和读屏。本次仅交付开发分支，未部署，不将局部通过标为全量发布验收。
