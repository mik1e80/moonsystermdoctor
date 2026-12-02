# 发布准备

模块名称为 `mik1e80/moonsystemdoctor`，源码版本为 `0.1.1`。使用 `moon build --target native --release cmd/doctor` 构建 CLI。发布后可用 `moon view mik1e80/moonsystemdoctor@0.1.1` 核对注册表版本，并在独立项目中安装验证。

[候选版本工作流](../.github/workflows/release.yml) 可从 GitHub Actions 手动运行并下载三平台 CLI 产物。正式发布前复核 Apache-2.0 许可、第三方声明、接口差异及 [关键测试](testing.md)。记录已通过验证的提交和工具链版本，并使用有权限的 Mooncakes 账户发布和验证消费者安装。
