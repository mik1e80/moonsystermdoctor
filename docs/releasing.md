# 发布准备

模块名称为 `mik1e80/moonsystemdoctor`。当前源码和安装示例版本均为 `0.1.3`。正式发布后使用 `moon view` 核对实际注册表版本，再从注册表安装到独立项目验证。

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

逐项比较 BUILD.txt 的源码提交、平台、CLI 版本和工具链与预期构建。SHA256SUMS 覆盖 doctor.exe、LICENSE、NOTICE、THIRD_PARTY_NOTICES.md、BUILD.txt 和 licenses 目录内的上游模块声明及 SDK 声明。打包时仅忽略模块声明的 CRLF 与 LF 差异。升级依赖或 SDK 时，先复核上游许可并同步这两份材料。工作流先检查本地解压内容，再由独立运行器下载相同产物复核并执行平台检查。只有 build 与 smoke 两组均通过才可分发。工作流不会自动发布到 Mooncakes。

### Native 链接复核

[Linux 构建记录](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52071839949/job/161008240947) 显示 CLI 中有 simdutf 的实现符号。Linux 和 macOS 构建保存二进制摘要、动态依赖和符号表。检测到 simdutf 时，从实际分发压缩包提取 SDK 声明，规范化换行后比对已审阅全文的 SHA-256。更新该文件时需重新核对 MIT 正文并同步工作流摘要。检测到 TinyCC 或 Binaryen 相关符号时阻止分发，等待复核。

在 Windows x64 上用固定 SDK 和 MSVC 14.51 构建本轮 Release 样本，链接器的 `/MAP` 映射显示 `libruntime:runtime-runtime.obj`。未见 Binaryen、TinyCC 或 simdutf 的具名链接输入或符号。`dumpbin /DEPENDENTS` 列出的直接依赖为 WS2_32、IPHLPAPI、KERNEL32、dbghelp、SHELL32 和 bcrypt。样本 SHA-256 为 `b871f0bc4ef8a144f4fcfe99045f5103262a82bb736a3608384ddc1066521b7d`。

该记录仅适用于这个样本。发布其他二进制时，核对相应构建的链接映射与动态依赖（Linux 可用 `readelf -d`，macOS 可用 `otool -L`）。仅查动态库不能排除静态链接。若引入其他组件，先复核其许可并补齐材料。

[候选版本工作流](../.github/workflows/release.yml) 可从 GitHub Actions 手动运行并下载三平台 CLI 产物。正式发布前复核 Apache-2.0 许可、第三方声明、接口差异及 [关键测试](testing.md)。记录已通过验证的提交和工具链版本，并使用有权限的 Mooncakes 账户发布和验证消费者安装。
