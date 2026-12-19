# 晓寒词典 —— 苹果版（iOS + macOS）

SwiftUI + WKWebView 壳应用，同一份代码支持 iPhone/iPad（iOS 17+）和 Mac（macOS 14+）。
应用内嵌最新版单文件网页（v51），首次启动解压到沙箱后离线运行；学习记录保存在本机。
推送到 GitHub 后，GitHub Actions 在云端 Mac 上自动编译打包，不需要本地 Mac。

## 目录结构

- `Sources/HanAppleApp/` —— 应用源代码（SwiftUI 壳、WebView、内嵌页面解压）
- `Sources/HanAppleApp/Resources/Web/index-html.gz` —— 内嵌网页（gzip，运行时解压并校验 SHA-256）
- `project.yml` —— XcodeGen 工程配置（应用名、Bundle ID、版本号）
- `.github/workflows/apple-build.yml` —— 自动打包流水线

## 构建产物

推送后打开仓库 **Actions** 页面，运行完成后在页面底部 **Artifacts** 下载：

- `XiaohanCidian-iOS` —— 未签名 `XiaohanCidian.ipa`，用 AltStore / Sideloadly 以自己的 Apple ID 侧载到 iPhone（免费账号 7 天需刷新）
- `XiaohanCidian-macOS` —— `XiaohanCidian-macOS.zip`，解压后把「晓寒词典.app」拖到「应用程序」，首次右键打开

iOS 与 macOS 是两个独立任务，互不阻塞；macOS 排队慢时 iOS 产物先交付。

也可以在 Actions 页面点 **Run workflow** 手动触发。

## 更新内嵌网页

1. 用新版单文件 HTML 覆盖 gzip 资源：`gzip -9 -c 新版.html > Sources/HanAppleApp/Resources/Web/index-html.gz`
2. 同步修改 `EmbeddedWebContent.swift` 里的 `contentVersion`、`expectedByteCount`、`expectedSHA256`
3. 推送后自动重新打包

## 上架 / TestFlight（需要苹果开发者账号，每年 99 美元）

流水线里有一个可选的 TestFlight 任务，默认不运行。配置好下面这些仓库 Secrets 后，
在 Actions 页面手动运行并勾选 “upload_testflight” 即可自动签名上传：

仓库 Settings → Secrets and variables → Actions → New repository secret，添加：

| Secret 名称 | 内容 |
|---|---|
| `APPLE_CERTIFICATE_BASE64` | 发布证书 .p12 文件的 Base64（`base64 -i cert.p12` 生成） |
| `APPLE_CERTIFICATE_PASSWORD` | 导出 .p12 时设的密码 |
| `APPLE_PROVISIONING_PROFILE_BASE64` | App Store 描述文件 .mobileprovision 的 Base64，描述文件名称需为 `XiaohanCidian`，Bundle ID 为 `com.han.xiaohancidian` |
| `APPLE_TEAM_ID` | 苹果开发者团队 ID（10 位字符） |
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API 密钥 ID |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect API Issuer ID |
| `APP_STORE_CONNECT_KEY_BASE64` | API 密钥 .p8 文件的 Base64 |

证书和描述文件在 developer.apple.com 创建；API 密钥在 App Store Connect → 用户和访问 → 集成里创建。
**切勿把 .p12 / .p8 / 描述文件提交到仓库**，只放 Secrets（.gitignore 已拦截这些文件）。

## 本地开发（有 Mac 时）

```bash
brew install xcodegen
xcodegen generate
open XiaohanCidian.xcodeproj
```
