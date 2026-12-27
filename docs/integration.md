# 从开发机到 CI

在项目根目录执行 `moon update` 和 `moon build cmd/doctor --target native`。示例读取本仓库的 moon.mod、实际安装的 async 模块和本机编译器。切换到其他项目时，指定 `--root`，将 [preflight.json](../examples/preflight.json) 复制到新根目录下并调整模块名、路径和约束。

## 复现失败与恢复

在 PowerShell 7 中执行以下命令。重定向由调用者完成。不要把含实际环境信息的报告提交到 Git。

```powershell
$doctor = './_build/native/debug/build/cmd/doctor/doctor.exe'
& $doctor check --config examples/preflight.json --profile local
$env:PROJECT_MODE = 'dev'
& $doctor check --config examples/preflight.json --profile ci --format json | Set-Content -Encoding utf8NoBOM _build/before.json
$env:PROJECT_MODE = 'ci'
& $doctor check --config examples/preflight.json --profile ci --format json | Set-Content -Encoding utf8NoBOM _build/after.json
& $doctor compare --before _build/before.json --after _build/after.json
```

当编译器和模块满足约束时，第一次 CI 预检返回 1，policy 为 env_invalid，prepare 为 dependency_blocked。第二次返回 0，两项通过。compare 按规则 ID 对照状态和诊断码，忽略耗时、顺序、消息和证据。新增或删除的一侧为 null。两份输入均须为根目录内的 v1 JSON 报告，每份最多 1 MiB，规则 ID 不得重复。仅校验比较所需的字段。无变化返回 0，有变化（包括改善）返回 1，输入错误返回 2。

在 GitHub Actions 的 checkout、安装 SDK 和 moon update 步骤后加入以下检查。失败将阻止后续默认步骤。库接入可复用 [自定义策略](../examples/custom_rule/main.mbt)，其回调使用传入的 PROJECT_MODE 模拟事实。运行 `moon run scripts/verify_consumer.mbtx` 可在独立临时项目从注册表验证已发布版本。

```yaml
- run: moon build cmd/doctor --target native
- name: Check project prerequisites
  env:
    PROJECT_MODE: ci
  run: ./_build/native/debug/build/cmd/doctor/doctor.exe check --config examples/preflight.json --profile ci --require-complete
```

## 扩展工具

```powershell
& $doctor check --config examples/polyglot.json --profile node --trusted-tools 'C:\Program Files\nodejs'
```

目录必须是调用者信任的绝对路径，替换整个 PATH 搜索列表。工具文件解析后的路径也必须在受信目录内。库调用者可以使用 Host::with_trusted_tools 提供多个目录。扩展工具使用首个受信目录作为工作目录。命令参数不可配置。

| 工具 | 固定参数 |
|---|---|
| node、npm、python、python3、rustc、cargo、cmake | --version |
| java | -version |
| go | version，要求环境变量 GOTOOLCHAIN=local |

Windows 只查找 .exe，拒绝 npm.cmd 等脚本。优先选用实际安装目录，避免使用会联网安装的版本管理代理。子进程继承环境，使用受控环境并清理 NODE_OPTIONS、JAVA_TOOL_OPTIONS 等注入选项。工具自身行为不由网络探测开关控制。工具输出只识别指定横幅；Java、Go 的一段和两段数字版本补零。工具失败时核对报告中的工具名、观测版本和约束，再在相同目录执行固定命令确认。

## 传递依赖

运行 `moon tree --json > _build/tree.json` 后可配置下面的规则。只检查从根可达的目标，不执行依赖求解。冲突时先统一版本和来源，再重新导出。

```json
{"schema_version":1,"rules":[{"id":"async","type":"dependency","package":"moonbitlang/async","snapshot":"_build/tree.json","transitive":true,"constraint":"^0.22.5"}]}
```
