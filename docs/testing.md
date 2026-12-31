# 关键测试

默认 CI 在三平台以 RC3 运行全部 Native 测试，并进行严格检查、格式及接口快照复核。Windows、Ubuntu 和 macOS 作业使用 PowerShell 的 `Test-Json` 对照 `docs/report.schema.json` 校验 CLI 产生的 JSON。进程测试用原生辅助程序启动子进程，先确认直接运行时父进程退出后子进程仍能写出标记，再验证 Doctor 下该标记没有出现。Windows 还覆盖长路径根目录和受信工具目录。每次候选提交均触发完整 Native 套件。

```sh
moon check --target native --deny-warn
moon fmt --check
moon test --target native --deny-warn
moon test --target native --deny-warn scheduler_test.mbt scheduler_concurrency_test.mbt environment_test.mbt condition_test.mbt config_test.mbt configuration_test.mbt config_constraints_test.mbt dependency_snapshot_test.mbt report_test.mbt security_test.mbt remediation_test.mbt version_test.mbt
moon test --target native --deny-warn native/filesystem_test.mbt native/writable_test.mbt native/toolchain_test.mbt native/toolchain_wbtest.mbt native/network_test.mbt native/resources_test.mbt native/boundary_test.mbt native/environment_wbtest.mbt cli/options_test.mbt
moon build --target native --deny-warn cmd/doctor
moon run scripts/verify_cli.mbtx
```

调度验证覆盖依赖环、错误隔离、超时、并发槽位复用和 4,096 条规则的依赖链。宿主验证覆盖有界文件读取、真实版本命令、loopback 连接和资源读数。CLI 脚本验证退出码 0/1/2、JSON 和未完成运行判定，并将结果保存到 `_build/evidence/cli.json`。远程工作流按平台上传这份证据。

JS 与 Wasm GC 使用可移植测试文件，避免编译依赖 Native 接口的宿主包。可直接在仓库根目录运行以下命令。平台结论和 CI 记录见 [兼容性](compatibility.md)。

```sh
moon test --target js version_test.mbt report_test.mbt condition_test.mbt config_test.mbt configuration_test.mbt config_constraints_test.mbt dependency_snapshot_test.mbt
moon test --target wasm-gc version_test.mbt report_test.mbt condition_test.mbt config_test.mbt configuration_test.mbt config_constraints_test.mbt dependency_snapshot_test.mbt
```

## 功能验收对照

| 检查范围 | 关键验证入口 | 验收依据 |
|---|---|---|
| JSON 规则、扩展规则、profile 和类别 | `config_test.mbt`、`examples/custom_rule` | 自动包含多级前置项，拒绝失效选择，外部回调可运行 |
| 依赖图、优先级、并发与隔离 | `scheduler_test.mbt`、`scheduler_concurrency_test.mbt` | 拒绝环与缺失前置，验证运行中就绪优先级、超时、取消、错误隔离和计划顺序 |
| 环境与工具 | `environment_test.mbt`、`native/toolchain_test.mbt`、`native/toolchain_wbtest.mbt` | 查看 OS 和架构，按平台匹配环境变量与 PATH，拒绝非白名单工具，实际调用固定版本命令 |
| 依赖版本及来源 | `dependency_snapshot_test.mbt`、`version_test.mbt`、`examples/inventory.json` | 校验版本、来源、直接依赖、过期快照、来源缺失和同名环境变量 |
| 文件与配置 | `native/filesystem_test.mbt`、`native/writable_test.mbt`、`configuration_test.mbt`、`config_constraints_test.mbt` | 检查路径类型、权限、读取上限和 JSON 约束，预检写权限不创建或改写受检文件 |
| 宿主计数与网络 | `native/resources_test.mbt`、`native/network_test.mbt` | 读取 CPU、内存、目录空间和 PID，DNS 和 TCP 默认跳过，授权后只测试本机 |
| 诊断和 CI | `report_test.mbt`、`security_test.mbt`、`remediation_test.mbt`、`scripts/verify_cli.mbtx` | 三种报告提供诊断码、建议和证据。验证脱敏、退出码 0/1/2、执行错误优先级和未完成运行 |
| 平台替换 | `examples/basic`、`security_test.mbt` | Mock 不执行宿主操作，缺少探测能力时明确返回 Unsupported |

## 条件与报告边界

Native、JS 和 Wasm GC 的 `condition_test.mbt` 验证配置加载时计入所有分支，含根节点的 1024 个节点可以通过，1025 个节点必须触发复杂度错误。三平台 CI 根据本次 `_build/evidence/cli.json` 中的 `json_report` 标记逐份检查报告，缺少默认场景、文件缺失或不符合 Schema 均会失败。

## 当前分支的发布前检查

先在干净检出运行 `python -B scripts/capture_release_evidence.py` 生成带摘要的构建记录，再按 [发布流程](releasing.md) 构建 Release CLI。`moon run scripts/verify_quality.mbtx` 覆盖 PATH、前置阻塞、配置约束和未知指标。`moon run scripts/package_cli.mbtx` 要求固定编译器，检查提交、版本、许可文件和摘要，并解压执行 CLI。打包成功不能证明注册表已更新。

当前 Mooncakes 已发布 0.1.5，使用固定 RC3。历史 CI 中 `scripts/verify_consumer.mbtx` 固定既有 0.1.4 基线（候选源码验证时尚未发布 0.1.5）；发布后的 0.1.5 匿名独立验证另见[验收证据](acceptance.md)。在 RC3 复核时，在构建 Debug CLI 后执行 `moon run scripts/verify_cli.mbtx`。旧版差异见 [版本策略](../README.md#预发布版本与候选包)。提交前用固定 SDK 执行 `moon info --target native`，避免混入不同编译器生成的接口格式差异。

## 历史记录 · 0.1.2-rc.1

| 验证 | 结果 |
|---|---|
| Windows Native 定向套件 | 36 项核心检查与 6 项宿主和 CLI 检查通过 |
| JS 定向套件 | 22 项通过 |
| Wasm GC 定向套件 | 17 项通过 |
| Windows CLI | 15 个场景通过，含 `--require-complete`、来源错误、环境隔离和三种报告 |
| 库调用 | Mock 示例和自定义规则示例运行通过 |
| 依赖快照 | 本机 `moon tree --json` 实际导出后，直接依赖 moonbitlang/async 的版本和 registry 来源检查通过 |

上表只记录当时使用编译器 `0.10.17+d971670cd` 运行的定向测试。正式版 0.1.2 已发布，表中结果仅适用于该候选构建。Linux 和 macOS 的结论以对应提交的 CI 为准。

此前候选构建已完成打包、Native 发布构建和本地工作区的独立消费者验证。该记录不代表新提交已发布或经过注册表安装验证。

Native 加固定向验证使用 `moon build --target native cmd/doctor` 和 `moon build --target native internal/probe_fixture` 构建两个程序，再运行 `moon run scripts/verify_native_hardening.mbtx`。脚本在临时目录验证探测工具正常退出、单条超时、总预算耗尽和输出超限时派生进程终止，检查报告完整性和 `--require-complete` 退出码，并在 Windows 验证 junction、ACL 和长路径。
