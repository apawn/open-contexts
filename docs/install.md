# 已编译的 OpenContexts

[下载 OpenContexts 通用版 ZIP](https://github.com/apawn/open-contexts/releases/download/apawn-20261230/OpenContexts-apawn-20261230-universal.zip)

- 构建日期：2026-12-30（Asia/Shanghai）。
- 架构：Universal，包含 Apple Silicon（arm64）和 Intel（x86_64）。
- 最低系统版本：macOS 13.0。
- App 版本：0.7.5，包含 apawn 定制功能。
- 源码版本：[apawn-20261230](https://github.com/apawn/open-contexts/tree/apawn-20261230)。
- 双击 Kitty 贴图，侧栏会向上收成 40 pt 高的横条。单击贴图或横条展开，拖动贴图可移动侧栏。
- 保留常驻 CPU 优化，共用窗口快照，固定展开时停止鼠标轮询，空闲扫描间隔为 1.2 秒；切换应用或 Space 时立即刷新，Kitty 动画保留。
- 包含此前同进程窗口跨屏时的拖拽排序回弹修复。
- 侧栏将所有屏幕当前 Space 的窗口显示在同一侧栏，按屏幕上下分段，不显示“左屏/右屏”文字。
- 签名：使用固定的 `OpenContexts Release Signing` 自签名证书，未进行 Developer ID 签名或苹果公证。由旧版升级时可能需要重新授权。

## 安装

1. 下载并解压 ZIP，将 `OpenContexts.app` 拖到“应用程序”。已有旧版时，先退出旧版再替换。
2. 双击打开。如果提示无法验证开发者，确认下载来源是本仓库后，可到“系统设置 → 隐私与安全性”选择“仍要打开”。参见 [Apple 官方说明](https://support.apple.com/en-us/102445)。
3. 按 App 提示授予“辅助功能”权限。另一台电脑上的权限需要单独授予，设置也不会随安装包同步。

应用内的手动更新入口仍指向上游原版，可能覆盖定制功能；定制版更新请使用本仓库的安装包。

## 校验与重新构建

Release 附件中的 `SHA256SUMS` 提供安装包校验值。将它与 ZIP 下载到同一目录后运行：

```sh
shasum -a 256 -c SHA256SUMS
```

安装成品无需证书或私钥。自行构建时，以下命令使用钥匙串里的同名代码签名身份。没有该身份时，可显式指定 `SIGNING_MODE=adhoc` 做临时构建。

```sh
APP_ARCH=universal BUILD_NUMBER=2026123004 scripts/build-app.sh release
ditto -c -k --sequesterRsrc --keepParent dist/OpenContexts.app dist/OpenContexts-apawn-20261230-universal.zip
```

ZIP 保留 App 内部框架符号链接、资源和可执行文件权限，不包含本机配置、授权或用户数据。
