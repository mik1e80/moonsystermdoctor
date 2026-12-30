# 架构与设计取舍

```text
CLI options → Configuration → Registry::plan → Registry::run → render_report
                  ↓                ↓              ↓
            schema / inventory    DAG         Rule callback
                                                  ↓
                                  pure facts / Platform::inspect
                                                  ↓
                                  MockPlatform / native.Host
```

根包拥有公开模型、规则、调度、版本、配置、安全和报告 API。`cli` 包仅解析参数，`cmd/doctor` 连接 Native 宿主。`native` 包使用 async 0.22.5 的文件、进程、DNS/TCP 接口。`system.c` 提供只读计数器，`rooted_read.c` 提供基于文件句柄的有界读取，`version_process.c` 管理固定版本查询的进程生命周期与输出读取。

`Platform` 提供事实快照、探测和有界文本读取。规则引擎不读取环境或文件；Mock 不进行真实 I/O。观察与判断区分：工具必须实际执行固定版本命令，文件必须完成权限查询，缺少能力明确 Unsupported。

注册表保存依赖数组副本，拒绝重复 ID、无效 ID、超量规则及非法超时。执行前验证启用规则的整个 DAG，拒绝缺失/禁用前置项及循环。选择某个 profile 或 category 后自动纳入必要前置项。无关但非法的启用规则也会使配置加载失败，避免部分配置静默失效。

调度器默认串行，CLI 可用 `--jobs` 设置 1 至 32 个并发检查。任一任务结束后，调度器在当前就绪的规则中优先选择 priority 数值较小者。同优先级按 MoonBit 的 String::compare 比较规则 ID，短 ID 在前，等长时按字符顺序。运行中刚就绪的规则也参与选择。报告保留原计划顺序。Failed、Error、Skipped 或 Unsupported 的前置项会阻塞后继，Warning 允许后继继续。

每个回调获得事实 Map 副本。单条规则的错误独立记录。取消令牌能停止正在等待的异步检查并跳过剩余检查。自定义回调需在异步等待点让出执行权，才能响应超时和取消。

诊断消息供人阅读，稳定 code 供程序集成，`remediation_for` 提供默认建议，规则可以覆盖。自动化消费者可参考 [报告格式](reporting.md)。执行错误优先于诊断失败。观察耗时使用单调时钟，资源值、版本和耗时取决于实际环境。

版本模块遵循 SemVer precedence，忽略 build metadata；约束支持严格三段版本、比较符、^、~、*、空格/逗号合取。不是 npm/Cargo/Moon 包解析器，不支持通配段、OR、锁文件解析或自动依赖解算。
