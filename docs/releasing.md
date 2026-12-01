# 发布准备

模块名称为 `mik1e80/moonsystemdoctor`，源码版本为 `0.1.0`。使用 `moon build --target native --release cmd/doctor` 构建 CLI。`moon publish --dry-run` 已生成模块归档并通过解包后的编译检查，随后访问 Mooncakes 服务时遇到连接错误。当前交付通过 GitHub 源码获取。

[候选版本工作流](../.github/workflows/release.yml) 可从 GitHub Actions 手动运行并下载三平台 CLI 产物。正式发布前复核 Apache-2.0 许可、第三方声明、接口差异及 [关键测试](testing.md)。记录已通过验证的提交和工具链版本，并使用有权限的 Mooncakes 账户发布和验证消费者安装。参赛材料见 [项目申报说明](proposal.md)，报名入口及要求以 [官方页面](https://moonbitlang.github.io/Hackathon2026/) 为准。
