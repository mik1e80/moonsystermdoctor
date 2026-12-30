# 第三方声明

- [MoonBit async 0.22.5](https://github.com/moonbitlang/async) （Apache-2.0）作为模块依赖提供异步 I/O 与运行时。
- [MoonBit x 0.5.7](https://github.com/moonbitlang/x) （Apache-2.0）提供依赖快照校验所用的 SHA-256。
- [MoonBit core](https://github.com/moonbitlang/core) 和固定 SDK 的 Native 运行时（Apache-2.0，运行时源文件声明 Copyright 2025–2026 International Digital Economy Academy）来自 MoonBit 工具链。
- [mimalloc v2.1.7](https://github.com/microsoft/mimalloc/tree/v2.1.7)（MIT）。历史固定 SDK（0.10.17）的 Linux x86_64 Native Release 构建中观察到 `mi_malloc` 等静态符号；`mi_version` 的返回值为 217，与上游 v2.1.7 `MI_MALLOC_VERSION` 一致。`licenses/MIMALLOC-LICENSE` 为该上游版本的原始完整 [LICENSE](https://github.com/microsoft/mimalloc/blob/v2.1.7/LICENSE)。RC3 Linux SDK 的 libmoonbitrun.o 也有上述符号，mi_version 反汇编仍返回 217；版本数值匹配并非 SDK 内部源代码提交证明。
- [libbacktrace](https://github.com/ianlancetaylor/libbacktrace)（BSD-3-Clause）。Linux Release 构建计划列出历史固定 SDK 的 `libbacktrace.a` 链接输入；这不证明该归档的特定对象最终保留。`licenses/LIBBACKTRACE-NOTICE` 原样保存历史固定 SDK 的 `include/backtrace.h` 版权及许可条款，其版权及许可与本次 RC3 Linux SDK 同一头文件前 31 行一致，保守随包分发。
- CI 下载 MoonBit 官方固定版本 SDK 与 Core 归档，并在解压前验证 SHA-256。固定摘要与 MoonHarness 同版安装动作一致；此校验绑定归档字节，不代表上游签名或完整供应链审计。
- [actions/checkout](https://github.com/actions/checkout)、[actions/upload-artifact](https://github.com/actions/upload-artifact) 和 [actions/download-artifact](https://github.com/actions/download-artifact)（MIT）用于检出源码、上传和下载产物。CI 和发布工作流均使用完整提交 SHA。
- [Flutter doctor](https://github.com/flutter/flutter) （BSD-3-Clause）和 [Homebrew doctor](https://github.com/Homebrew/brew) （BSD-2-Clause）提供设计参考。本项目未移植这两个项目的实现代码。

项目示例使用自编数据，`pkg.generated.mbti` 由 MoonBit 工具链生成。更多参考见 [生态差异](docs/ecosystem.md)。

依赖许可依据包括 `moonbitlang/x@0.5.7` 的 `moon.mod` 中的 `license = "Apache-2.0"`，以及 `moonbitlang/async@0.22.5` 的模块声明和 LICENSE。`moonbitlang/x` 的 SHA-256 实现源文件声明 Copyright 2025 International Digital Economy Academy、Apache-2.0；该版本注册表包没有独立 LICENSE 文件，归档中的项目 `LICENSE` 提供相同的 Apache-2.0 完整许可证文本。

候选 CLI 发布包包含固定 SDK 的 `SDK-CREDITS.md`、`MOONBIT-CORE-LICENSE` 和 `MOONBIT-CORE-NOTICE`（含 core 的第三方声明），以及 async 的 `MOONBIT-ASYNC-LICENSE` 和三个依赖的 `MOONBIT-*-METADATA`。SDK 和 MoonBit 依赖材料直接取自构建使用的固定 SDK 和依赖安装目录，打包时核对版本与许可声明；另将仓库内上述两份已核实的 `MIMALLOC-LICENSE`、`LIBBACKTRACE-NOTICE` 纳入候选包。所有材料均纳入 SHA-256 清单。候选包同时保留 RELEASE-EVIDENCE.txt，含实际构建日志、计划中的链接命令（dry-run）、动态依赖及二进制摘要；此证据不替代逐平台的静态链接及许可审查。

固定 SDK 的 CREDITS.md 列出 wasm-opt（Binaryen，Apache-2.0）、tcc（LGPL-2.1）和 simdutf（MIT）。该清单描述 SDK 的可选组件，并非 CLI 实际链接组件的证明；归档保留其完整原文，包括 simdutf 的 MIT 版权和许可证条款。发布者应按目标平台的实际构建参数、二进制动态依赖及静态链接证据核查 CLI 所含组件，如发现其他内容须补齐相应许可材料；不能仅凭 SDK 清单推定 tcc 或 wasm-opt 已链接或未链接。

`native/system.c`、`native/rooted_read.c` 与 `native/version_process.c` 由本项目编写，均使用 Apache-2.0。分发 CLI 时附带项目许可及第三方声明。
