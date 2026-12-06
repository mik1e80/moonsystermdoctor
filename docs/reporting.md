# 诊断报告

JSON 报告的版本为 `schema_version: 1`，字段定义见 [JSON Schema](report.schema.json)。消费者应忽略同一版本新增的字段，并按 `status`、`code` 和顶层的运行完整性字段做判断。

| 字段 | 含义 |
|---|---|
| `completed` | 至少有一个结果，且没有检查被跳过或标记为不支持 |
| `termination_reason` | `completed`、`cancelled`、`budget_exhausted`、`no_checks` 或 `checks_not_executed` |
| `summary.total` | 本轮计划产生的结果数量，包含跳过及不支持的检查 |
| `results[].code` | 供程序读取的诊断标识。自定义规则可以定义自己的标识 |

完成状态描述执行覆盖范围。即使 `completed` 为 true，仍可能存在诊断失败或执行错误。CI 可用 `--require-complete` 要求执行完整，也可用 `--strict` 对警告应用失败退出码。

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
