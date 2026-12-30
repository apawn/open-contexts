# Kitty 悬浮侧栏（本地定制）

仓库：`https://github.com/apawn/open-contexts`

上游来源：`https://github.com/zshnb/open-contexts`

分支：`main`，独立 Git 历史；提交作者 `apawn`

## 使用

- 默认开启 Kitty 悬浮侧栏并保持完整宽度，鼠标离开也不收起。需要时可以在设置中选择“悬停时显示”，再使用 12 pt 细条和约 0.18 秒的向右展开动画。macOS 的逻辑点在 Retina 屏幕上对应多个物理像素。
- 双击 Kitty，侧栏向上收成 40 pt 高的横条，保留贴图和折痕。单击贴图或横条即可展开，连续点两下也会保持展开。收起和展开动画均为 0.12 秒。折叠时仍可拖动贴图调整位置。
- Kitty 放在侧栏左上角的圆角处，主体露出矩形外，爪子轻搭边缘；不额外占用标题栏，列表沿用原有间距。贴图保持原位，仅左耳随微风连续起伏：约 3 秒一次摆动，12 秒内风力渐强渐弱，带少许回弹；摆幅约为初版的两倍。开启系统“减少动态效果”后停止动画。露在外面的部分也能拖动侧栏，悬停其上不会收起。
- 拖动范围是该侧栏所属显示器的可见区域。左边缘固定，预留向右展开的空间。每块显示器分别保存位置，列表长度变化时优先保留顶部位置。
- 顶部只保留 Kitty。通过菜单栏 → 设置 → 侧栏，调节不透明度（25%–100%，实时保存）或重置位置。多显示器下可选择要调整的显示器。折叠细条至少保持 65% 不透明，便于再次找到。
- 默认背景为水杉输入法当前的“海岸微风”图片，采用同样的 24% 淡背景效果。设置 → 侧栏 → 背景图可选择海岸微风、无背景图，或导入自定义图片。导入的图片会复制到 `~/Library/Application Support/OpenContexts/Backgrounds`，以后不依赖原文件位置。
- 悬浮侧栏隐藏所有分组名称和“新增分组”按钮，有窗口的组之间显示 1 pt 细分隔线（上下留白合计 9 pt）；第一组上方不画线，空组不占位。已有分组与窗口归属保留。
- 悬停窗口行时左侧出现 9 pt 加粗的小 ×，保留 16 × 20 pt 点击区域，只关闭该行对应窗口；应用有未保存内容时仍由原应用处理保存提示。不支持关闭的窗口显示禁用按钮。
- 悬停窗口行时，在左侧 × 的右边显示小电源图标，正常退出该窗口所属的应用进程（包括其他 Space 的窗口）；提示文字注明“所有窗口”。使用系统正常退出请求，保留原应用的保存提示，不强制结束进程。按钮保留独立点击范围；悬停时应用图标和标题用 0.18 秒动画向右移动 22 pt，让出电源按钮的位置，移开后收回。开启“减少动态效果”时直接切换。退出后失效的目标会禁用。
- 同一进程的窗口在各自分组内相邻，保留进程首次出现顺序和进程内原顺序。手动分组优先，窗口不会自动跨组移动。拖动排序也会遵守进程相邻规则。
- 设置 → 侧栏中关闭“Kitty 悬浮侧栏”即可恢复原先贴边模式。Kitty 模式遵循“始终显示 / 悬停时显示 / 隐藏”设置，侧栏快捷键仍有效。底部横栏保留原布局。
- 修改“侧栏位置”或“垂直对齐”会重置拖动位置；普通重启不会重置。屏幕可见区域变化时会重新限制边界。

## 当前迭代方式（2026-11-27）

用户要求后续需求先修改源码并提供模拟效果，待整批需求完成后再统一测试和安装。后续小改动继续累积，除非用户要求构建运行。用户本次已明确要求构建运行，以下积累改动已完成统一验证和安装。

待统一验证：关闭和退出按钮均已接入独立圆角 hover 底色，16 pt 方形、5 pt 圆角，悬停黑色 14% 叠加、按下 24%；保留原图标大小和点击范围，禁用时不显示交互底色。最新源码已将退出按钮移到左侧 × 右边，并加入标题和图标右移、按钮淡入动画。这些改动现已随 17:31 的崩溃修复版本安装。

## 本地构建与验证

```sh
swift test
scripts/build-app.sh release
./dist/OpenContexts.app/Contents/MacOS/OpenContexts --self-check
./dist/OpenContexts.app/Contents/MacOS/OpenContexts --ui-self-check
```

产物：`dist/OpenContexts.app`。默认使用钥匙串中的 `OpenContexts Release Signing` 自签名证书。可用 `git config --local opencontexts.signingIdentity <SHA-1>` 固定证书指纹。找不到指定的身份时构建会停止。运行定制版前退出已有 Open Contexts；签名变化后 macOS 可能需要重新授予辅助功能权限。官方更新会替换本地定制代码。

UI 自检使用隔离的 UserDefaults 和模拟窗口，不关闭用户窗口；覆盖真实按钮 target/action、不可关闭窗口、展开/折叠、设置页滑块与侧栏实时同步、位置保存和资源加载。可设置 `OPENCONTEXTS_UI_SNAPSHOT=/absolute/path.png` 输出自检侧栏图片。

## 实现入口

- `SidebarControls.swift`：独立透明贴图子窗口、Kitty 局部耳朵动画与拖拽、不透明度面板、按显示器保存的设置。
- `Panels.swift`：左锚定收放、拖动、窗口行关闭按钮、UI 自检。
- `FloatingSidebarLayout.swift`：屏幕边界与折叠/展开几何。
- `SidebarWindowOrder.swift`：按进程稳定聚合窗口。
- `AppController.swift`：将进程相邻排序接入每个分组。

## 图片来源

`Sources/OpenContexts/Resources/KittyHandle.png` 通过 OpenAI `image_gen.imagegen` 生成透明 PNG，应用按原有曲线预先计算左耳的不同位置，再由 Core Animation 循环播放。所有显示器共用同一套帧，重建侧栏时无需创建或销毁 SpriteKit 显示刷新队列。脸、蝴蝶结和爪子保持不动。生成提示词：

> Create one small adorable Hello Kitty sticker asset for a personal macOS sidebar drag handle. Hello Kitty recognizable white cat face, black oval eyes, tiny yellow oval nose, three whiskers on each side, no mouth, pink-red bow on her left ear (viewer right). Head and two tiny white paws peeking over an invisible edge, centered composition, bold smooth charcoal outlines, flat vector-like kawaii illustration readable at 32 pixels, gentle pink accents. Single isolated sticker filling most of a square canvas with a little padding. Truly transparent background, no shadows outside the character, no text, no frame, no additional objects. Final image is a UI asset to save into the local project.

## 本次验证结果（2026-11-27）

- `swift test`：104 项测试全部通过，含屏幕边界、顶部锚点、进程稳定排序、外露贴图边界和耳朵局部动画测试。
- Release 构建成功，产物为 Apple Silicon arm64。
- 打包产物 `--self-check` 与 `--ui-self-check` 均返回 0。
- `codesign --verify --deep --strict` 与 `git diff --check` 通过。
- 已检查 UI 自检输出的侧栏图片：`dist/kitty-sidebar-preview.png`（模拟窗口），并导出同一局部变形的 GIF 预览。
- 已按用户要求替换 `/Applications/OpenContexts.app` 并启动；辅助功能授权已重新登记，应用显示 Granted / Running。
- 原版应用、设置和分组备份：`backups/20261127-155549`。

局部动画 API 参考：[Apple SKWarpGeometryGrid](https://developer.apple.com/documentation/spritekit/skwarpgeometrygrid)。原始 PNG 未修改。

## 海岸背景原图

原样复制自本机水杉正在使用的皮肤：`~/Library/Application Support/app.msime.macos/skins/coastal-breeze-local/shoreline.jpg`。
仓库资源：`Sources/OpenContexts/Resources/CoastalBreeze.jpg`，SHA-256 与原文件一致。保留了原有 Kitty 素材 `Sources/OpenContexts/Resources/KittyHandle.png`。

## 海岸背景版本安装（2026-11-27 16:12）

- 已替换并启动 `/Applications/OpenContexts.app`，辅助功能显示 Granted / Running。
- 已在实际设置页确认 Always visible 与 Coastal Breeze 为选中状态。
- 本次 Release 构建及打包自检通过；界面自检验证背景导入、切换、隐藏未分组标题与始终展开。
- 上一版应用、偏好与分组备份：`backups/20261127-161231`；最初的原版备份仍保留。

## 微风耳朵动画更新（2026-11-27 16:16）

- 增大局部摆幅，采用连续 12 秒风力变化曲线，约 3 秒一轮轻摆，去掉静止等待。
- Release 构建、打包自检、界面局部渲染自检与 5 项 FloatingSidebarTests 通过。
- 已替换安装并重启，窗口列表正常显示；上一版备份：`backups/20261127-161651`。
- 动画预览：`dist/kitty-breeze-preview.gif`。

## 简洁分组显示（2026-11-27 16:22）

- 隐藏悬浮侧栏所有分组标题与新增分组按钮，以细分隔线区分非空组。
- Release 构建、打包自检、UI 自检通过；已安装并恢复原有辅助功能授权，实际界面确认无分组名和新增入口、细线显示正常。
- 上一版应用及设置备份：`backups/20261127-162242`。

## 关闭按钮样式（2026-11-27 16:26）

- 关闭符号改为 9 pt heavy 小号 ×，居中呈现，保持原有 16 × 20 pt 点击区域。
- Release 构建及打包自检、UI 自检通过（含关闭 target/action 与禁用状态）；已替换并重启，辅助功能恢复后窗口列表正常显示。
- 上一版备份：`backups/20261127-162644`。

## 每行应用退出按钮（2026-11-27 16:34）

- 悬停窗口行时，右侧显示 10 pt semibold 电源符号，20 × 20 pt 点击区域；左右操作互不重叠，标题始终预留空间。
- 使用 NSRunningApplication.terminate() 请求正常退出对应进程，保留应用保存提示；不使用强制结束。
- Release 构建、打包自检与最终产物 UI 自检通过，覆盖退出按钮 target/action、PID 路由、禁用后重新检查、命中区域及窗口关闭独立性。验证使用模拟退出回调，未退出用户应用。
- 已替换、恢复已有辅助功能授权并重启，窗口列表正常显示；上一版备份：`backups/20261127-163400`。

## 待统一验证：左侧退出按钮与让位动画

- × 固定在左侧，电源按钮紧邻其右侧；悬停行时图标和标题右移 22 pt，电源按钮淡入，移开后内容回位。
- 按钮独立的圆角 hover 背景保留；不再占用右侧标题空间。
- 按用户要求，仅修改源码和模拟预览，未构建、运行测试或替换已安装应用。

## 待统一验证：动画代理崩溃修复

已根据两次运行崩溃报告及匹配 UUID 的反汇编，将 SidebarPanel.setFrame 标记为 dynamic，纠正 animator 代理被直接传入 Swift override 的调用路径。尚未构建、回归或安装。详细证据与验证计划见 [崩溃排查](crash-20261127-animation-proxy.md)。

## 统一构建安装完成（2026-11-27 17:31）

用户明确要求构建运行后，已完成 Release、104 项核心测试与打包 UI 自检；崩溃路径反汇编确认使用 objc_msgSend。按钮圆角底色、退出按钮左移至 × 右侧、标题让位动画均已包含。系统授权恢复，实际侧栏正常显示。上一版应用和配置备份：`backups/20261127-173109`。

## 上下留白对齐（已验证）

悬浮侧栏顶部留白从 6 pt 调为 18 pt，与底部 6 pt 内边距加 12 pt 隐形拖放区域的合计高度一致。面板自然高度同步增加 12 pt，行间距保持不变。Release 构建、104 项核心测试、打包 UI 自检通过；已验证首尾窗口行的实际留白一致。此轮未替换本机安装版本。

## 公有仓库准备

仓库使用独立 Git 历史，作者为 `apawn <13815338+apawn@users.noreply.github.com>`。已修正动画自检的固定等待问题，改为在有界时间内等待窗口到达目标位置。构建、104 项核心测试与最终产物 UI 自检通过。上游 Git 元数据保存在本地忽略的 `backups/` 下；上游许可证及来源说明保留。

## 每块显示器独立窗口列表（2026-11-30，历史方案，已被下节替代）

侧栏现在按窗口所属显示器分开显示，并继续过滤当前 Space。同一个进程在两块屏幕各有窗口时，分别出现在各自屏幕的侧栏；窗口跨越屏幕边界时，只归属与其重叠面积最大的显示器。相同面积以显示器 ID 稳定决定归属，避免两边重复。

窗口所属屏幕在现有的 0.4 秒扫描循环中更新，实际更新延迟取决于扫描耗时。使用 Window Server 的窗口坐标和 `CGDisplayBounds`，不混用 `NSScreen` 的纵轴方向；读取不到窗口服务器坐标时回退 AX 坐标。短暂读取失败保留上次仍连接的显示器；只有一块屏幕时可回退到该屏幕，多屏且完全未知时不把窗口复制到所有侧栏。键盘窗口切换器仍保留原先跨显示器的范围，分组、固定顺序及同进程相邻规则不变。

验证结果：112 项核心测试（包含新增的 8 项显示器归属测试）全部通过，arm64 + x86_64 通用 Release 构建、产物签名校验和模拟 UI 自检通过。测试覆盖左右/上下布局、跨屏拖动、同进程分屏、等面积边界、显示器断开与重连、未知坐标、当前 Space 过滤以及键盘切换器范围。已于 2026-11-30 替换本机 App，用户完成系统验证后重新登记辅助功能授权，并重启生效。已通过界面逐一查看两个侧栏：一个显示 6 个窗口，另一个显示 5 个窗口，两边条目不同，不再共用完整列表。未操作真实窗口的关闭/退出按钮，也未进行跨屏拖动实机验证。2026-11-27 的 Release 尚未更新，旧安装包仍是两屏共用列表的行为。备份目录为 `backups/20261130-164733-per-display`。

## 同一侧栏按屏幕上下分段（2026-11-30，替代上一轮分屏过滤）

用户体验后改为：每个 Kitty 侧栏都展示所有屏幕当前 Space 的窗口，在同一列表中按屏幕上下分段，中间保持细线，不显示屏幕标题。各侧栏使用相同顺序：屏幕按实际布局从左到右，同一横坐标时从上到下；不会随着侧栏所在屏幕改变顺序。没有窗口的屏幕不占空段，无法识别屏幕的窗口保留在最后，避免丢失入口。非 Kitty 或底部模式恢复完整窗口列表的原有布局。

屏幕分段是临时展示结构，不写入用户的持久化分组。每段内保留原有分组顺序、分组细线和同进程相邻规则。窗口拖拽排序回写原始分组 ID，屏幕分段本身不能通过拖拽细线改变；列表拖拽不会移动实际应用窗口到另一块屏幕。当前 Space 过滤和键盘切换器范围保持不变。

本轮 114 项核心测试、arm64 + x86_64 通用 Release 构建、模拟 UI 自检均通过。已核对两段列表的实际行顺序、细分隔线及无分组标题/新增按钮；模拟预览位于 `dist/combined-displays-preview.png`。已于 2026-11-30 17:07 替换本机版本，重新登记原有辅助功能授权并重启生效；已逐一查看两个实际侧栏，均显示完整列表，按物理屏幕顺序上下分段，没有“左屏/右屏”标题。原版备份在 `backups/20261130-170724-combined-displays`。本次分段版本将发布为 `apawn-20261130`（App 0.7.1）；此前 2026-11-27 的 Release 保留供回退。

## 修复分段内拖拽顺序回弹（2026-11-30，已安装）

同一进程在左右屏都有窗口时，控制器原先先对整组窗口按进程聚合，再交给屏幕分段；左屏较靠前的 ChatGPT 会把右屏 ChatGPT 一起提前，覆盖右屏 Edge 拖到其前面的顺序。现在把原始保存顺序直接交给分段逻辑，仅在每个屏幕和用户组内部聚合同进程窗口；非分段模式保留原来的聚合行为。

新增回归用例覆盖右屏 Edge 拖到 ChatGPT 前、同进程多窗口相邻、扫描刷新及重新加载保存数据。Debug 编译和 115 项核心测试通过。用户要求重新授权后，已完成 Universal Release 构建、签名及程序自检，并替换 `/Applications/OpenContexts.app`。旧 App 和配置备份在 `backups/20261130-190324-drag-order-fix`。用户完成系统验证后，已确认辅助功能开关开启、App 显示 `Accessibility: Granted`、窗口列表恢复；本轮未实际拖动用户窗口行，本修复将发布为 `apawn-20261130-2`（App 0.7.2），保留 0.7.1 供回退。
