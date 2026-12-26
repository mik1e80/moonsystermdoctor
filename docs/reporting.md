# 诊断报告

每项诊断最多接收 256 条证据。任一项超限时，`render_report` 在生成任何输出前返回 `DoctorError`。全部已接收证据均参与该项的敏感值遮蔽，报告只展示前 32 条。不要在调用前简单丢弃含有秘密的尾部证据，应先清理重复的敏感值。

字段按字符上限直接截断，不追加省略号。消息和建议各限 1024 个字符，证据键限 128 个字符、值限 512 个字符。判断结果应使用状态及诊断码，不能从显示文本的长度推断原文是否完整。

JSON 报告的版本为 `schema_version: 1`，字段定义见 [JSON Schema](report.schema.json)。消费者应忽略同一版本新增的字段，并按 `status`、`code` 和顶层的运行完整性字段做判断。

| 字段 | 含义 |
|---|---|
| `completed` | 至少有一项检查，且所有检查均得出了诊断结论 |
| `termination_reason` | `completed`、`cancelled`、`budget_exhausted`、`rule_timeout`、`execution_error`、`no_checks` 或 `checks_not_executed` |
| `summary.total` | 本轮计划产生的结果数量，包含跳过及不支持的检查 |
| `summary.completed_checks` | 得出了诊断结论的检查数量，包括 Passed、Warning 和 Failed |
| `summary.incomplete_checks` | 未得出诊断结论的检查数量，包括 Skipped、Unsupported 和 Error |
| `summary.interrupted_checks` | 未完成检查的子集，包含因取消、预算耗尽或单条规则超时而中止或未启动的检查 |
| `results[].code` | 供程序读取的诊断标识。自定义规则可以定义自己的标识 |

完成状态描述诊断覆盖范围。检查得出 Failed 结论时，仍计为已完成。多种中止原因同时出现时，报告按取消、预算耗尽、单条超时、执行错误的顺序选择首要原因，各规则保留自己的状态和标识。CI 可用 `--require-complete` 要求执行完整，此时未完成且无执行错误的运行返回 1，执行错误仍返回 2。

| 内置 code | 场景 |
|---|---|
| `cancelled` | 运行被取消 |
| `budget_exhausted` | 运行时间预算用尽 |
| `dependency_blocked` | 前置规则没有通过 |
| `timeout` | 单条规则超过时限 |
| `execution_error` | 规则执行异常 |
| `dependency_snapshot_stale` | 依赖快照所对应的模块配置已变化 |
| `dependency_snapshot_manifest` | 快照规则无法读取模块配置 |

程序应保留未知 code 并回退到 `status` 判断。其余内置 code 的默认建议见 `remediation_for`。
