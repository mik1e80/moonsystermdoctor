# 关键测试

默认 CI 按文件运行关键测试。完整 Native 测试可手动运行：在 Actions 中打开 Focused diagnostic verification，选择工作分支，启用 `full_native`。完整测试单独显示为 `native-full`。

```sh
moon check --target native --deny-warn
moon fmt --check
moon test --target native --deny-warn scheduler_test.mbt scheduler_concurrency_test.mbt config_constraints_test.mbt dependency_snapshot_test.mbt config_test.mbt report_test.mbt security_test.mbt remediation_test.mbt version_test.mbt
moon test --target native --deny-warn native/filesystem_test.mbt native/writable_test.mbt native/toolchain_test.mbt native/toolchain_wbtest.mbt native/network_test.mbt native/resources_test.mbt native/boundary_test.mbt native/environment_wbtest.mbt cli/options_test.mbt
moon build --target native --deny-warn cmd/doctor
moon run scripts/verify_cli.mbtx
```

调度验证覆盖依赖环、错误隔离、超时、并发槽位复用和 4,096 条规则的依赖链。宿主验证覆盖有界文件读取、真实版本命令、loopback 连接和资源读数。CLI 脚本验证退出码 0/1/2、JSON 和未完成运行判定，并将结果保存到 `_build/evidence/cli.json`。远程工作流按平台上传这份证据。

JS 与 Wasm GC 工作流选择版本、报告、配置、依赖快照四个文件，具体执行范围由各后端支持的测试类型决定。平台结论和 CI 记录见 [兼容性](compatibility.md)。

## 0.1.2-rc.1 本地验证

| 验证 | 结果 |
|---|---|
| Windows Native 定向套件 | 31 项通过 |
| JS 定向套件 | 11 项通过 |
| Wasm GC 定向套件 | 8 项通过 |
| Windows CLI | 10 个场景通过，含 `--require-complete` |
| 候选包 | 源码打包和 Native 发布构建成功 |
| 独立 MoonBit 项目 | 通过本地工作区引用候选版，验证了宿主文件读取和 JSON 报告生成 |

本地验证使用编译器 `0.10.17+d971670cd`，未运行全量测试。候选版未发布到 Mooncakes，Linux 和 macOS 的结论以候选提交对应的 CI 为准。

Native 加固定向验证使用 `moon build --target native cmd/doctor` 和 `moon build --target native internal/probe_fixture` 构建两个程序，再运行 `moon run scripts/verify_native_hardening.mbtx`。脚本在临时目录验证探测工具正常退出、单条超时、总预算耗尽和输出超限时派生进程终止，检查报告完整性和 `--require-complete` 退出码，并在 Windows 验证 junction、ACL 和长路径。
