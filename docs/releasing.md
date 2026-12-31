# 发布准备

模块名称为 `mik1e80/moonsystemdoctor`。README 区分当前源码模块发布与待验证的独立二进制候选。0.1.5 源码模块精确发布与公开安装记录见[验收证据](acceptance.md)。候选验证独立安装源码归档；不可在候选发布前将历史注册表消费者写成尚未发布的版本。发布后使用 `moon view` 核对实际注册表版本，并从注册表安装到全新独立项目执行 README 示例。

在干净的源码检出目录中使用固定编译器 `1.0.0-rc3+59b6157b9`、Git、tar、Python 3 及目标平台二进制检查工具。以下命令在构建后验证 Release CLI 的 PATH、前置阻塞及配置判定，并打包与复验解压后的文件。

```sh
moon update
python scripts/capture_release_evidence.py
moon run scripts/verify_quality.mbtx
moon run scripts/package_cli.mbtx
```

在 Actions 下载目标系统的产物并解开外层 ZIP。在空目录中使用 Linux 或 Git Bash 执行以下命令。macOS 使用 `shasum -a 256 -c` 代替 `sha256sum -c`。

```sh
sha256sum -c doctor.tar.gz.sha256
tar -xzf doctor.tar.gz
sha256sum -c SHA256SUMS
cat BUILD.txt
./doctor.exe version
./doctor.exe rules list
```

逐项比较 BUILD.txt 的源码提交、平台、CLI 版本和工具链与预期构建。SHA256SUMS 覆盖 doctor.exe、LICENSE、NOTICE、THIRD_PARTY_NOTICES.md、SDK-CREDITS.md、MIMALLOC-LICENSE、LIBBACKTRACE-NOTICE、MOONBIT-CORE-LICENSE、MOONBIT-CORE-NOTICE、MOONBIT-CORE-METADATA、MOONBIT-ASYNC-LICENSE、MOONBIT-ASYNC-METADATA、MOONBIT-X-METADATA、BUILD.txt 和 RELEASE-EVIDENCE.txt。证据包含实际构建日志、明确标记为计划的 dry-run、二进制动态依赖报告及工具链/产物摘要；打包会核对证据的提交及产物摘要。脚本从 `moon version --all` 的编译器位置找到 SDK，校验 core、async、x 的版本和许可声明，再原样复制上游材料；缺失材料时打包失败。摘要用于发现损坏，下载来源仍须核实。工作流先检查本地解压内容，再由独立运行器下载相同产物复核并执行平台检查。只有 CI、build 与 smoke 均通过，且逐平台链接与许可审查完成，才可分发。工作流不会自动发布到 Mooncakes。

[候选版本工作流](../.github/workflows/release.yml) 在提交推送、PR 或手动触发后构建三平台 CLI 候选包；可从 GitHub Actions 下载通过验证的对应提交产物。正式发布前复核 Apache-2.0 许可、第三方声明、接口差异及 [关键测试](testing.md)。记录已通过验证的提交和工具链版本，并使用有权限的 Mooncakes 账户发布和验证消费者安装。

发布材料不能代替链接审计。自动生成的 RELEASE-EVIDENCE.txt 不作许可证审计结论；即使 CI 全绿，也须由维护者逐平台核对链接输入、静态符号和上游版本，必要时补充许可证及义务，再决定分发。对每个候选平台保存实际链接命令及二进制依赖检查结果：Linux 可用 `readelf -d doctor.exe`（动态依赖）、`nm -C doctor.exe`（未裁剪二进制的静态符号），macOS 可用 `otool -L` 和 `nm`，Windows 可用对应编译器的链接输出和 `dumpbin /dependents`。例如 Linux Release CLI 实测包含 simdutf 及 mimalloc 静态符号，构建计划列出 `libbacktrace.a`；这些证据不能仅通过动态依赖列表获得。相应材料已随包保留，来源和观察范围见 [第三方声明](../THIRD_PARTY_NOTICES.md)，不代表其他平台已经验证。未检测到某个符号并不等于未链接；仍须核对构建输入及目标平台实际使用的第三方组件，补齐所需许可证和通知。只在 Windows、macOS、Linux 对应构建与独立 smoke 都成功后才可宣布三平台候选包通过。
