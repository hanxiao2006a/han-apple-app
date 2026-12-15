# HanAppleApp —— 苹果应用模板 + GitHub Actions 自动打包

一个 SwiftUI 模板应用，同一份代码同时支持 iPhone/iPad（iOS 17+）和 Mac（macOS 14+）。
推送到 GitHub 后，GitHub Actions 会在云端 Mac 上自动编译打包，不需要你有 Mac 电脑。

## 目录结构

- `Sources/HanAppleApp/` —— 应用源代码（改这里加功能）
- `project.yml` —— XcodeGen 工程配置（改应用名、Bundle ID、版本号在这里）
- `.github/workflows/apple-build.yml` —— 自动打包流水线

## 怎么用

1. 把这个仓库推送到 GitHub（公开或私有都可以）。
2. 推送后打开仓库的 **Actions** 页面，能看到 “Apple Build” 正在运行。
3. 运行完成后，在该次运行页面底部 **Artifacts** 下载：
   - `HanAppleApp-iOS` —— iOS 未签名 .app（验证编译用，真机安装需要签名，见下）
   - `HanAppleApp-macOS` —— Mac 版 .app，解压后右键打开即可运行
4. 以后每次改完代码推送，都会自动重新打包。

也可以在 Actions 页面点 **Run workflow** 手动触发。

## 费用说明

- 公开仓库：GitHub Actions 免费。
- 私有仓库：免费额度 2000 分钟/月，但 macOS 机器按 10 倍计费，实际约等于 200 分钟 macOS 时间。本流水线一次运行约 5–10 分钟。

## 上架 / TestFlight（需要苹果开发者账号，每年 99 美元）

流水线里有一个可选的 TestFlight 任务，默认不运行。配置好下面这些仓库 Secrets 后，
在 Actions 页面手动运行并勾选 “upload_testflight” 即可自动签名上传：

仓库 Settings → Secrets and variables → Actions → New repository secret，添加：

| Secret 名称 | 内容 |
|---|---|
| `APPLE_CERTIFICATE_BASE64` | 发布证书 .p12 文件的 Base64（`base64 -i cert.p12` 生成） |
| `APPLE_CERTIFICATE_PASSWORD` | 导出 .p12 时设的密码 |
| `APPLE_PROVISIONING_PROFILE_BASE64` | App Store 描述文件 .mobileprovision 的 Base64，描述文件名称需为 `HanAppleApp` |
| `APPLE_TEAM_ID` | 苹果开发者团队 ID（10 位字符） |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API 密钥 ID |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect API Issuer ID |
| `APP_STORE_CONNECT_KEY_BASE64` | API 密钥 .p8 文件的 Base64 |

证书和描述文件在 developer.apple.com 创建；API 密钥在 App Store Connect → 用户和访问 → 集成里创建。
**切勿把 .p12 / .p8 / 描述文件提交到仓库**，只放 Secrets（.gitignore 已拦截这些文件）。

## 改应用名和图标

- 应用名：改 `project.yml` 里两个 target 的 `CFBundleDisplayName`。
- Bundle ID：改 `PRODUCT_BUNDLE_IDENTIFIER`（上架时需与开发者账号里注册的一致）。
- 图标：替换 `Sources/HanAppleApp/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png`（1024×1024 PNG）。
- 版本号：改 `project.yml` 里的 `MARKETING_VERSION` 和 `CURRENT_PROJECT_VERSION`。

## 本地开发（有 Mac 时）

```bash
brew install xcodegen
xcodegen generate
open HanAppleApp.xcodeproj
```
