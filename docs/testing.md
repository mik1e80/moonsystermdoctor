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
