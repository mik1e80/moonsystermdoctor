# 第三方声明

- [MoonBit async 0.22.5](https://github.com/moonbitlang/async) （Apache-2.0）作为模块依赖提供异步 I/O 与运行时。
- [MoonBit x 0.5.7](https://github.com/moonbitlang/x) （Apache-2.0）提供依赖快照校验所用的 SHA-256。
- [MoonBit core](https://github.com/moonbitlang/core) （Apache-2.0）来自 MoonBit 工具链。
- [setup-moonbit](https://github.com/hustcer/setup-moonbit) （MIT）在 CI 中安装工具链。
- [actions/checkout](https://github.com/actions/checkout) 与 [actions/upload-artifact](https://github.com/actions/upload-artifact) （MIT）用于检出源码和上传 CI 产物。发布工作流使用完整提交 SHA。
- [Flutter doctor](https://github.com/flutter/flutter) （BSD-3-Clause）和 [Homebrew doctor](https://github.com/Homebrew/brew) （BSD-2-Clause）提供设计参考。本项目未移植这两个项目的实现代码。

项目示例使用自编数据，`pkg.generated.mbti` 由 MoonBit 工具链生成。更多参考见 [生态差异](docs/ecosystem.md)。

`native/system.c`、`native/rooted_read.c` 与 `native/version_process.c` 由本项目编写，均使用 Apache-2.0。分发 CLI 时附带项目许可及第三方声明。
