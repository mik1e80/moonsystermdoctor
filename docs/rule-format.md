# 声明式规则

使用 UTF-8 JSON，根对象包含 `schema_version: 1` 和 `rules`。可选 `inventory` 提供包名到已观察版本的映射，`profiles` 提供名称到规则 ID 数组的映射。运行示例见 [examples/doctor.json](../examples/doctor.json)。

每条规则必须提供 `id` 和 `type`。ID、类别和 profile 名称接受 ASCII 字母、数字、点、短横线和下划线，最多 128 字符。可选字段有 `name`、`severity`（info/low/medium/high/critical）、`priority`（数值小的先执行）、`dependencies`、`enabled`、`timeout_ms` 和 `when`。选中规则时同时安排其前置检查。

| type | 专用字段 |
|---|---|
| platform | 无 |
| environment | `key`，可选 `expected` |
| path | `directory`，按完整 PATH 条目比对 |
| tool | `tool`，可选 `constraint`（默认 `*`） |
| dependency | `package`、`constraint`。默认使用 `inventory`，可指定 `snapshot`（根目录内的 `moon tree --json` 文件）及 `source`（例如 `registry`）。同时提供 `manifest` 和 `manifest_sha256` 可验证快照对应的项目配置 |
| filesystem | `path`，可选 `access`（exists/read/write/execute）和 `kind`（any/file/directory） |
| configuration | `path`、`fields`。每项包含字段路径数组 `path` 和 `type`（text/number/boolean/object/array），可选 `required`、文本 `allowed`、数值 `minimum` 和 `maximum`（含端点），以及 `requires`（当前字段存在时必须存在的其他字段路径数组） |
| dns | `host` |
| tcp | `host`、`port`（1–65535） |
| resource | `metric`（cpu_count/memory_total_bytes/memory_available_bytes/disk_available_bytes/process_id）和非负整数 `minimum`。磁盘余量可另指定根目录内的目录 `path`。低于阈值默认返回 Warning，设置 `"on_below_minimum": "failed"` 后返回 Failed |

条件使用单键对象，例如 `{"all":[{"present":"HOME"},{"not":{"equals":{"key":"CI","value":"false"}}}]}`。支持 `present`、`equals`、`all`、`any` 和 `not`。条件不匹配产生 Skipped。

在项目根目录运行 `moon tree --json > moon-tree.json` 后，将规则的 `snapshot` 指向 `moon-tree.json`。如需判断快照是否过期，导出时记录 `moon.mod` 或 `moon.mod.json` 的 SHA-256，并在规则中提供根目录相对路径 `manifest` 与 64 位十六进制字符串 `manifest_sha256`。诊断检查根模块的直接依赖。摘要匹配只能说明指定配置文件内容相同，传递依赖和注册表变化应重新导出快照确认。

`memory_available_bytes` 在 Linux 与 macOS 上取空闲内存页，在 Windows 上取 `GlobalMemoryStatusEx` 返回的可用物理内存。为不同平台设置阈值时应以各平台的指标口径为准。

MoonBit 扩展可用 `rule` 与 `Registry::register` 注册异步回调。回调返回 Finding，可以附带证据和建议。完整示例见 [examples/custom_rule](../examples/custom_rule/main.mbt)。
