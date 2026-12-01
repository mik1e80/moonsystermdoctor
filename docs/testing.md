# 关键测试

本轮按文件运行关键测试，CI 使用同样的选择方式。

```sh
moon check --target native --deny-warn
moon fmt --check
moon test --target native --deny-warn scheduler_test.mbt scheduler_concurrency_test.mbt config_constraints_test.mbt dependency_snapshot_test.mbt config_test.mbt report_test.mbt security_test.mbt remediation_test.mbt
moon test --target native --deny-warn native/filesystem_test.mbt native/writable_test.mbt native/toolchain_test.mbt native/network_test.mbt native/resources_test.mbt native/boundary_test.mbt native/environment_wbtest.mbt cli/options_test.mbt
moon build --target native --deny-warn cmd/doctor
moon run scripts/verify_cli.mbtx
```

调度验证覆盖依赖环、错误隔离和超时。宿主验证覆盖有界文件读取、真实版本命令、loopback 连接和资源读数。CLI 脚本检查九个场景，验证退出码 0/1/2、JSON 可解析性和失败后独立规则继续执行，并将结果保存到 `_build/evidence/cli.json`。远程工作流按平台上传这份证据。

JS 与 Wasm GC 各运行 `version_test.mbt` 和 `report_test.mbt`，用于验证可移植逻辑。平台结论和 CI 记录见 [兼容性](compatibility.md)。
