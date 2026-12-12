# 生态与设计参考

检索日期：2026-12-01。执行 `moon search doctor --limit 8`、`moon search system --limit 8`、`moon search dotenv --limit 5`。
结果有界，不代表对 Mooncakes 全量去重。

| 项目 | 来源 / 许可 | 已有职责 | 本项目差异 |
|---|---|---|---|
| moon_doctor 0.3.0 | https://github.com/sheldonshi115/moon-doctor | 仓库静态分析、发布准备、质量评分 | 实际宿主环境检查、异步诊断接口与 DAG 调度；不做仓库评分 |
| MoUI / Proton doctor | https://github.com/wzzc-dev/MoUI / https://github.com/moonbit-community/proton | 各自框架环境检查 | 可复用且不绑定 GUI 框架的诊断库 |
| dotenv | https://github.com/moonbit-community/dotenv-mbt | 环境变量文件加载 | 只验证变量，不重做 dotenv 加载器 |
| async 0.22.5 | https://github.com/moonbitlang/async / Apache-2.0 | 文件、进程、网络、超时基础设施 | 复用平台能力，诊断模型与判断由本项目实现 |
| Moon | https://github.com/moonbitlang/moon | 构建与包管理 | 不安装依赖或执行构建，只检查用户声明的版本事实 |
| Flutter doctor | https://github.com/flutter/flutter / BSD-3-Clause | Flutter 开发环境诊断 | 参考 validator/结果/建议分离思想，无源码移植 |
| Homebrew doctor | https://github.com/Homebrew/brew / BSD-2-Clause | Homebrew 环境检查 | 参考只读检查与可操作建议，无源码移植 |

MoonTelemetry 负责持续遥测；MoonHarness 负责测试任务执行；MoonDevStack 负责开发栈编排。
本项目只提供一次性环境诊断，不接管以上职责。

2026-12-06 复核 [Moon Doctor v0.3.0](https://github.com/sheldonshi115/moon-doctor) 的公开用法与配置。两者均有规则配置、严格模式和结构化报告。Moon Doctor 的 release profile 检查项目元数据、许可、测试示例及 CI 文件，并给出仓库评分。MoonSystemDoctor 对实际工具链、文件权限、资源和显式启用的网络目标执行检查，提供可被其它 MoonBit 项目调用的异步规则调度。

当前赛事规则来源：https://moonbitlang.github.io/Hackathon2026/ （2026-12-01 核对）。
以 MoonBit 为主、公开持续提交、必要测试和可运行示例；不承诺审核结果或报名窗口。
