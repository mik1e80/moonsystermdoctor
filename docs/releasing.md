# 发布准备

模块名称为 `mik1e80/moonsystemdoctor`。当前源码版本为 `0.1.2-rc.1`，安装示例仍指向已发布的 `0.1.1`。正式发布后使用 `moon view` 核对实际注册表版本，再从注册表安装到独立项目验证。

在干净的源码检出目录中使用固定编译器 `0.10.17+d971670cd`、Git 和 tar。以下命令在构建后验证 Release CLI 的 PATH、前置阻塞及配置判定，并打包与复验解压后的文件。

```sh
moon update
moon build --target native --release --deny-warn cmd/doctor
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

逐项比较 BUILD.txt 的源码提交、平台、CLI 版本和工具链与预期构建。SHA256SUMS 覆盖 doctor.exe、LICENSE、THIRD_PARTY_NOTICES.md 和 BUILD.txt。摘要用于发现损坏，下载来源仍须核实。工作流先检查本地解压内容，再由独立运行器下载相同产物复核并执行平台检查。只有 build 与 smoke 两组均通过才可分发。工作流不会自动发布到 Mooncakes。

[候选版本工作流](../.github/workflows/release.yml) 可从 GitHub Actions 手动运行并下载三平台 CLI 产物。正式发布前复核 Apache-2.0 许可、第三方声明、接口差异及 [关键测试](testing.md)。记录已通过验证的提交和工具链版本，并使用有权限的 Mooncakes 账户发布和验证消费者安装。
