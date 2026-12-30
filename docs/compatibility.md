# 兼容性

Windows 长路径验证包含超过 260 字符的 Unicode 根目录和受信工具目录。根目录内的文件请使用完整文件名。Windows 8.3 短别名未纳入兼容性保证，路径与句柄规范名称不一致时读取会被拒绝。

CI 固定编译器 `1.0.0-rc1+3c0520448`，覆盖 Windows Server 2022、Ubuntu 24.04 和 macOS 15。首轮关键路径验证记录见 [GitHub Actions](https://github.com/mik1e80/moonsystermdoctor/actions/runs/46607448596)。以下历史覆盖不表示当前候选已验证；当前候选的精确提交及缺口见 [验收证据](acceptance.md)。

| 环境 | 已验证范围 |
|---|---|
| Windows Native | 工具链、文件和配置、localhost DNS/TCP、资源读取、CLI |
| Linux Native | 同上，另验证符号链接逃逸和循环拒绝 |
| macOS Native | 同上，另验证符号链接逃逸和循环拒绝 |
| JS | 候选版定向验证覆盖版本、报告、配置和依赖快照 |
| Wasm GC | 候选版定向验证覆盖选定文件的同步测试，包括 SemVer 和报告 |
| Mock | 注入环境与诊断观察，可复现配置、依赖和跳过场景 |

Windows 定向套件验证盘符及保留设备名称分类、有界读取、同一根目录内的 junction 拒绝、NTFS 读取 ACL 拒绝、混合大小写以及超过 260 字符的 Unicode 路径。验证在本地 NTFS 卷上执行。Native 三平台另验证工具退出、超时和输出超限后的普通派生进程清理。JS 与 Wasm GC 的验证范围以 [CI](../.github/workflows/ci.yml) 为准，Native CLI 和宿主操作依赖本机接口。
