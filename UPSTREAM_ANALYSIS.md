# 上游 v1.6.6 更新与 fork 合并可行性分析

核实日期：2026-12-29（Asia/Shanghai）。本次只分析，未实施分支合并、提交、推送、发布或手机安装。

后续状态：用户已授权继续实施。本文保留当时的分析快照；当前源码已移到项目根目录，实施记录与测试包说明见 `MEMORY.md` 和 `FORK_NOTES.md`。本文提到的 `.analysis/repo/` 为移动前位置。

## 结论

可以整合，文本冲突较少，但必须以真实的上游 v1.6.6 发布包为基础保留 fork 修复，不能只点击 GitHub 的 Sync fork。

上游没有纳入 fork 的 `metricsfix.sh` 自动垂直度量对齐机制。直接安装官方 v1.6.6，不能据此认为原手机兼容问题已经解决。静态三方试算中，4 个重叠的功能脚本均可自动合并，冲突仅在包内更新日志与版本信息；手机上的最终显示及启动行为仍需验证。

## 1. 已定位的仓库、分支和原修复

| 对象 | 核实状态 |
| --- | --- |
| 用户 fork | `Alex-wangwang/custom-font-switcher`，默认分支 `main`。 |
| fork 的 `main` | `c9aafd641d4b6cdfd94d7e136ea74c6ffe365497`；不包含用户此次手机兼容修复。 |
| 用户实际修复分支 | `fix/hyperos-clock-metrics`，HEAD `d4f4ff03eb880847ea5a344ea39df9da142f3098`，标签 `v1.6.5.3`。 |
| 上游 | `ayss2188/custom-font-switcher`，`main` 为 `2378f070e21eae04f435bd09492b525d88cd18e5`。 |
| 两分支共同祖先 | `c9aafd641d4b6cdfd94d7e136ea74c6ffe365497`；用户修复分支独有 7 个提交，上游独有 15 个提交。 |
| 最新主模块 Release | `v1.6.6`，2026-12-28 12:56:04 发布；本次获取的 ZIP 附件于当日 13:51:07 更新。 |
| 用户已发布版本 | `v1.6.5.3`，2026-12-24 23:58:00 发布。Release 的 `target_commitish` 字段虽然写 `main`，实际标签指向修复分支提交，分析按标签 SHA 确认。 |

原修复不是单纯把字体字形整体移动。它在挂载前记录原厂字体度量，为目标槽位生成副本并改写替换计划，保留原厂基线和行框：

- `71098e6`：新增 `metricsfix.sh`，对默认 sans-serif 槽位保留原厂 `hhea` / `OS/2` 垂直度量，接入字体应用和开机流程。
- `9ee8e6e`：补充 HyperOS 状态栏使用的 `MitypeVF` 和数字回退字体。
- `8606c44`：再同步 `head.yMin/yMax`，处理仅同步行高后仍然上移的问题。
- 相关机制还包括度量缓存、组合字体按实际角色选择源字体、计划缓存失效、变体清理和诊断输出；不能只拷贝一个脚本而遗漏调用点。

手机具体型号、系统版本和 Root 方案未确认。用户要求先从分支定位，不把补充设备信息作为本次分析的前置条件。

## 2. 为什么普通 Git 合并不够

上游从共同祖先到当前 `main` 的 15 个提交只涉及 7 个文件：

`CHANGELOG.md`、`HOOK-CHANGELOG.md`、`NATIVE-CHANGELOG.md`、`hook.json`、`native.json`、`update.json`、`manager-update.json`。

其中没有 `module/` 功能源码。上游当前 `module/module.prop` 仍是 `v1.5.2.2 / 150202`，而真实 v1.6.6 ZIP 内是 `v1.6.6 / 160600`。下载 GitHub 源码 ZIP 也不能替代实际的 Release 安装包。

fork 的 `2230492` 提交说明已明确记录过同一问题：当时先从 v1.6.5 发布包同步源码，再开发手机兼容修复。因此，不能把该提交中大量新增的 module 文件误认为全部由用户自行修改。

对 Git 分支执行 `git merge-tree --write-tree origin/fix/hyperos-clock-metrics upstream/main` 的结果仅为根目录 `CHANGELOG.md` 冲突，证据保存于 `.analysis/git-merge-preview.txt`。这项结果只说明仓库提交的冲突情况，不能证明 v1.6.6 功能已整合。

## 3. v1.6.6 实际更新内容

以下区分主模块脚本中已核实的变化与可选插件发布说明；未进行手机实测，也未把插件发布说明当作其内部实现的完整审计。

| 方面 | 这次变化 | 对当前 fork 的意义 |
| --- | --- | --- |
| 开机救援 | 从直接删除字体改为移动至救援备份；成功开机必须匹配 `finish boot_completed=1`；超时写 timeout；只有真正应用字体并成功开机才清连续失败计数。 | 值得整合的可靠性改进。涉及 `post-fs-data.sh`、`service.sh`、状态显示和报告。 |
| 时钟字体生成 | 主模块取消固定 180 秒时钟生成超时和 240 秒 Flyme 静态化超时；时钟任务按 PID 判断存活/清理锁，失败时写 error 状态。 | 确实改动时钟相关代码，但处理的是生成任务与状态，不等同于用户的 HyperOS 度量对齐修复。 |
| FontBridge Hook 1.1 | 发布说明增加 ResourcesCompat、CustomFallbackBuilder、FontFamily 等字体入口扫描与接管，改善 Telegram / X 等应用适配；修复状态显示与扫描结果解析。 | 改进应用内部字体替换。Hook 仍需单独安装；与系统状态栏槽位度量是不同处理路径。 |
| FontBridge Native / Zygisk | 新增主模块中的 Native 安装、卸载、状态和更新管理；升级保留已安装 Native；按需启用系统字体文件重定向及 WebView / XWeb 调试。 | 可选增强，主模块 ZIP 不内置 Zygisk `.so` 或 Hook APK。Native 注入需要可用的 Zygisk 提供者。 |
| WebView 兼容 | Native 发布说明记录 v1.0 同版本重发，修复 child zygote / webview_zygote 注入造成的浏览器和 KSU WebUI 白屏。 | 依赖具体 Native 插件包，不能仅凭主模块版本推定该插件已经更新。 |
| KernelSU 挂载可见性 | WebUI 新增检测“默认卸载模块”并提示关闭的流程。 | 面向桌面字体变化但普通 App 不生效的情况，与时钟上移不是同一故障。 |
| 诊断与界面 | 完整报告增加启动/救援时间线、插件状态及日志；入口异步加载；界面自定义调整，入口区和更新区可分别隐藏。 | 可保留的维护及使用体验改进。 |

上游根目录 `engine.json` 仍为字体工具箱 `1.3.3`，与 fork `main` 相同，不能把该工具箱的旧功能当作本次新增。

## 4. 按实际模块内容做三方试算

输入是 fork 的 v1.6.5 基线提交 `2230492`、修复提交 `d4f4ff0`、真实上游 v1.6.6 安装包。比较统一文本换行，二进制按原始内容比较；输出只保存为分析预览，没有覆盖源码或建立正式整合提交。

v1.6.6 相对 v1.6.5 共 18 个路径发生变化：15 个修改、2 个新增、1 个删除。fork 的 module 相对该基线共改动 7 个路径，其中 6 个与上游重叠。

| 文件 | 三方试算结果 | 后续处理 |
| --- | --- | --- |
| `fontctl.sh` | 自动合并，无文本冲突。 | 同时保留上游时钟任务/挂载改动和 fork 的度量脚本加载、计划重写、缓存 key、设置项、变体清理。 |
| `post-fs-data.sh` | 自动合并，无文本冲突。 | 保留新的救援逻辑和 Native 启动处理，以及 fork 的挂载前度量采集。 |
| `customize.sh` | 自动合并，无文本冲突。 | 保留上游安装迁移和 Native 保存逻辑；继续为 `metricsfix.sh` 设置权限。 |
| `diag.sh` | 自动合并，无文本冲突。 | 同时保留度量诊断与新版启动/救援报告。 |
| `module.prop` | 1 个文本冲突区。 | 决定新的 fork 版本号、versionCode、build 和主模块更新通道。 |
| `changelog.md` | 1 个文本冲突区。 | 合并上游更新说明与 fork 修复历史，使包内日志与新版本一致。 |
| `metricsfix.sh` | fork 单方新增，上游包不存在。 | 原样保留，并核对上述接入点；不应按上游目录整体替换时丢失。 |

4 份自动合并的脚本预览均通过 Git Bash 的 `bash -n` 语法检查，且已核对预览保留了 `mf_capture_targets`、`mf_rewrite_plan`、`mf_plan_cache_key`、`metrics_align` 等关键接入。此结果表示静态整合可行，不代表 Android Shell、挂载顺序或手机显示已经验证。

复现脚本：`python .analysis/analyze_releases.py`。详细文件清单、包摘要和试算结果：`.analysis/release-comparison.json`；试算文件：`.analysis/merge-previews/`。其中带 `.merge.txt` 的文件只供分析，冲突文件包含冲突标记，不能当作正式发布源码。

## 5. 整合时需要一并处理的问题

1. **主模块更新通道仍指向官方。** fork 的 `module.prop` 仍使用作者的 OSS `manager-update.json`；`module/update.sh` 的 `UPD_REPO` 也是 `ayss2188/custom-font-switcher`，并有多个官方更新来源。只改一个 URL 不足以让 fork 独立更新；接受官方整包更新会替换掉本地 fork 修复。可选 Hook / Native / 工具箱是否继续使用官方渠道，应与主模块更新分开处理，并保留已有包校验。
2. **发布工作流固定检出 main。** `.github/workflows/release.yml` 使用 `ref: main`，而实际修复在 `fix/hyperos-clock-metrics`。后续从别的分支触发工作流前，应先修正或核实检出来源，防止打包旧代码。
3. **挂载语义发生变化。** v1.6.6 的 `commit_payload` 与安装流程不再为自带挂载保留 `skip_mount`，以使 Native 配置和 Zygisk 文件可见。fork 的度量采集依赖原厂目标尚未被覆盖；两者是否在具体 Root 管理器的启动顺序下兼容，需要实机核对。现有防止把当前原始替换字体误记为原厂的保护不能省略。
4. **分支与发布资产需要同时留档。** 同一标签或版本的附件可能后续变化；本次 v1.6.6 的附件更新时间晚于首次发布时间。后续整合应记录实际 ZIP 的 SHA-256，不仅记录标签名。

## 6. 建议的实施顺序与验证范围

若用户后续决定实施，建议从现有修复分支建立新的整合分支（例如 `integrate/upstream-v1.6.6`），保留可追溯历史：

1. 合并上游已公开的日志与插件元数据，处理根目录日志冲突。
2. 以已核实的 v1.6.5 真实发布内容为基线，将 v1.6.6 发布包变化三方整合进 `module/`，保留完整 metricsfix 修复链。
3. 整理版本号、日志、主模块更新来源及发布工作流。新的 fork 版本号和正式发布方案尚未确定。
4. 检查脚本语法、LF 换行、文件权限、ZIP 路径、版本与包摘要一致性，再生成供用户检查的测试包。
5. 在用户手机上以曾经出问题的字体复测：状态栏时钟/网速垂直位置，字体切换、组合字体、完整重启、重复重启、选择“无字体”后的恢复。核对 `.metrics/targets` 的采集来源和缓存行为。
6. 核对新版开机成功判定及救援备份流程；可选 Native / Hook 的安装、升级保留及卸载另行验证。不要通过故意破坏手机启动来测试救援。

当前判断：文本整合难度较低，设备行为的回归验证是主要工作。未获得设备型号和实测结果前，不承诺原故障在整合后一定不会复发。

## 7. 本地状态、证据与验证边界

- 根目录的 `AGENTS.md`、`MEMORY.md` 已维护；根目录本身不是 Git 仓库。
- 分析克隆在 `.analysis/repo/`，停在 `d4f4ff0` 的 detached HEAD；`origin` 为 fork，`upstream` 为上游。没有移动用户远程分支。
- 新克隆中 2 个 PowerShell 和 2 个 BAT 文件显示属性导致的换行差异；`git diff --ignore-space-at-eol --exit-code` 返回 0。没有编辑业务源码，也没有提交这些差异。
- 实际发布包和 GitHub Release 元数据在 `.analysis/releases/`；基线和 fork 的 Git 内容快照在 `.analysis/snapshots/`。
- 上游 v1.6.6 ZIP：1,037,231 字节，SHA-256 `ffebe97864448a09048c5db9b25a47aaef3dcb4e3bcd1f06544b281cb6707767`，与 GitHub asset digest 及上游更新元数据一致。
- 上游 v1.6.5 ZIP 从作者 OSS 镜像取得，SHA-256 `195071ce89989f023e07ba9d7bf5d7597209a3b3589cd544920368bfa0d84666`，与 GitHub Release 元数据中的摘要一致；64 个文件与 `2230492` 基线快照逐文件比较，无内容差异（统一文本换行）。
- fork v1.6.5.3 Release 附件最初下载遇到连接重置和超时，已通过 GitHub asset API 断点续传完成。SHA-256 `8d342bf83d1d434966339faca3f00aacd954354a2f3cb5dba3d5c4d67e72dcaf`，与 GitHub asset digest 和该版本发布说明一致；65 个文件与 `d4f4ff0` 快照比较，无内容差异（统一文本换行）。
- 本次没有执行任何 Android 安装/挂载脚本，也没有构建、刷入或发布新版本。Hook / Native 独立插件包内部实现未审计。

主要线上来源（本地同时保留 Git 对象或 API 元数据）：

- fork：`https://github.com/Alex-wangwang/custom-font-switcher`
- 修复分支：`https://github.com/Alex-wangwang/custom-font-switcher/tree/fix/hyperos-clock-metrics`
- fork Release：`https://github.com/Alex-wangwang/custom-font-switcher/releases/tag/v1.6.5.3`
- 上游 Release：`https://github.com/ayss2188/custom-font-switcher/releases/tag/v1.6.6`
- 上游当前源码版本：`https://github.com/ayss2188/custom-font-switcher/blob/2378f070e21eae04f435bd09492b525d88cd18e5/module/module.prop`
