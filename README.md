# MoonSystemDoctor

Modular development environment diagnostics, implemented primarily in MoonBit.

MoonSystemDoctor 是只读开发环境诊断库与 CLI：把工具链、依赖、文件、配置和网络检查组织成可组合规则，输出证据、稳定错误码和修复建议。适用于项目启动前检查及 CI 环境预检。

仓库地址保留 `moonsystermdoctor` 的既有拼写；产品名为 MoonSystemDoctor，模块名为 `mik1e80/moonsystemdoctor`。

本分支新增功能请从源码运行。Mooncakes 0.1.3 不包含本轮新增的本地模块观测、传递依赖分析、扩展工具和报告对比。参见[项目接入与故障复现](docs/integration.md)及[性能基准](benchmarks/README.md)。

## 已实现

| 能力 | 实现范围 |
|---|---|
| 核心模型 | Passed / Warning / Failed / Skipped / Unsupported / Error，严重程度、证据、建议、耗时 |
| 规则与调度 | 注册/注销/启停、优先级、DAG 验证、依赖阻塞、单项错误隔离、异步超时、取消令牌、总预算 |
| 条件 | 有界 AND / OR / NOT、变量存在性与相等判断 |
| 环境与工具链 | OS/架构、环境变量、PATH 完整条目检查，包括 moon/moonc/git/cc/clang/gcc 的版本命令 |
| 依赖 | 版本清单、已安装模块元数据、Moon 快照、传递依赖路径与冲突、SemVer 约束和来源检查 |
| 文件与配置 | 根目录边界、文件类型和权限、有界 UTF-8 读取、JSON 类型、数值范围与字段依赖 |
| 网络与资源 | 显式授权的 DNS/TCP、CPU 数、内存总量和可用量、目录所在磁盘空间、当前进程 ID |
| 报告与 CLI | Text/JSON/Markdown、敏感证据脱敏、profile/category/config、稳定退出码 |

资源计数器使用一个小型 C 系统接口文件；规则、解析、版本判断、调度、CLI、报告和验证脚本均为 MoonBit。
平台验证范围见 [兼容性](docs/compatibility.md)，安全限制见 [安全模型](docs/security.md)。

## 快速开始

需要 MoonBit 编译器 `0.10.17+d971670cd`（本仓库固定验证版本）、Native C 编译器及 Git。CI 使用相同版本，不自动升级本机工具链。

```sh
git clone https://github.com/mik1e80/moonsystermdoctor.git
cd moonsystermdoctor
moon update
moon check --target native --deny-warn
moon run cmd/doctor -- check
moon run cmd/doctor -- rules list
moon run cmd/doctor -- version
```

默认检查 OS/架构、Moon、MoonBit 编译器、Git、`moon.mod` 可读性和三项资源。检查其他项目可使用 `--root /path/to/project`。使用旧格式的项目可自行声明 `moon.mod.json` 文件规则。网络探测需要显式启用。

```sh
moon run cmd/doctor -- check --config examples/doctor.json --profile development
moon run cmd/doctor -- check --category toolchain --jobs 4 --format json
moon run cmd/doctor -- check --config examples/moon-dependency.json --format json
moon run cmd/doctor -- check --config examples/inventory.json --category dependency --format json
moon run cmd/doctor -- check --config examples/doctor.json --profile network --allow-network
moon run cmd/doctor -- check --config examples/doctor.json --profile development --format markdown
moon run cmd/doctor -- check --config examples/failure.json
```

最后一条命令有意返回 1，演示缺失文件、依赖阻塞和独立规则继续执行。`examples/doctor.json` 与 `examples/inventory.json` 中的依赖均为演示数据。带来源的清单对象从 0.1.2 开始支持。

## 构建独立 CLI

```sh
moon build --target native --release cmd/doctor
```

产物：`_build/native/release/build/cmd/doctor/doctor.exe`（Moon 的 Native 产物在 Unix 上也使用此扩展名）。可将其复制/重命名为 `moon-system-doctor`，Windows 使用 `.exe`。

| 退出码 | 含义 |
|---|---|
| 0 | 无失败或执行异常；默认允许警告/跳过/不支持 |
| 1 | 存在 Failed；`--strict` 下也包括 Warning/Skipped/Unsupported；`--require-complete` 下也包括未完成运行 |
| 2 | 参数/配置错误或规则执行 Error；高于诊断失败优先级 |

## 库和扩展规则

下面的最小示例使用 0.1.3，与仓库的 `examples/basic` 使用相同的包别名和直接依赖。

在新目录建立 `moon.mod`。

```moonbit
name = "example/doctor_client"
version = "0.1.0"
preferred_target = "native"

import {
  "mik1e80/moonsystemdoctor@0.1.3",
  "moonbitlang/async@0.22.5",
}
```

在同一目录建立 `moon.pkg`。

```moonbit
import {
  "mik1e80/moonsystemdoctor" @doctor,
  "moonbitlang/async",
}

pkgtype(kind: "executable")
```

将以下内容保存为 `main.mbt`。也可以直接复制 [basic 示例](examples/basic/main.mbt)。

```moonbit
///|
async fn main {
  let registry = @doctor.Registry::new()
  registry.register(@doctor.environment_rule("mode", "MODE", expected="ci"))
  let results = @async.with_timeout(5000, () => {
    registry.run(@doctor.context(facts={ "MODE": "ci" }))
  })
  println(@doctor.render_report(results, "text"))
}
```

在该目录运行下列命令。最小示例使用模拟数据，应输出 `env_present` 和 `passed=1`。

```sh
moon update
moon run --target native .
```

在 `moon.pkg` 中导入 `mik1e80/moonsystemdoctor` 即可使用诊断 API。需要真实宿主探测时，另外导入 `mik1e80/moonsystemdoctor/native`，并使用 Native 后端。
`examples/custom_rule/main.mbt` 展示第三方包如何定义异步回调、注册并运行规则：

```sh
moon run examples/basic
moon run examples/custom_rule
```

公开 API 由根目录及各包的 `pkg.generated.mbti` 描述。宿主集成可实现 `Platform` Trait，或使用 `MockPlatform` 构造可重复故障环境。

## 预发布版本与候选包

从 0.1.3 起，`*` 接受合法的预发布版本。工具检查只有稳定版下限且包含端点时，按 SemVer 优先级比较。例如 `>=0.10.7` 接受 `moonc 1.0.0-rc1`，拒绝 `0.10.7-rc1`。有界区间及非通配依赖约束仍需显式提及同一主、次、补丁版本的预发布号。0.1.2 使用原有策略，如需匹配上述编译器可显式配置 `>=1.0.0-rc1`。构建工具链与运行时 PATH 中的工具链可能不同。

[候选包工作流](.github/workflows/release.yml) 按平台生成 `doctor.tar.gz` 和 `doctor.tar.gz.sha256`。下载对应平台产物后，先核对压缩包摘要，再解压检查内部文件及构建来源。详见[发布与校验步骤](docs/releasing.md)。

## 验证与文档

默认 CI 运行三平台的关键测试和 CLI 验证。完整 Native 测试可从 Actions 单独启用。具体命令和证据见 [测试说明](docs/testing.md)。

- [架构](docs/architecture.md) · [功能边界](docs/scope.md) · [规则格式与扩展](docs/rule-format.md)
- [安全模型](docs/security.md) · [兼容性](docs/compatibility.md) · [实施映射](docs/implementation.md)
- [生态差异与参考](docs/ecosystem.md) · [发布准备](docs/releasing.md)
- [贡献指南](CONTRIBUTING.md) · [第三方声明](THIRD_PARTY_NOTICES.md) · [路线图](ROADMAP.md)

Apache-2.0，见 [LICENSE](LICENSE)。
