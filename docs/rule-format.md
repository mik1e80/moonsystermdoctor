# 声明式规则

使用 UTF-8 JSON，根对象包含 `schema_version: 1` 和 `rules`。可选 `inventory` 提供依赖观测值，`profiles` 提供名称到规则 ID 数组的映射。运行示例见 [examples/doctor.json](../examples/doctor.json)。

每条规则必须提供 `id` 和 `type`。ID、类别和 profile 名称接受 ASCII 字母、数字、点、短横线和下划线，最多 128 字符。可选字段有 `name`、`severity`（info/low/medium/high/critical）、`priority`（数值小的先执行）、`dependencies`、`enabled`、`timeout_ms` 和 `when`。选中规则时同时安排其前置检查。

| type | 专用字段 |
|---|---|
| platform | 无 |
| environment | `key`，可选 `expected` |
| path | `directory`，按完整 PATH 条目比对 |
| tool | `tool`，可选 `constraint`（默认 `*`） |
| dependency | `package`、`constraint`。默认使用 `inventory`，指定 `snapshot` 时读取根目录内的 `moon tree --json` 文件。两种方式均可用 `source` 限定来源。快照还可同时提供 `manifest` 和 `manifest_sha256` 校验项目配置 |
| filesystem | `path`，可选 `access`（exists/read/write/execute）和 `kind`（any/file/directory） |
| configuration | `path`、`fields`。每项包含字段路径数组 `path` 和 `type`（text/number/boolean/object/array），可选 `required`、文本 `allowed`、数值 `minimum` 和 `maximum`（含端点），以及 `requires`（当前字段存在时必须存在的其他字段路径数组） |
| dns | `host` |
| tcp | `host`、`port`（1–65535） |
| resource | `metric`（cpu_count/memory_total_bytes/memory_available_bytes/disk_available_bytes/process_id）和非负整数 `minimum`。磁盘余量可另指定根目录内的目录 `path`。低于阈值默认返回 Warning，设置 `"on_below_minimum": "failed"` 后返回 Failed |

条件使用单键对象，例如 `{"all":[{"present":"HOME"},{"not":{"equals":{"key":"CI","value":"false"}}}]}`。支持 `present`、`equals`、`all`、`any` 和 `not`。条件不匹配产生 Skipped。环境变量名在 Windows 上忽略大小写，在 Unix 上区分大小写。PATH 缺少必需目录时返回 Failed，即使同时存在空条目。

## 显式清单与依赖快照

`inventory` 的值可以是版本字符串，也可以是同时包含 `version` 和非空 `source` 的对象。完整示例见 [inventory.json](../examples/inventory.json)。

```json
{
  "inventory": {
    "example/legacy": "1.2.3",
    "example/library": {"version": "1.2.3", "source": "registry"}
  }
}
```

未声明包时返回 `dependency_missing`。规则要求来源但未提供时返回 `dependency_source_missing`，来源不匹配仍返回 `dependency_source`。指定快照后只采用快照中的版本和来源。CLI 和 `Configuration::context` 保留 `dependency.` 与 `dependency_source.` 两个前缀用于清单，忽略宿主中同名的事实。

指定 `module_file` 可直接读取根目录内已安装模块的 moon.mod.json 或 moon.mod，最多 64 KiB。后者只解析头部的独立字面量 name 和 version 赋值，不解释表达式。模块名必须匹配，来源记为 `module_file`，不能据此断言包来自某个注册表。该选项与快照互斥。

仅快照支持 `transitive: true`，按广度优先遍历可达依赖，证据 `dependency_chain` 记录一条从根的直接依赖开始的最短路径。目标包有多个版本或来源时返回 `dependency_resolution_conflict`。默认只检查直接依赖。无效快照返回 `dependency_snapshot_invalid`，读取失败时优先返回具体文件错误。

配置、快照、清单读取可返回 `file_missing`、`file_permission`、`file_invalid_encoding`、`file_too_large`、`file_link_denied` 或 `path_kind`。无法可靠归因时保留通用读取错误。

在项目根目录运行 `moon tree --json > moon-tree.json` 后，将规则的 `snapshot` 指向 `moon-tree.json`。如需判断快照是否过期，导出时记录 `moon.mod` 或 `moon.mod.json` 的 SHA-256，并在规则中提供根目录相对路径 `manifest` 与 64 位十六进制字符串 `manifest_sha256`。诊断检查根模块的直接依赖。摘要匹配只能说明指定配置文件内容相同，传递依赖和注册表变化应重新导出快照确认。

`memory_available_bytes` 在 Linux 与 macOS 上取空闲内存页，在 Windows 上取 `GlobalMemoryStatusEx` 返回的可用物理内存。为不同平台设置阈值时应以各平台的指标口径为准。

MoonBit 扩展可用 `rule` 与 `Registry::register` 注册异步回调。回调返回 Finding，可以附带证据和建议。完整示例见 [examples/custom_rule](../examples/custom_rule/main.mbt)。
