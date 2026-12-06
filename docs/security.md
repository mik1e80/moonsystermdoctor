# 安全模型

默认只读，无提权，无自动修复。读取配置不执行代码，未知配置键被拒绝。网络仅在 `Context.allow_network` / CLI `--allow-network` 下探测用户声明的目标，不发现或扫描其他目标。直接调用 `Platform.inspect` 是低层接口，调用者负责授权与 timeout；面向配置和 CLI 的调用都通过规则引擎。

文件必须是诊断根目录下的相对路径。拒绝绝对路径、盘符、ADS、控制字符、空路径段、父目录跳转、尾点、尾空格及 Windows 保留设备名称。反斜杠作为分隔符处理。只读取普通文件，固定缓冲区最多为 limit+1 字节，UTF-8 严格解码。权限检查不写文件。

Native 读取先做路径策略检查，再验证、读取同一个已打开的文件。Linux 支持时使用 `openat2` 约束整个路径。旧版 Linux 与 macOS 逐级使用目录描述符和 `O_NOFOLLOW`。Windows 拒绝根目录以下各组件的 reparse point，包括 junction，并在读取前核对实际句柄路径。Windows 权限探测用所请求的访问权限打开现有对象，再立即关闭句柄，支持 NTFS ACL 拒绝。权限和磁盘探测是瞬时观察，随并发修改可能失效。原生读取有字节上限，等待本地或挂载文件系统响应期间可能阻塞。诊断根目录及其挂载点由调用方信任，需要强隔离时使用容器或受控目录。

工具白名单包含 moon、moonc、git、cc、clang 和 gcc。程序从绝对 PATH 条目解析可执行文件，直接传入固定版本查询参数。Windows 自动查找仅接受盘符绝对目录。库调用方可通过 `Host::with_trusted_tools(root, directories)` 指定替代 PATH 的目录，解析出的文件也必须在这些目录内。stdout/stderr 合并读取，最多 16 KiB。工具正常退出、超时、取消或输出超限时，Windows 关闭负责整棵进程树的 Job Object，Linux 和 macOS 终止探测进程组。Windows 无法将子进程加入 Job Object 时会在运行前终止该进程。Unix 工具若主动离开进程组，清理范围无法覆盖它。PATH 中的软件和受信任目录仍由调用方管理。

默认限制：256 规则（库上限 4096）、单条 1..60000ms、总预算 120000ms（上限 3600000ms）、配置 64KiB/32 层、条件 16 层/1024 节点、字段 256/路径深度16、profiles32、inventory256；报告最多4096结果、每结果32条证据、字段分别截断、总输出默认8MiB。回调需协作 yield；不支持强杀纯 CPU 代码。

报告不会直接转储环境变量或工具输出。敏感证据标志以及 token、password、api_key、access_key、database_url 等常见键会触发遮蔽。CLI 收集已知环境秘密，用于清理消息、证据、建议和异常文本。重叠值从当前字符位置优先匹配最长项，同时限制清理后的字段大小。Markdown 额外转义 HTML 与表格字符。

未知自由文本中的秘密不可能全部自动识别。自定义规则必须主动标记敏感证据；库调用者应向 `render_report` 提供已知 secrets。库返回的原始 Finding 是调用者内存中的数据，只有 render_report 负责脱敏；不要直接打印未经处理的原始发现。

安全报告方式见根目录 SECURITY.md，不在公开 Issue 粘贴凭据。
