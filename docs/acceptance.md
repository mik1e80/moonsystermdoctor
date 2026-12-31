# 验收证据与当前候选状态

## 0.1.5 已发布源码模块

[Mooncakes 0.1.5](https://mooncakes.io/docs/mik1e80/moonsystemdoctor) 已于 2026-12-31 14:27:17 UTC（22:27:17 北京时间）发布，非撤回、公开安装可用。对应源码提交 [`08c92ec`](https://github.com/mik1e80/moonsystermdoctor/commit/08c92ec1b13087ba6c77bed66cc4a20fb67dac04)，完整 SHA `08c92ec1b13087ba6c77bed66cc4a20fb67dac04`；公开 ZIP SHA-256 为 `feddab13998867cf01e305b63245fc8f8ee762313938c2e9f8e564971ba52dbf`。

发布源码使用固定 `moonc v1.0.0-rc3+59b6157b9`。同一提交的[完整诊断 CI](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52976597263) 在 Linux、Windows、macOS Native 及可移植目标测试通过；本地 Native 65/65、JS 31/31、Wasm GC 23 通过、8 个标为不支持、0 失败。Linux CLI、宿主加固与 Release 测试通过。公开注册表 ZIP 117 个文件与该提交逐字节一致，独立匿名 Linux RC3 消费者实际下载、严格检查及自定义规则运行成功（`MoonSystemDoctor 0.1.5`、`passed=1`）。这是来源库的验证。

[独立二进制候选工作流](https://github.com/mik1e80/moonsystermdoctor/actions/runs/52976597240) 的三平台构建及 Linux、Windows 下载 smoke 通过；macOS smoke 首次排队取消，复跑仍未完成（截至 2026-12-31 22:29 北京时间）。不宣称整个二进制候选工作流全绿，也未宣称二进制正式发布；其余分发审查边界见 [发布准备](releasing.md)。本页及 README 属于发布后的仓库文档更新，不改变已经发布的 ZIP 或测试对应的源码提交。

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
