# OpenContexts 动画代理崩溃排查（2026-11-27）

## 结论与状态

两次正式运行崩溃的直接调用路径已定位：`animator().setFrame(_:display:)` 被优化成直接调用 Swift 的 `SidebarPanel.setFrame`，把动画代理作为 `self` 传入；方法读取 `kittyPanel` 的 Swift 存储字段时取到无效对象地址，在 `objc_retain` 崩溃。

源码已将该 override 标记为 `dynamic`，确保动画代理通过 Objective-C 消息转发到真实窗口。初始排查阶段按用户要求暂缓构建；用户随后要求构建运行，现已完成 Release、104 项测试、UI 自检、二进制动态分发核对和安装启动。长期稳定性仍需实际使用观察。

## 日志证据

- `~/Library/Logs/DiagnosticReports/OpenContexts-2026-11-27-171219.ips`
  - 进程 `/Applications/OpenContexts.app/Contents/MacOS/OpenContexts`。
  - 启动 16:36:36，崩溃 17:12:18，报告落盘 17:12:19（北京时间）。
  - `EXC_BAD_ACCESS / SIGSEGV`，主线程。
- `~/Library/Logs/DiagnosticReports/OpenContexts-2026-11-27-162608.ips`
  - 相同异常、相同调用链、相同非法地址。
- 两次非法地址均为 `0x646e6957534e5f2b`；按小端转为字节是 `+_NSWind`。它是被当成对象指针的数据，而非有效的 Kitty 窗口对象。

调用链：

```text
objc_retain
SidebarPanel.kittyPanel.getter
SidebarPanel.setFrame(_:display:)
closure #1 in SidebarPanel.layoutPanel()
+[NSAnimationContext runAnimationGroup:]
SidebarPanel.layoutPanel()
SidebarPanel.update(...)
AppController.updateSidebars()
```

## 对应编译产物证据

17:12 报告的 image UUID：`61241425-A8D1-37A6-9C57-0E5B163E9B71`。
本地 `dist/OpenContexts.app/Contents/MacOS/OpenContexts` 与 `.build/arm64-apple-macosx/release/OpenContexts.dSYM` 的 UUID 均匹配。

只读取已有产物进行符号定位和反汇编，没有启动或附加应用。匹配的应用及 dSYM 已保存到 `backups/crash-20261127-171219/`（忽略入库），避免下次构建覆盖关键证据。

`layoutPanel` 动画闭包（未加载地址 `0x1000268a0`）：

```text
+180 objc_msgSend                 // 获取 animator 代理
+188 objc_retainAutoreleasedReturnValue
+192 mov x20, x0                  // 代理成为 Swift self
+216 bl 0x100020658               // 直接调用 SidebarPanel.setFrame
```

`kittyPanel.getter`（`0x10001cec8`）：

```text
+28  ldr x23, [x8, #0x180]       // kittyPanel 实例字段偏移
+32  ldr x0, [x20, x23]          // 从错误的 self 上读取字段
+36  cbz x0, ...
+40  mov x19, x0
+44  b ...
+408 objc_retain                 // 崩溃，返回地址 +412
```

报告中 `x23 = 480`，`x0 = x19 = 0x646e6957534e5f2b`，与该读取路径一致。单纯增加 Kitty 的引用计数或修改耳朵动画并不能纠正这个错误的调用接收者。

## 修复

`Sources/OpenContexts/Panels.swift`：

```swift
override dynamic func setFrame(_ frameRect: NSRect, display flag: Bool)
```

保留原有父子窗口位置同步，只阻止此入口绕过 Objective-C 消息分发。其他 `.animator()` 调用已静态检查：当前其他调用是 AppKit 继承的属性 setter，没有同类自定义 Swift override。

依据：

- [Apple NSAnimatablePropertyContainer](https://developer.apple.com/documentation/appkit/nsanimatablepropertycontainer)：`animator()` 返回代理，通过属性 setter 消息驱动动画。
- [Swift declaration modifiers](https://docs.swift.org/latest/documentation/the-swift-programming-language/declarations/)：`dynamic` 保证 Objective-C runtime 动态分发，不进行内联或去虚拟化。

## 后续统一验证

1. 保留与崩溃匹配的旧二进制和 dSYM 后，再构建 Release；核对修改后的动画调用通过 Objective-C 消息分发，不再直接调用 Swift override。
2. 用隔离偏好和模拟窗口重复修改列表长度、宽度和位置，覆盖父窗口动画与 Kitty 子窗口同步。
3. 覆盖快速展开/收起、拖动、显示器重建、减少动态效果开关。
4. 跑核心测试与打包 UI 自检，再按用户要求统一安装、恢复原有授权；观察实际使用稳定性。

最近加入的按钮圆角 hover 和标题右移动画尚未安装，没有参与以上崩溃。

## 验证进展（用户已请求构建运行）

- Release 构建、签名校验及打包 self-check 成功。
- `swift test` 104 项全部通过；最终打包产物 `--ui-self-check` 返回 0，包含浮动侧栏展开/收起、内容尺寸变化、Kitty 同步、按钮 target/action 与命中区域。
- 新产物动画闭包地址 `0x1000268d8`，调用 setFrame 的 +224 已为 `objc_msgSend`，原来的直接调用 Swift override 已消除。
- 已于北京时间 17:31 替换 `/Applications/OpenContexts.app`，旧版与偏好、分组备份为 `backups/20261127-173109`。用户完成系统身份验证后已恢复原有辅助功能授权；实际界面显示 Granted / Running，侧栏正常列出窗口。
- 尚未完成长期实际使用稳定性观察。

新版本 UUID：`A63749C3-147C-3D4F-8301-38921A3BED12`。
