# 验收证据与当前候选状态

当前源码候选 0.1.4 尚未完成新的远端验收，也未发布到 Mooncakes。
测试、构建和许可结论必须绑定实际检出的提交，不可借用旧分支的成功状态。

| 已观察的精确源码 | 验证记录 | 结论 |
|---|---|---|
| 0.1.3，`8f9b9127c6599236fae4ff38f9dbde89b204a104` | [定向 CI](https://github.com/mik1e80/moonsystermdoctor/actions/runs/50468503984) | Windows、Ubuntu、macOS、JS/Wasm GC 定向通过；非全量 Native |
| 修复树，`0a5055880cde79e235c7e411ac1c098e587fcf6c` | [定向 CI](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52116413058) | Windows、Ubuntu、JS/Wasm GC 定向通过；macOS 任务取消，整个工作流未通过 |

当前候选迁移至 RC3（`1.0.0-rc3+59b6157b9`），旧编译器的历史证据不能代替 RC3 结果。CI 校验固定 SDK / Core 归档的 SHA-256，安装失败时停止，不改用其他编译器。

## 0.1.4 候选验收清单

- [ ] 确认候选实际提交与模块、CLI、报告版本一致。
- [ ] 三平台完整 Native 检查、CLI、宿主加固，及 JS/Wasm GC 定向检查成功。
- [ ] 三平台候选包构建成功，独立运行器下载、校验、解压及运行成功。
- [ ] 逐平台复核 RELEASE-EVIDENCE.txt、实际链接输入/静态符号及许可材料。未核实内容不得标成已审计。
- [ ] 若发布 Mooncakes，确认 registry 版本并从空目录安装、执行 README 消费者示例。

上述清单由维护者在取得对应提交证据后更新。CI 产物为候选包，不自动发布到注册表或 GitHub Releases；缺少证据不得宣布完整验收。
