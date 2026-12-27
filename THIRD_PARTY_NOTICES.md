# 第三方声明

Linux x64 的 Native Release CLI 包含 simdutf。版权为 Copyright 2021 The simdutf authors。完整 MIT 许可随包保存在 [licenses/MOONBIT-SDK-CREDITS.md](licenses/MOONBIT-SDK-CREDITS.md) 末尾。其他平台的构建也附带这份声明。

- [MoonBit async 0.22.5](https://github.com/moonbitlang/async) （Apache-2.0）作为模块依赖提供异步 I/O 与运行时。
- [MoonBit x 0.5.7](https://github.com/moonbitlang/x) （Apache-2.0）提供依赖快照校验所用的 SHA-256。
- [MoonBit core](https://github.com/moonbitlang/core) （Apache-2.0）来自 MoonBit 工具链。
- [setup-moonbit](https://github.com/hustcer/setup-moonbit) （MIT）在 CI 中安装工具链。
- [actions/checkout](https://github.com/actions/checkout)、[actions/upload-artifact](https://github.com/actions/upload-artifact) 和 [actions/download-artifact](https://github.com/actions/download-artifact)（MIT）用于检出源码、上传和下载产物。CI 和发布工作流均使用完整提交 SHA。
- [Flutter doctor](https://github.com/flutter/flutter) （BSD-3-Clause）和 [Homebrew doctor](https://github.com/Homebrew/brew) （BSD-2-Clause）提供设计参考。本项目未移植这两个项目的实现代码。

项目示例使用自编数据，`pkg.generated.mbti` 由 MoonBit 工具链生成。更多参考见 [生态差异](docs/ecosystem.md)。

包中保存了 [moonbitlang/x 0.5.7 的上游模块声明](licenses/moonbitlang-x-0.5.7.mod.txt)。该版本的安装目录未提供独立 LICENSE，许可依据为其中的 `license = "Apache-2.0"`。打包脚本会比对实际安装的清单。moonbitlang/async 0.22.5 的模块声明和 LICENSE 均标注 Apache-2.0。

随附[固定 SDK 的第三方声明](licenses/MOONBIT-SDK-CREDITS.md)，其中列出 wasm-opt（Binaryen，Apache-2.0）、tcc（LGPL-2.1）和 simdutf（MIT）。该清单描述 SDK 的可选组件。分发前仍需核对目标平台的链接输入与产物。

`native/system.c`、`native/rooted_read.c` 与 `native/version_process.c` 由本项目编写，均使用 Apache-2.0。分发 CLI 时附带项目许可及第三方声明。
