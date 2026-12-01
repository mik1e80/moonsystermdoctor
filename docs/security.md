# 安全模型

默认只读，无提权，无自动修复。读取配置不执行代码，未知配置键被拒绝。网络仅在 `Context.allow_network` / CLI `--allow-network` 下探测用户声明的目标，不发现或扫描其他目标。直接调用 `Platform.inspect` 是低层接口，调用者负责授权与 timeout；面向配置和 CLI 的调用都通过规则引擎。

文件必须是诊断 root 下的相对路径。拒绝绝对路径、盘符/ADS、控制字符、空路径段、父目录跳转、尾点和尾空格；将反斜杠作为分隔符处理。逐组件 lstat，不跟随符号链接，拒绝特殊文件，再检查 realpath 的目录边界。只读取普通文件，固定缓冲区最多 limit+1 字节，UTF-8 严格解码。权限检查不写文件。

当前检查与 open 之间仍存在 TOCTOU 窗口，因此不把可被恶意进程并发修改的目录当成安全沙箱。需要强隔离时，由调用者使用容器或受控目录。Windows junction/reparse 行为取决于 async 的 FileKind/realpath，不宣称完整 ACL 审计。Unix 符号链接逃逸及循环有专门 CI 场景。

工具白名单包含 moon、moonc、git、cc、clang 和 gcc。程序从绝对 PATH 条目解析可执行文件，直接传入固定版本查询参数（`version`、`-v` 或 `--version`）。stdout/stderr 合并读取，超过 16 KiB 时取消任务并终止子进程。PATH 中的软件属于用户信任边界，进程终止仅针对直接子进程。

默认限制：256 规则（库上限 4096）、单条 1..60000ms、总预算 120000ms（上限 3600000ms）、配置 64KiB/32 层、条件 16 层/1024 节点、字段 256/路径深度16、profiles32、inventory256；报告最多4096结果、每结果32条证据、字段分别截断、总输出默认8MiB。回调需协作 yield；不支持强杀纯 CPU 代码。

报告不输出环境变量值或工具原始输出。敏感证据标志及 token/password/secret/credential/authorization/cookie/private_key/api_key 键自动遮蔽。CLI 收集环境敏感键的值，用于清理消息、证据与建议；先脱敏再截断，并清除终端控制字符。Markdown 额外转义 HTML 与表格字符。

未知自由文本中的秘密不可能全部自动识别。自定义规则必须主动标记敏感证据；库调用者应向 `render_report` 提供已知 secrets。库返回的原始 Finding 是调用者内存中的数据，只有 render_report 负责脱敏；不要直接打印未经处理的原始发现。

安全报告方式见根目录 SECURITY.md，不在公开 Issue 粘贴凭据。
