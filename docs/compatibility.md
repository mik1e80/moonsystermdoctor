# 兼容性

CI 固定编译器 `0.10.17+d971670cd`，覆盖 Windows Server 2022、Ubuntu 24.04 和 macOS 15。首轮关键路径验证记录见 [GitHub Actions](https://github.com/mik1e80/moonsystermdoctor/actions/runs/46607448596)。

| 环境 | 已验证范围 |
|---|---|
| Windows Native | 工具链、文件和配置、localhost DNS/TCP、资源读取、CLI |
| Linux Native | 同上，另验证符号链接逃逸和循环拒绝 |
| macOS Native | 同上，另验证符号链接逃逸和循环拒绝 |
| JS | 候选版定向验证覆盖版本、报告、配置和依赖快照 |
| Wasm GC | 候选版定向验证覆盖选定文件的同步测试，包括 SemVer 和报告 |
| Mock | 注入环境与诊断观察，可复现配置、依赖和跳过场景 |

Windows 关键验证覆盖 Windows 盘符路径分类、保留设备名称及有界读取。Windows junction、ACL 和长路径还需补充平台验证。JS 与 Wasm GC 的验证范围以 [CI](../.github/workflows/ci.yml) 为准，Native CLI 和宿主操作依赖本机接口。路径权限与资源读数以运行机器的实时状态为准。
