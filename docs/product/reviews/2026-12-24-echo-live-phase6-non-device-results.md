# 个人回响、Live 与记忆：第六阶段非真机验收记录

日期：2026-12-24。范围：本人文字回响和走 `/echo/answers` 的个人 Live。开发分支 `fix/echo-memory-phase1`。后端 `b33deb1`、管理后台 `7465004`，iOS 以本记录所在提交为准。按 12 月 23 日修复方案及原计划第 6 节编号核对。**不代表真机、真实模型或发布验收通过。未部署、未调整线上开关。**

## 结果与限制

| 层次 | 本轮结果 |
|---|---|
| 后端 | 78 个测试模块 992 项通过，含 Live 独立库 11 项。个人库权限版本由撤权用例推进后，启动等待夹具改读当前版本，保留数据库校验。 |
| PostgreSQL | 临时 PostgreSQL 16 + pgvector；本机 HTTP 回归 17 组结果，214 次受控模型请求。重复开麦只留 1 条，首播 123 ms 不被后续 885 ms 覆盖，缺文字耗时仍为空，撤权后旧记录退出视图。 |
| 独立 Echo 读库 | 10 项通过。另建仅 Unix 套接字可达的测试库。macOS 临时测试副本只替换 Linux 的 /run 套接字目录，保留专用库名、账号和断言，未改仓库中的准入条件。 |
| 后台 | 26 项通过。受限账号、同账号不同库、期限、权限版本、无授权、旧快照、超过 10,000 条、敏感字段不入快照。两仓只读 SQL 一致。 |
| iOS | XCTest 基础检查通过。模拟器全量 1,049 项，1,045 通过、4 跳过、0 失败。另用收尾代码复测普通版 44 项及受控语音版 64 项，均通过，非累加。未重新跑第二次全量。 |
| Swift Package | `swift test` 构建未通过。独立目标的 OwnerTruthContracts.swift 缺少 KnowledgeLocalStoragePolicy、DreamJourneyBackendClient、FeatureDecision，两个共享存储还触发 Swift 并发检查；未改打包边界或放宽并发保护。 |

模拟器使用独立构建、临时签名和隔离服务地址。第一次空端口导致运行策略未加载，切到本地 HTTP 服务后全量重跑。受控语音夹具改用当前测试策略的权限版本，避免启动刷新让模拟租约失效；单独以告别解码尾段用例开场复测通过。无真实音频听感结论。

跳过的 4 项：CAP15 双向短场、150 轮和 SIM03 110 轮缺少 `DJ_CAP15_BIDIRECTIONAL_CONFIG` 及配套的短场回执；四场恢复缺少 `/private/tmp/dj-recovery-four-config.json`。另行通过的短场与逻辑 10 分钟 HTTP 回归不能代替这些用例。

## 统计口径

- 仅后台概览接口，沿用账号与记忆库双重授权，按入口和账号类别筛选。整理沿用所选时间窗；回响单列近 24 小时，按有效回合或尝试计数。缺权限、缺视图或数据过量时返回不可用，不截断统计。
- 开麦：点击至进入 listening。确认新增正式版本后 60 秒内同一租约的首次点击为 postSave；其余按客户端首次或重入区分。自动恢复不计点击。只发本人标识、一次性尝试号、分组、状态、耗时；后台无原话、录音、模型输入或原始错误。
- 文字：发送至首屏插入回答；仅补查不计。Live：最终 ASR 到达至首次播放器起播回调，不含识别等待，不把字幕、合成完成或合成指令获接收当成已出声。按有效样本最近秩取 P50/P95，单位毫秒，缺回执不补零。
- 播放终态互斥；起播数可与终态重叠。未起播率 = 明确未启动或起播前超时、失败的回合 / 已生成的 Live 回合。主动停止、打断和未知不进分子；已起播但缺结束回执仍为结束未知。失败、超时、取消按实际可见回执记录，不推测离线丢失的原因。
- 标注样本：学校与学费 4 个非超时、2 个超时情形均符合预期；同名不同关系 3 个非超时、3 个超时情形均符合预期。学校命中为选取/采用/引用 1/1/1，缺失学费或模型明确未命中为 1/0/0。只代表这些断言，后台 `answer_correctness` 保持空值。
- 受限账号样本：生成 8，已起播 4，已知未起播 3，未起播率 37.5%。终态：完成 1、打断 1、停止 1、未开始 1、超时 1、失败 1、未知 2。3 条有效播放计时 P50/P95 = 200/300；全权限 4 条为 200/9000。均是测试用例，不是线上质量数据。

## 性能对照

- 模拟器每组 20 次合并触发：0/10/100 场，后台扫描完成 P50/P95 分别 0.29/1.35、1.67/2.05、13.85/16.64 ms。主线程文件校验和额外写盘均为 0，入口返回 P95 均小于 0.03 ms。非页面首帧或物理点击延迟。
- 10/50/100 轮各更新 100 个片段，全文重建 78.64/65.99/71.63 ms，增量更新 1.79/1.85/2.18 ms。单轮对照，不是用户端分位数。
- 本机单连接池、对照与延迟组各 20 次配置请求：模型等待 2.51 秒时，配置请求 P95 从 10.920 变为 11.122 ms，连接等待 P95 从 0.091 变为 0.090 ms，均 0 错误；不据此推算生产容量。

## 33 项核对

“通过”指列明的非真机自动断言通过。“组合”指分别验证了相关组件，不能作为整条场景完整通过的证据。B 为后端（含 Live PostgreSQL），P 为独立 Echo PostgreSQL，I 为 iOS。测试名去掉了 test_ 或 test 前缀，便于定位。

| 编号与场景 | 结果 | 证据与边界 | 代表用例 |
|---|---|---|---|
| 1 删除与撤权 | 组合 | 删除后不复用旧回答，旧权限回合与迟到交付被拦截；未串跑所有断线组合。 | `B:archive_deletion_drops_old_reply_in_same_session`、`B:scope_epoch_invalidates_replay_and_late_delivery` |
| 2 意图与搜索 | 组合 | 地点只用于紧接的追问，取消不发检索请求；情绪与全部同义句未穷举。 | `B:public_location_is_only_resolved_for_immediate_follow_up`、`B:cancel_never_retrieves_or_searches_and_correction_survives` |
| 3 补充与打断 | 组合 | 补充与晚到回答隔离，未起播、打断、停止、播完分列。物理停声另验。 | `B:supplement_uses_original_only_when_pending`、`I:PhaseSixPlaybackTracksFirstOutputAndOneDistinctTerminal` |
| 4 断线与跨场 | 组合 | 本机先关闭再建新场，消息入口需确认，跨账号和续租分别测；缺完整跨进程串测。 | `I:PhaseTwoLocalCloseAllowsNewSceneBeforeRemoteDelivery`、`I:MessageBellKeepsLiveAndTypedCaptureOpenUntilExplicitExit` |
| 5 更正与候选核对 | 组合 | 原话与更正差异、排除顺序分别验证；未联测双模型同时误判。 | `B:review_against_owner_words_flags_critical_changes`、`B:owner_exclusion_follows_sequence_not_arrival_or_repeated_command` |
| 6 失败与重试 | 组合 | 补查不重发、草稿保留、旧答丢弃；另有上下文重试与长度校验。 | `B:status_delivery_replay_beyond_history_and_scope`、`I:PhaseFiveTypedResumeDoesNotResubmitOrReplaceDraftAndCancelDropsLateAnswer` |
| 7 本机保存与读取 | 组合 | 注入分阶段写失败与部分读取失败；未验证设备文件保护。 | `I:CAP07EachLocalOutboxStageRecoversOneAtomicWriteFailure`、`I:OutboxPartialReadDoesNotReportAnEmptyConversation` |
| 8 审核中断与跨端冲突 | 组合 | 独立审核可继续，迟到清理不能误删新稿；未做两端真实并发。 | `I:PendingLookupKeepsOriginalBindingButAllowsIndependentCandidateAfterTimeout`、`I:LiveConfirmationExactDraftDeletionRejectsABAAndWrongLease` |
| 9 补传与列表 | 组合 | 缺清单不认定为空，新版补查与本场待审刷新；跨端逐页全流程未串跑。 | `I:PhaseFourMissingNoChangeObservesNewSnapshotOnceAndStopsWriting`、`I:PhaseFourReviewStatusRechecksDecisionsAndRetriesOnlyFailedIndex` |
| 10 降级回答 | 组合 | 降级不编学费，核对选取、采用与引用；未对真实播放器逐字比对。 | `B:school_and_tuition_use_only_verified_fields_and_receipts`、`P:answer_receipt_keeps_selection_without_adopting_a_gap` |
| 11 过期清理 | 通过 | 隔离数据库清理、锁、回滚、去重及过期拒读。 | `B:expiry_preview_lock_renewal_batch_rollback_and_dedupe`、`B:expired_context_is_not_reused_as_live_conversation_history` |
| 12 队列与二次断网 | 组合 | 队首丢回执只读核对，恢复先处理原观察；未覆盖全部二次断网时序。 | `I:LiveCaptureReadOnlyStatusConfirmsLostAppendWithoutSecondPost`、`I:CAP08RecoveredDiskReplaysOriginalObservationBeforeLaterTurn` |
| 13 结束与扫描竞态 | 组合 | 两种扫描顺序、重启与截止点；未对所有缺口做多进程杀停。 | `B:close_after_lease_uses_the_same_cutoff_in_both_scan_orders`、`B:close_and_restarted_scan_keep_lease_cutoff_and_no_change_gap` |
| 14 建场可用与回执恢复 | 组合 | 双开关、原命令补查、不重建；缺双向专用长场配置。 | `B:live_recovery_requires_both_switches_and_returns_persisted_progress`、`I:LiveUnknownStartReconstructionUsesExactReadOnlyStatusWithoutSecondPost` |
| 15 人工更正入库 | 组合 | 否定、时间、单字段更正及原版本重放；未穷举字段组合。 | `B:owner_correction_scopes_denial_and_period_in_preview_and_confirmed_content`、`B:v5_facet_only_correction_needs_same_preview_and_replays_original_version` |
| 16 原稿与更正稿 | 组合 | 超长可删短、草稿恢复、版本变化拦截；未覆盖全部跨端乱序操作。 | `I:OversizedDraftPreservesPreviousRevisionAndCanBeShortened`、`I:LiveThemeEditorRestoresDraftAndBlocksChangedVersion` |
| 17 积压误停 | 组合 | 持续积压与停止时限；未模拟每种长时间离线采样。 | `I:RecoveryPressureRequiresSustainedStallAndOnlyStopsOnce`、`I:RecoveryPressureStopHasFiveSecondDeadlineWithoutUtteranceFinal` |
| 18 列表部分失败 | 通过 | 单路失败时保留错误，只重试失败来源，按来源分页。 | `I:PhaseFourIndependentInboxFailureAndScopedRetry`、`B:inbox_applies_source_before_cursor_and_page_limit` |
| 19 正式记忆修订与补查 | 组合 | 原回执绑定和数据库跨页修订；缺双端并发、进程故障后 v2/v3 串测。 | `B:facet_revision_preview_is_read_only_and_bound_to_original_receipt`、`P:formal_pages_correction_export_and_revocation` |
| 20 问句与陈述 | 通过 | 标点、纯问句及混合问答不提升为错误事实。 | `B:question_punctuation_and_mixed_owner_reply`、`B:wrong_semantic_support_never_promotes_owner_question` |
| 21 偏好变化与真实冲突 | 组合 | 区分时段；同一时期冲突要求核对。未穷举重建及双通道。 | `B:past_and_current_preferences_and_degrees_keep_distinct_sources`、`B:visible_current_conflict_requests_review_without_selecting_a_side` |
| 22 正式记忆搜索 | 组合 | 当前可见字段搜索与游标失效；未做同数据集双存储逐页对照。 | `B:only_visible_current_formal_values_are_searched_before_paging`、`B:cursor_is_not_reusable_after_change_or_across_filters` |
| 23 整理被终止 | 组合 | 终止任务按绑定对账、回滚，失效来源不继续；未重启实际部署的 Worker。 | `B:blocked_job_reconciles_only_bound_pending_snapshot_and_rolls_back`、`B:stale_revoked_and_deleted_sources_are_terminally_blocked` |
| 24 整场容量 | 组合 | 100,000/100,001 字符、200 条分段、跨段更正；缺逐段故障矩阵。 | `B:snapshot_envelope_counts_newlines_and_binds_every_segment`、`B:b7_cross_chunk_correction_is_resolved_against_the_whole_session` |
| 25 跨页更正和导出 | 通过 | 独立库 21/101 条跨页更正、章节版本、Markdown 正文及清单，下载前撤权拒绝。 | `P:formal_pages_correction_export_and_revocation`、`P:revocation_survives_download_rejection_transaction` |
| 26 人生记录降级 | 组合 | 归纳失败保留当前事实，章节引用校验版本；未串测降级页切账号。 | `B:profile_returns_current_facts_when_incremental_derivation_fails`、`I:PhaseFourMultipleChapterReferencesAreTiedToParagraphAndVersion` |
| 27 长文与原文核对 | 组合 | 末尾更正优先于截断，长原文重开核对；未穷举两组长文在所有页面的呈现。 | `B:final_year_correction_is_applied_before_display_budget`、`I:PhaseFourLongTranscriptKeepsExactMembershipAfterReopen` |
| 28 人生记录叙事与润色 | 通过 | 核对时间顺序、见面频次和润色事实归属，含缓存命中。 | `B:legacy_template_orders_known_events_and_does_not_infer_closeness`、`B:new_and_cached_polish_cannot_move_a_fact_between_sources` |
| 29 缓存淘汰与失效 | 组合 | 容量、过期和写入间版本变化；未复现多进程交叉淘汰。 | `B:cache_obeys_capacity_bytes_and_idle_expiry`、`B:change_during_cache_publication_forces_a_current_read` |
| 30 同校不同学历 | 组合 | 本科与硕士不同依据，缺本科不拿硕士替代；未穷举顺序及文本长短。 | `B:past_and_current_preferences_and_degrees_keep_distinct_sources`、`B:bachelor_query_never_substitutes_only_masters_evidence` |
| 31 单值事实冲突 | 组合 | 有效冲突不选边，排除主体或时期不同；未穷举别名。 | `B:visible_current_conflict_requests_review_without_selecting_a_side`、`B:conflict_does_not_report_a_different_subject_period_or_object` |
| 32 证据预算与引用 | 通过 | 长组超限仍保留短组；跳过组不冒领引用。 | `B:later_short_group_keeps_its_own_source_after_oversize`、`B:budget_never_cites_unsent_groups` |
| 33 Live 历史重入 | 组合 | 0/10/100 场读盘、合并扫描、损坏项及待补恢复；未覆盖多种混合历史下的真实触控延迟。 | `I:PhaseFourBackgroundDiscoveryIndexesSettledScenesAndRebuildsChangedEntries`、`I:PhaseFourRecentCompletionsDoNotHideOlderWorkOrRewriteProgress` |

## 发布前

1. 补齐跳过的专用运行配置、独立 Swift Package 构建和上表未串跑的关键路径，优先撤权、断线补传、跨端修订与失效缓存。
2. 在受控环境依次安装后端和只读视图、iOS、后台采集及只读授权。不得因统计缺失扩大权限；旧版没有的指标保持未知。
3. 另验真机首字、实际出声、打断停声、恢复聆听、弱网、读屏与热区。出现串场、错版、越权、重复写入或无依据播报时停止受影响路径，不扩大试用。
