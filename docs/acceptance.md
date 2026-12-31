# 验收证据与当前候选状态

## 0.1.5 候选

基于 0.1.4 主分支后续发布修复，仅迁移 RC3、补齐默认全量验证及版本声明，不删除此前功能或放宽许可检查。候选与注册表历史 0.1.4 不等同。实际通过状态须查询候选精确提交的 Actions 记录；发布后从空目录安装 0.1.5 运行消费者并核对归档摘要。

## 历史 0.1.4 证据

0.1.4 的源码提交 `8aeaf9cc49f56d2c3f51b116408be790976a69da` 通过[三平台定向 CI](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52715080011) 和[候选包构建及独立运行验证](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52715080070)。
测试、构建和许可结论必须绑定实际检出的提交，不可借用旧分支的成功状态。

| 已观察的精确源码 | 验证记录 | 结论 |
|---|---|---|
| 0.1.3，`8f9b9127c6599236fae4ff38f9dbde89b204a104` | [定向 CI](https://github.com/mik1e80/moonsystermdoctor/actions/runs/50468503984) | Windows、Ubuntu、macOS、JS/Wasm GC 定向通过；非全量 Native |
| 修复树，`0a5055880cde79e235c7e411ac1c098e587fcf6c` | [定向 CI](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52116413058) | Windows、Ubuntu、JS/Wasm GC 定向通过；macOS 任务取消，整个工作流未通过 |

## 0.1.4 候选验收清单

- [ ] 确认候选实际提交与模块、CLI、报告版本一致。
- [ ] 三平台完整 Native 检查、CLI、宿主加固，及 JS/Wasm GC 定向检查成功。
- [x] 三平台候选包构建成功，独立运行器下载、校验、解压及运行成功。
- [ ] 逐平台复核 RELEASE-EVIDENCE.txt、实际链接输入/静态符号及许可材料。未核实内容不得标成已审计。
- [ ] 若发布 Mooncakes，确认 registry 版本并从空目录安装、执行 README 消费者示例。

上述清单由维护者在取得对应提交证据后更新。CI 产物为候选包，不自动发布到注册表或 GitHub Releases；缺少证据不得宣布完整验收。
