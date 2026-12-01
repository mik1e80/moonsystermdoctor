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

根包拥有公开模型、规则、调度、版本、配置、安全和报告 API。`cli` 包仅解析参数；`cmd/doctor` 连接 Native 宿主。`native` 包使用 async 0.22.5 的文件、进程、DNS/TCP 接口，以及 `system.c` 的只读计数器。包边界服务于实际依赖，不机械照搬计划书的目录。

`Platform` 提供事实快照、探测和有界文本读取。规则引擎不读取环境或文件；Mock 不进行真实 I/O。观察与判断区分：工具必须实际执行固定版本命令，文件必须完成权限查询，缺少能力明确 Unsupported。

注册表保存依赖数组副本，拒绝重复 ID、无效 ID、超量规则及非法超时。执行前验证启用规则的整个 DAG，拒绝缺失/禁用前置项及循环。选择某个 profile 或 category 后自动纳入必要前置项。无关但非法的启用规则也会使配置加载失败，避免部分配置静默失效。

调度器串行执行：先选就绪规则，按 priority 升序、MoonBit 字符串比较顺序打破平局。串行设计方便复现、限制瞬时资源占用；并行调度不在 0.1.0 承诺范围。Failed/Error/Skipped/Unsupported 的前置项阻塞后继；Warning 允许后继继续。

每个回调获得事实 Map 副本。异步 deadline 用 async 的结构化取消，错误不传播到独立规则。显式取消令牌在规则之间检查；外部任务取消向上传播。纯 CPU 死循环无法被协作式运行时强制抢占，自定义回调是可信扩展，不是沙箱。

诊断消息供人阅读，稳定 code 供程序集成，`remediation_for` 提供默认建议，规则可以覆盖。JSON schema_version=1。报告将六种状态分别统计，执行错误优先于诊断失败。观察耗时使用单调时钟；资源值、版本和耗时受实际环境影响，不承诺字节级报告跨运行完全一致。

版本模块遵循 SemVer precedence，忽略 build metadata；约束支持严格三段版本、比较符、^、~、*、空格/逗号合取。不是 npm/Cargo/Moon 包解析器，不支持通配段、OR、锁文件解析或自动依赖解算。
